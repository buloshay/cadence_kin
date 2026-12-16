package com.cadencekin.app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.Process
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.tanh

/**
 * Android 原生低延迟实时多声部 MIDI 音频合成器与高精度触觉反馈插件。
 *
 * 【职责说明】监听 `com.cadencekin.app/sensory` 方法通道，基于 `AudioTrack`（`MODE_STREAM`）后台高优音频线程
 * 实时混音输出五种特征截然不同的灵宠与打击乐物理合成波形，并通过兼容 Android O / Android S 的
 * `Vibrator` / `VibratorManager` 输出八种多段振幅触觉波形；严格分离系统生命周期（`isAppBackgrounded`）
 * 与 MethodChannel MIDI 回放暂停（`isMidiPaused`）。
 * 【设计模式】桥接模式（Bridge Pattern）Android 实现端 + 固定容量声部对象池（Voice Pool）+ 条件监视器休眠。
 * 【设计原则】单一职责原则（SRP）、并发互斥安全与零忙等原则：通过 `idleLock` 条件等待彻底消除无音轨或暂停态
 * 下的高优线程空转，通过 `audioTrackLock` 与先停轨后 `join` 再 `release()` 杜绝 `IllegalStateException` 与释放后写入。
 */
class CadenceSensoryPlugin : FlutterPlugin, MethodCallHandler {

    companion object {
        /** 与 Dart 层 `MethodChannelSensoryBridge` 严格对齐的感官方法通道名称。 */
        const val CHANNEL_NAME: String = "com.cadencekin.app/sensory"

        /** 音频采样率（44.1 kHz 标准低延迟合成采样率）。 */
        private const val SAMPLE_RATE: Int = 44100

        /** 单次混音时间片帧数（256 帧约 5.8ms，兼顾低延迟与锁持有上界）。 */
        private const val CHUNK_FRAMES: Int = 256

        /** 复音池最大并发声部数（20 声部，处于 16~24 安全区间）。 */
        private const val MAX_VOICES: Int = 20

        private const val TWO_PI: Double = PI * 2.0
    }

    /** 物理合成器内部音色枚举。 */
    private enum class SynthTimbre {
        SOLAR_HARP,
        TIDE_FLUTE,
        ASTRAL_CARILLON,
        EMBER_DRUM,
        PERCUSSION;

        companion object {
            fun resolve(timbre: String, channel: Int): SynthTimbre {
                return when (timbre.lowercase()) {
                    "solar_harp" -> SOLAR_HARP
                    "tide_flute" -> TIDE_FLUTE
                    "astral_carillon" -> ASTRAL_CARILLON
                    "ember_drum" -> EMBER_DRUM
                    "percussion" -> PERCUSSION
                    else -> when (channel) {
                        9 -> PERCUSSION
                        1 -> TIDE_FLUTE
                        2 -> ASTRAL_CARILLON
                        3 -> EMBER_DRUM
                        else -> SOLAR_HARP
                    }
                }
            }
        }
    }

    /** 预分配复音声部槽位对象，合成循环全程复用零 GC。 */
    private class VoiceSlot {
        var active: Boolean = false
        var timbre: SynthTimbre = SynthTimbre.SOLAR_HARP
        var pitch: Int = 69
        var baseFreq: Double = 440.0
        var velocityGain: Double = 0.0
        var phase: Double = 0.0
        var modPhase: Double = 0.0
        var subPhase: Double = 0.0
        var elapsedSec: Double = 0.0
        var durationSec: Double = 0.25
        var releaseSec: Double = 0.15
        var noiseState: Int = 0x12345678
        var prevNoise: Double = 0.0
        var generation: Long = 0L
    }

    private var applicationContext: Context? = null
    private var methodChannel: MethodChannel? = null

    /** 保护复音池读写的轻量级互斥锁。 */
    private val voiceLock = Any()

    /** 保护线程启动与回收编排的互斥锁。 */
    private val lifecycleLock = Any()

    /** 保护 `AudioTrack` 实例状态切换、`write` 与 `release` 互斥的专用锁，杜绝 use-after-release。 */
    private val audioTrackLock = Any()

    /** 供高优先级合成线程在无 `AudioTrack`、后台挂起或 MIDI 暂停时进入零 CPU 等待的条件监视器。 */
    private val idleLock = Object()

    private val voices: Array<VoiceSlot> = Array(MAX_VOICES) { VoiceSlot() }
    private var voiceSequence: Long = 0L

    @Volatile
    private var masterVolume: Double = 0.85

    @Volatile
    private var isThreadRunning: Boolean = false

    @Volatile
    private var isAppBackgrounded: Boolean = false

    @Volatile
    private var isMidiPaused: Boolean = false

    @Volatile
    private var isDisposed: Boolean = false

    @Volatile
    private var audioTrack: AudioTrack? = null

    private var synthThread: Thread? = null

    /**
     * 挂载 Flutter 引擎上下文并注册 `com.cadencekin.app/sensory` 方法通道。
     *
     * 【职责说明】保存应用级 `Context` 供 `Vibrator` 访问，复位销毁标志并绑定 `MethodChannel` 处理器。
     * 【设计模式】插件生命周期钩子（Plugin Lifecycle Hook）。
     * 【设计原则】依赖倒置原则（DIP），不持有短生命周期 View 引用防止内存泄漏。
     */
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        isDisposed = false
        isAppBackgrounded = false
        val channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
        methodChannel = channel
    }

    /**
     * 从 Flutter 引擎解绑通道并安全销毁后台合成线程与 `AudioTrack`。
     *
     * 【职责说明】清理通道回调句柄并触发确定性硬件资源回收。
     * 【设计模式】确定性资源释放模式（Deterministic Disposal）。
     * 【设计原则】单一职责原则（SRP），防止引擎销毁后遗留后台守护线程。
     */
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        dispose()
        applicationContext = null
    }

    /**
     * 处理来自 Dart `MethodChannelSensoryBridge` 的全部音频与触觉指令。
     *
     * 【职责说明】解析方法名与参数字典，执行参数钳位并转发至实时合成器或震动硬件。
     * 【设计模式】命令分发模式（Command Dispatcher）。
     * 【设计原则】接口隔离与防御式编程，MethodChannel `pause`/`resume` 仅切换 `isMidiPaused` 而不封锁触觉。
     */
    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "warmup" -> {
                result.success(warmup())
            }

            "playMidiNote" -> {
                val args = call.arguments as? Map<*, *>
                if (args == null) {
                    result.success(false)
                    return
                }
                val channel = intArg(args["channel"], fallback = 0, minVal = 0, maxVal = 15)
                val timbre = (args["timbre"] as? String) ?: "solar_harp"
                val pitch = intArg(args["pitch"], fallback = 69, minVal = 0, maxVal = 127)
                val velocity = intArg(args["velocity"], fallback = 96, minVal = 1, maxVal = 127)
                val durationMs = intArg(args["durationMs"], fallback = 220, minVal = 1, maxVal = 60000)
                result.success(playMidiNote(channel, timbre, pitch, velocity, durationMs))
            }

            "triggerHaptic" -> {
                val args = call.arguments as? Map<*, *>
                val pattern = (args?.get("pattern") as? String) ?: "ui_tap"
                val intensity = doubleArg(args?.get("intensity"), fallback = 1.0, minVal = 0.0, maxVal = 1.0)
                result.success(triggerHaptic(pattern, intensity))
            }

            "setMasterVolume" -> {
                val vol = when (val raw = call.arguments) {
                    is Map<*, *> -> doubleArg(raw["volume"], fallback = 0.85, minVal = 0.0, maxVal = 1.0)
                    is Number -> doubleArg(raw, fallback = 0.85, minVal = 0.0, maxVal = 1.0)
                    else -> 0.85
                }
                masterVolume = vol
                result.success(true)
            }

            "stopAll" -> {
                result.success(stopAll())
            }

            "pause" -> {
                result.success(pause())
            }

            "resume" -> {
                result.success(resume())
            }

            else -> result.notImplemented()
        }
    }

    /**
     * 预热 `AudioTrack` 流式输出管线与后台合成线程，消除首次触发音符冷启动延迟。
     *
     * 【职责说明】在非后台且未销毁态下创建低延迟游戏音频属性的 `AudioTrack` 并启动高优先级混音线程。
     * 【设计模式】惰性管线预热（Lazy Pipeline Warmup）。
     * 【设计原则】防御式容错，后台或无音频设备模拟器环境下安全返回 `false` 而不崩溃。
     */
    fun warmup(): Boolean {
        if (isDisposed || isAppBackgrounded) {
            return false
        }
        isMidiPaused = false
        val ok = ensureAudioPipelineStarted()
        wakeAudioLoop()
        return ok
    }

    /**
     * 立即清空所有活跃复音声部包络。
     *
     * 【职责说明】将复音池全部槽位标记为非活跃并刷新音轨缓冲。
     * 【设计模式】状态重置操作（State Reset）。
     * 【设计原则】最小锁粒度原则，仅在布尔复位期间短暂持有 `voiceLock`。
     */
    fun stopAll(): Boolean {
        clearVoicesInternal()
        return true
    }

    /**
     * MethodChannel 级 MIDI 回放暂停：仅暂停 MIDI 声部合成，绝不阻塞 UI/游戏触觉震动。
     *
     * 【职责说明】置 `isMidiPaused = true` 并清空活跃 MIDI 声部，使混音线程进入 `idleLock` 零功耗等待。
     * 【设计模式】业务子状态隔离（Domain Sub-State Suspend）。
     * 【设计原则】正交性原则，暂停背景音乐不影响暂停菜单按钮点击与灵宠交互触觉反馈。
     */
    fun pause(): Boolean {
        isMidiPaused = true
        clearVoicesInternal()
        wakeAudioLoop()
        return true
    }

    /**
     * MethodChannel 级 MIDI 回放恢复：解除 `isMidiPaused`，并在宿主处于前台时唤醒音频输出。
     *
     * 【职责说明】置 `isMidiPaused = false`，若 `!isAppBackgrounded && !isDisposed` 则恢复 `AudioTrack` 播放。
     * 【设计模式】业务子状态恢复（Domain Sub-State Resume）。
     * 【设计原则】后台安全原则，若应用此时已在系统后台则绝不偷跑音频输出。
     */
    fun resume(): Boolean {
        isMidiPaused = false
        if (isDisposed || isAppBackgrounded) {
            return true
        }
        synchronized(audioTrackLock) {
            val track = audioTrack
            if (track != null && track.state == AudioTrack.STATE_INITIALIZED) {
                try {
                    if (track.playState != AudioTrack.PLAYSTATE_PLAYING) {
                        track.play()
                    }
                } catch (_: Throwable) {
                    return false
                }
            }
        }
        wakeAudioLoop()
        return true
    }

    /**
     * 系统宿主生命周期挂起（供 `MainActivity.onPause` 调用）：封锁音频与触觉并暂停 `AudioTrack`。
     *
     * 【职责说明】置 `isAppBackgrounded = true`，清空声部、取消震动并挂起 `AudioTrack` 硬件缓冲。
     * 【设计模式】宿主生命周期编排（Host Lifecycle Suspend）。
     * 【设计原则】零后台功耗与防复活原则，挂起后任何迟到异步 `playMidiNote` 均被立即拒绝。
     */
    fun pauseFromLifecycle(): Boolean {
        isAppBackgrounded = true
        clearVoicesInternal()
        cancelVibratorSafely()
        synchronized(audioTrackLock) {
            try {
                val track = audioTrack
                if (track != null &&
                    track.state == AudioTrack.STATE_INITIALIZED &&
                    track.playState == AudioTrack.PLAYSTATE_PLAYING
                ) {
                    track.pause()
                    track.flush()
                }
            } catch (_: Throwable) {
            }
        }
        wakeAudioLoop()
        return true
    }

    /**
     * 系统宿主生命周期恢复（供 `MainActivity.onResume` 调用）：解除后台封锁并按需唤醒音轨。
     *
     * 【职责说明】复位 `isAppBackgrounded = false`，若管线已初始化且未处于 `isMidiPaused` 则恢复播放并唤醒混音线程。
     * 【设计模式】宿主生命周期编排（Host Lifecycle Resume）。
     * 【设计原则】状态尊重原则，回到前台时若游戏仍在暂停遮罩内则保持静音等待。
     */
    fun resumeFromLifecycle(): Boolean {
        if (isDisposed) {
            if (applicationContext != null) {
                isDisposed = false
            } else {
                return false
            }
        }
        isAppBackgrounded = false
        if (!isMidiPaused) {
            synchronized(audioTrackLock) {
                val track = audioTrack
                if (track != null && track.state == AudioTrack.STATE_INITIALIZED) {
                    try {
                        if (track.playState != AudioTrack.PLAYSTATE_PLAYING) {
                            track.play()
                        }
                    } catch (_: Throwable) {
                        return false
                    }
                }
            }
            wakeAudioLoop()
        }
        return true
    }

    /**
     * 彻底终止后台音频合成线程并安全释放 `AudioTrack` 原生句柄（供 `MainActivity.onDestroy` / `onDetachedFromEngine` 调用）。
     *
     * 【职责说明】先标记退出并唤醒 `idleLock`，通过 `pause`/`stop` 解除阻塞写入，等待线程 `join(1500L)` 后
     * 在 `audioTrackLock` 保护下置空并 `release()` `AudioTrack`。
     * 【设计模式】两阶段确定性销毁（Two-Phase Deterministic Teardown）。
     * 【设计原则】内存与并发安全原则，100% 杜绝并发 `write` 与 `release` 引发的 `IllegalStateException` 或崩溃。
     */
    fun dispose() {
        isDisposed = true
        isAppBackgrounded = true
        isThreadRunning = false
        clearVoicesInternal()
        cancelVibratorSafely()
        wakeAudioLoop()

        // 先尝试非加锁快照解除底层 AudioFlinger 可能阻塞的 write()，避免 join 等待超时
        val trackSnapshot = audioTrack
        try {
            if (trackSnapshot != null && trackSnapshot.state == AudioTrack.STATE_INITIALIZED) {
                trackSnapshot.pause()
                trackSnapshot.flush()
                trackSnapshot.stop()
            }
        } catch (_: Throwable) {
        }

        val threadToJoin: Thread?
        synchronized(lifecycleLock) {
            threadToJoin = synthThread
            synthThread = null
        }

        if (threadToJoin != null && threadToJoin !== Thread.currentThread()) {
            threadToJoin.interrupt()
            wakeAudioLoop()
            try {
                threadToJoin.join(1500L)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
            }
        }

        // 在 audioTrackLock 互斥保护下置空引用并执行最终 release()，保证绝无在途 write()
        synchronized(audioTrackLock) {
            val toRelease = audioTrack
            audioTrack = null
            if (toRelease != null) {
                try {
                    if (toRelease.state == AudioTrack.STATE_INITIALIZED) {
                        toRelease.pause()
                        toRelease.flush()
                        toRelease.stop()
                    }
                } catch (_: Throwable) {
                }
                try {
                    toRelease.release()
                } catch (_: Throwable) {
                }
            }
        }
    }

    // MARK: - 内部状态与实时音频合成核心

    private fun clearVoicesInternal() {
        synchronized(voiceLock) {
            for (slot in voices) {
                slot.active = false
            }
        }
    }

    private fun wakeAudioLoop() {
        synchronized(idleLock) {
            idleLock.notifyAll()
        }
    }

    private fun playMidiNote(
        channel: Int,
        timbre: String,
        pitch: Int,
        velocity: Int,
        durationMs: Int
    ): Boolean {
        if (isAppBackgrounded || isDisposed) {
            return false
        }
        if (isMidiPaused) {
            isMidiPaused = false
        }
        if (!ensureAudioPipelineStarted()) {
            return false
        }

        val resolvedTimbre = SynthTimbre.resolve(timbre, channel)
        val freq = 440.0 * 2.0.pow((pitch - 69).toDouble() / 12.0)
        val velGain = (velocity.toDouble() / 127.0).pow(0.82)
        val holdSec = (durationMs.toDouble() / 1000.0).coerceIn(0.025, 12.0)
        val releaseSec = when (resolvedTimbre) {
            SynthTimbre.SOLAR_HARP -> 0.28
            SynthTimbre.TIDE_FLUTE -> 0.22
            SynthTimbre.ASTRAL_CARILLON -> 0.46
            SynthTimbre.EMBER_DRUM -> 0.24
            SynthTimbre.PERCUSSION -> if (pitch >= 46) 0.26 else 0.11
        }

        synchronized(voiceLock) {
            if (isAppBackgrounded || isDisposed) {
                return false
            }
            voiceSequence += 1L
            val seq = voiceSequence

            var targetIdx = -1
            for (i in 0 until MAX_VOICES) {
                if (!voices[i].active) {
                    targetIdx = i
                    break
                }
            }
            if (targetIdx < 0) {
                var oldestGen = Long.MAX_VALUE
                targetIdx = 0
                for (i in 0 until MAX_VOICES) {
                    if (voices[i].generation < oldestGen) {
                        oldestGen = voices[i].generation
                        targetIdx = i
                    }
                }
            }

            val rawSeed = ((seq * 0x9E3779B9L) xor (pitch * 131L + velocity)).toInt()
            val slot = voices[targetIdx]
            slot.active = true
            slot.timbre = resolvedTimbre
            slot.pitch = pitch
            slot.baseFreq = freq
            slot.velocityGain = velGain
            slot.phase = 0.0
            slot.modPhase = 0.0
            slot.subPhase = 0.0
            slot.elapsedSec = 0.0
            slot.durationSec = holdSec
            slot.releaseSec = releaseSec
            slot.noiseState = if (rawSeed == 0) 0x5A5AA5A5 else rawSeed
            slot.prevNoise = 0.0
            slot.generation = seq
        }

        wakeAudioLoop()
        return true
    }

    private fun ensureAudioPipelineStarted(): Boolean {
        if (isDisposed || isAppBackgrounded) {
            return false
        }
        synchronized(lifecycleLock) {
            if (isDisposed || isAppBackgrounded) {
                return false
            }

            synchronized(audioTrackLock) {
                val existingTrack = audioTrack
                if (isThreadRunning &&
                    synthThread?.isAlive == true &&
                    existingTrack != null &&
                    existingTrack.state == AudioTrack.STATE_INITIALIZED
                ) {
                    if (!isMidiPaused && existingTrack.playState != AudioTrack.PLAYSTATE_PLAYING) {
                        try {
                            existingTrack.play()
                        } catch (_: Throwable) {
                            return false
                        }
                    }
                    return true
                }
            }

            return try {
                val minBufBytes = AudioTrack.getMinBufferSize(
                    SAMPLE_RATE,
                    AudioFormat.CHANNEL_OUT_MONO,
                    AudioFormat.ENCODING_PCM_16BIT
                )
                if (minBufBytes <= 0) {
                    return false
                }
                val bufferSizeInBytes = max(minBufBytes, CHUNK_FRAMES * 4)

                val createdTrack: AudioTrack = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    val attributes = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()

                    val format = AudioFormat.Builder()
                        .setSampleRate(SAMPLE_RATE)
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()

                    val trackBuilder = AudioTrack.Builder()
                        .setAudioAttributes(attributes)
                        .setAudioFormat(format)
                        .setBufferSizeInBytes(bufferSizeInBytes)
                        .setTransferMode(AudioTrack.MODE_STREAM)

                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        trackBuilder.setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY)
                    }
                    trackBuilder.build()
                } else {
                    @Suppress("DEPRECATION")
                    AudioTrack(
                        AudioManager.STREAM_MUSIC,
                        SAMPLE_RATE,
                        AudioFormat.CHANNEL_OUT_MONO,
                        AudioFormat.ENCODING_PCM_16BIT,
                        bufferSizeInBytes,
                        AudioTrack.MODE_STREAM
                    )
                }

                if (createdTrack.state != AudioTrack.STATE_INITIALIZED) {
                    createdTrack.release()
                    return false
                }

                synchronized(audioTrackLock) {
                    audioTrack?.let { stale ->
                        try {
                            stale.release()
                        } catch (_: Throwable) {
                        }
                    }
                    createdTrack.play()
                    audioTrack = createdTrack
                }

                isThreadRunning = true
                val worker = Thread({ runAudioSynthesisLoop() }, "CadenceAudioSynthThread")
                worker.isDaemon = true
                worker.start()
                synthThread = worker
                true
            } catch (_: Throwable) {
                false
            }
        }
    }

    private fun runAudioSynthesisLoop() {
        try {
            Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO)
        } catch (_: Throwable) {
        }

        val pcmChunk = ShortArray(CHUNK_FRAMES)
        val invSampleRate = 1.0 / SAMPLE_RATE.toDouble()

        while (isThreadRunning && !isDisposed && !Thread.currentThread().isInterrupted) {
            if (audioTrack == null || isAppBackgrounded || isMidiPaused) {
                synchronized(idleLock) {
                    if (isThreadRunning &&
                        !isDisposed &&
                        (audioTrack == null || isAppBackgrounded || isMidiPaused)
                    ) {
                        try {
                            idleLock.wait(16L)
                        } catch (_: InterruptedException) {
                            Thread.currentThread().interrupt()
                            break
                        }
                    }
                }
                continue
            }

            val currentVol = masterVolume
            synchronized(voiceLock) {
                for (frame in 0 until CHUNK_FRAMES) {
                    var mixed = 0.0

                    for (idx in 0 until MAX_VOICES) {
                        val slot = voices[idx]
                        if (!slot.active) continue

                        val t = slot.elapsedSec
                        val totalLife = slot.durationSec + slot.releaseSec
                        if (t >= totalLife) {
                            slot.active = false
                            continue
                        }

                        val rawWave: Double
                        val env: Double

                        when (slot.timbre) {
                            SynthTimbre.SOLAR_HARP -> {
                                val attack = min(1.0, t / 0.008)
                                val naturalDecay = exp(-t * 4.2)
                                val tailFade = if (t > slot.durationSec) {
                                    max(0.0, 1.0 - (t - slot.durationSec) / slot.releaseSec)
                                } else {
                                    1.0
                                }
                                env = attack * naturalDecay * tailFade

                                val h1 = sin(slot.phase)
                                val h2 = 0.44 * sin(2.0 * slot.phase) * exp(-t * 3.0)
                                val h3 = 0.21 * sin(3.0 * slot.phase) * exp(-t * 5.5)
                                val h4 = 0.09 * sin(4.0 * slot.phase) * exp(-t * 8.5)
                                rawWave = (h1 + h2 + h3 + h4) * 0.76
                                slot.phase += TWO_PI * slot.baseFreq * invSampleRate
                            }

                            SynthTimbre.TIDE_FLUTE -> {
                                val breathAttack = 0.5 * (1.0 - cos(min(1.0, t / 0.048) * PI))
                                val sustainDecay = exp(-max(0.0, t - 0.048) * 1.15)
                                val releaseFade = if (t > slot.durationSec) {
                                    0.5 * (1.0 + cos(min(1.0, (t - slot.durationSec) / slot.releaseSec) * PI))
                                } else {
                                    1.0
                                }
                                env = breathAttack * sustainDecay * releaseFade

                                val vibrato = 1.0 + 0.0045 * sin(TWO_PI * 5.4 * t)
                                val fundamental = 0.78 * sin(slot.phase)
                                val secondHarmonic = 0.22 * sin(2.0 * slot.phase + 0.35)
                                val breathAir = 0.04 * nextWhiteNoise(slot) * exp(-t * 14.0)
                                rawWave = (fundamental + secondHarmonic + breathAir) * 0.78
                                slot.phase += TWO_PI * (slot.baseFreq * vibrato) * invSampleRate
                            }

                            SynthTimbre.ASTRAL_CARILLON -> {
                                val attack = min(1.0, t / 0.003)
                                val bellDecay = exp(-t * 2.85)
                                val tailFade = if (t > slot.durationSec) {
                                    max(0.0, 1.0 - (t - slot.durationSec) / slot.releaseSec)
                                } else {
                                    1.0
                                }
                                env = attack * bellDecay * tailFade

                                val modIndex = 2.15 * exp(-t * 5.8)
                                val fmCarrier = sin(slot.phase + modIndex * sin(slot.modPhase))
                                val crystalShimmer = 0.24 * sin(slot.subPhase) * exp(-t * 8.2)
                                rawWave = (fmCarrier + crystalShimmer) * 0.72

                                slot.phase += TWO_PI * slot.baseFreq * invSampleRate
                                slot.modPhase += TWO_PI * (slot.baseFreq * 2.756) * invSampleRate
                                slot.subPhase += TWO_PI * (slot.baseFreq * 5.404) * invSampleRate
                            }

                            SynthTimbre.EMBER_DRUM -> {
                                val attack = min(1.0, t / 0.005)
                                val drumDecay = exp(-t * 6.8)
                                val tailFade = if (t > slot.durationSec) {
                                    max(0.0, 1.0 - (t - slot.durationSec) / slot.releaseSec)
                                } else {
                                    1.0
                                }
                                env = attack * drumDecay * tailFade

                                val instFreq = slot.baseFreq * (1.0 + 0.85 * exp(-t * 46.0))
                                val subBody = sin(slot.phase)
                                val warmOver = 0.32 * sin(slot.modPhase) * exp(-t * 12.0)
                                val malletThump = 0.14 * nextWhiteNoise(slot) * exp(-t * 55.0)
                                rawWave = (subBody + warmOver + malletThump) * 0.92

                                slot.phase += TWO_PI * instFreq * invSampleRate
                                slot.modPhase += TWO_PI * (instFreq * 1.52) * invSampleRate
                            }

                            SynthTimbre.PERCUSSION -> {
                                val noise = nextWhiteNoise(slot)
                                when {
                                    slot.pitch <= 37 -> {
                                        env = min(1.0, t / 0.002) * exp(-t * 13.5)
                                        val kickFreq = 46.0 + 112.0 * exp(-t * 62.0)
                                        val click = 0.22 * sin(slot.modPhase) * exp(-t * 95.0)
                                        rawWave = (sin(slot.phase) + click) * 0.98
                                        slot.phase += TWO_PI * kickFreq * invSampleRate
                                        slot.modPhase += TWO_PI * 920.0 * invSampleRate
                                    }

                                    slot.pitch in 38..40 -> {
                                        env = min(1.0, t / 0.002) * exp(-t * 17.0)
                                        val bodyFreq = 182.0 + 55.0 * exp(-t * 45.0)
                                        val body = 0.48 * sin(slot.phase) * exp(-t * 10.0)
                                        val snareWire = 0.72 * (noise - 0.35 * slot.prevNoise)
                                        slot.prevNoise = noise
                                        rawWave = (body + snareWire) * 0.88
                                        slot.phase += TWO_PI * bodyFreq * invSampleRate
                                    }

                                    slot.pitch >= 42 -> {
                                        val decayRate = if (slot.pitch == 42 || slot.pitch == 44) 34.0 else 9.5
                                        env = min(1.0, t / 0.0015) * exp(-t * decayRate)
                                        val highPassNoise = noise - slot.prevNoise
                                        slot.prevNoise = noise
                                        val metallicA = if (sin(slot.phase) >= 0.0) 0.22 else -0.22
                                        val metallicB = if (sin(slot.modPhase) >= 0.0) 0.18 else -0.18
                                        rawWave = (0.68 * highPassNoise + (metallicA + metallicB) * exp(-t * (decayRate * 1.3))) * 0.72
                                        slot.phase += TWO_PI * 3410.0 * invSampleRate
                                        slot.modPhase += TWO_PI * 4870.0 * invSampleRate
                                    }

                                    else -> {
                                        env = min(1.0, t / 0.003) * exp(-t * 12.0)
                                        val tomFreq = slot.baseFreq * (1.0 + 0.45 * exp(-t * 35.0))
                                        rawWave = (0.85 * sin(slot.phase) + 0.15 * noise * exp(-t * 40.0)) * 0.85
                                        slot.phase += TWO_PI * tomFreq * invSampleRate
                                    }
                                }
                            }
                        }

                        if (slot.phase > TWO_PI * 1024.0) slot.phase %= TWO_PI
                        if (slot.modPhase > TWO_PI * 1024.0) slot.modPhase %= TWO_PI
                        if (slot.subPhase > TWO_PI * 1024.0) slot.subPhase %= TWO_PI

                        slot.elapsedSec = t + invSampleRate
                        if (env < 0.0004 && t > 0.06) {
                            slot.active = false
                        }
                        mixed += rawWave * env * slot.velocityGain
                    }

                    val limited = tanh(mixed * 0.34 * currentVol)
                    pcmChunk[frame] = (limited * 32767.0).roundToInt().coerceIn(-32767, 32767).toShort()
                }
            }

            if (!isThreadRunning || isDisposed || isAppBackgrounded || isMidiPaused) {
                continue
            }

            var writeResult = 0
            try {
                synchronized(audioTrackLock) {
                    val track = audioTrack
                    if (track != null &&
                        !isDisposed &&
                        !isAppBackgrounded &&
                        !isMidiPaused &&
                        track.state == AudioTrack.STATE_INITIALIZED
                    ) {
                        if (track.playState != AudioTrack.PLAYSTATE_PLAYING) {
                            track.play()
                        }
                        writeResult = track.write(pcmChunk, 0, CHUNK_FRAMES)
                    }
                }
            } catch (_: Throwable) {
                writeResult = -1
            }

            if (writeResult < 0 && isThreadRunning && !isDisposed) {
                synchronized(idleLock) {
                    try {
                        idleLock.wait(12L)
                    } catch (_: InterruptedException) {
                        Thread.currentThread().interrupt()
                        break
                    }
                }
            }
        }
    }

    private fun nextWhiteNoise(slot: VoiceSlot): Double {
        var x = if (slot.noiseState == 0) 0x6D2B79F5 else slot.noiseState
        x = x xor (x shl 13)
        x = x xor (x ushr 17)
        x = x xor (x shl 5)
        slot.noiseState = x
        val normalized = ((x and 0x00FFFFFF).toDouble() / 0x00800000.toDouble())
        return normalized - 1.0
    }

    // MARK: - VibrationEffect 多模式触觉引擎（仅受后台与销毁态拦截，不被 isMidiPaused 阻塞）

    private fun triggerHaptic(rawPattern: String, intensity: Double): Boolean {
        if (isAppBackgrounded || isDisposed) {
            return true
        }
        val vibrator = resolveVibrator() ?: return true
        val hasHardware = try {
            vibrator.hasVibrator()
        } catch (_: Throwable) {
            false
        }
        if (!hasHardware) {
            return true
        }

        val gain = intensity.coerceIn(0.05, 1.0)
        val normalized = rawPattern.replace("_", "").lowercase()

        fun amp(base: Int): Int = (base.toDouble() * gain).roundToInt().coerceIn(1, 255)

        val (timings, amplitudes) = when (normalized) {
            "beatpulse" -> longArrayOf(0L, 14L) to intArrayOf(0, amp(128))
            "perfecthit" -> longArrayOf(0L, 18L, 22L, 14L) to intArrayOf(0, amp(245), 0, amp(165))
            "parryclang" -> longArrayOf(0L, 20L, 12L, 65L) to intArrayOf(0, amp(255), 0, amp(175))
            "dashwhoosh" -> longArrayOf(0L, 35L, 10L, 55L) to intArrayOf(0, amp(115), 0, amp(148))
            "kinpurr" -> longArrayOf(0L, 55L, 18L, 65L, 18L, 55L) to intArrayOf(
                0,
                amp(105),
                0,
                amp(125),
                0,
                amp(95)
            )
            "bossshift" -> longArrayOf(0L, 45L, 16L, 140L, 18L, 70L) to intArrayOf(
                0,
                amp(255),
                0,
                amp(220),
                0,
                amp(190)
            )
            "evolutionchime" -> longArrayOf(0L, 22L, 38L, 26L, 38L, 34L, 16L, 130L) to intArrayOf(
                0,
                amp(155),
                0,
                amp(205),
                0,
                amp(255),
                0,
                amp(150)
            )
            "uitap" -> longArrayOf(0L, 10L) to intArrayOf(0, amp(95))
            else -> longArrayOf(0L, 12L) to intArrayOf(0, amp(110))
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = VibrationEffect.createWaveform(timings, amplitudes, -1)
                vibrator.vibrate(effect)
            } else {
                val totalDuration = timings.sum().coerceAtLeast(10L)
                @Suppress("DEPRECATION")
                vibrator.vibrate(totalDuration)
            }
        } catch (_: Throwable) {
            // 模拟器或无震动权限定制 ROM 静默降级返回 true
        }
        return true
    }

    private fun resolveVibrator(): Vibrator? {
        val ctx = applicationContext ?: return null
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                manager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                ctx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun cancelVibratorSafely() {
        try {
            resolveVibrator()?.cancel()
        } catch (_: Throwable) {
        }
    }

    private fun intArg(raw: Any?, fallback: Int, minVal: Int, maxVal: Int): Int {
        val parsed = when (raw) {
            is Number -> raw.toInt()
            is String -> raw.toIntOrNull() ?: fallback
            else -> fallback
        }
        return parsed.coerceIn(minVal, maxVal)
    }

    private fun doubleArg(raw: Any?, fallback: Double, minVal: Double, maxVal: Double): Double {
        val parsed = when (raw) {
            is Number -> raw.toDouble()
            is String -> raw.toDoubleOrNull() ?: fallback
            else -> fallback
        }
        val safeValue = if (parsed.isFinite()) parsed else fallback
        return safeValue.coerceIn(minVal, maxVal)
    }
}
