import AVFoundation
import CoreHaptics
import Flutter
import UIKit
import os

/// 原生低延迟多声部实时 MIDI 合成器与 Core Haptics 触觉反馈插件。
///
/// 【职责说明】监听 `com.cadencekin.app/sensory` 方法通道，基于 `AVAudioEngine` + `AVAudioSourceNode`
/// 实时物理合成五种特征截然不同的灵宠与打击乐音色，并通过 `CHHapticEngine` 输出八种高精度触觉波形；
/// 严格隔离系统前后台挂起状态（`isAppBackgrounded`）与业务层 MIDI 暂停状态（`isMidiPaused`）。
/// 【设计模式】桥接模式（Bridge Pattern）iOS 平台实现端 + 对象池模式（Voice Pool）固定声部复用。
/// 【设计原则】单一职责原则（SRP）、锁地址不动性契约与防御式降级原则：通过堆分配固定指针持有
/// `os_unfair_lock_s` 满足 C 原语地址稳定与 Swift Exclusivity 要求；通过 `hapticLock` 消除触觉多线程竞态；
/// 在模拟器或不支持触觉硬件的设备上静默安全降级，绝不崩溃。
public final class CadenceSensoryPlugin: NSObject, FlutterPlugin {
  /// 与 Dart 层 `MethodChannelSensoryBridge` 严格对齐的方法通道名称。
  public static let channelName = "com.cadencekin.app/sensory"

  /// 保护共享实例引用的互斥锁。
  private static let registryLock = NSLock()

  /// 当前宿主注册的活跃感官插件弱引用，供 `AppDelegate` / `SceneDelegate` 生命周期钩子统一暂停或恢复。
  private static weak var sharedInstance: CadenceSensoryPlugin?

  /// 合成器音色类别内部枚举。
  private enum SynthTimbre: Int {
    case solarHarp = 0
    case tideFlute = 1
    case astralCarillon = 2
    case emberDrum = 3
    case percussion = 4

    /// 根据通道名与音色字符串解析物理合成类别。
    static func resolve(timbre: String, channel: Int) -> SynthTimbre {
      switch timbre.lowercased() {
      case "solar_harp":
        return .solarHarp
      case "tide_flute":
        return .tideFlute
      case "astral_carillon":
        return .astralCarillon
      case "ember_drum":
        return .emberDrum
      case "percussion":
        return .percussion
      default:
        if channel == 9 { return .percussion }
        if channel == 1 { return .tideFlute }
        if channel == 2 { return .astralCarillon }
        if channel == 3 { return .emberDrum }
        return .solarHarp
      }
    }
  }

  /// 单个复音声部状态结构体（值类型预分配，渲染线程零 GC/ARC 开销）。
  private struct VoiceSlot {
    var active: Bool = false
    var timbre: SynthTimbre = .solarHarp
    var pitch: Int = 69
    var baseFreq: Double = 440.0
    var velocityGain: Double = 0.0
    var phase: Double = 0.0
    var modPhase: Double = 0.0
    var subPhase: Double = 0.0
    var elapsedSec: Double = 0.0
    var durationSec: Double = 0.25
    var releaseSec: Double = 0.12
    var noiseState: UInt32 = 0x1234_5678
    var prevNoise: Double = 0.0
    var generation: UInt64 = 0
  }

  /// 复音池声部上限（20 声部，处于 16~24 安全区间）。
  private static let maxVoices: Int = 20

  /// 堆分配固定内存地址的自旋互斥锁指针，严格遵守 `os_unfair_lock` 不可移动地址契约与 Swift 独占访问规则。
  private let voiceLock: UnsafeMutablePointer<os_unfair_lock_s> = {
    let ptr = UnsafeMutablePointer<os_unfair_lock_s>.allocate(capacity: 1)
    ptr.initialize(to: os_unfair_lock_s())
    return ptr
  }()

  /// 保护 `AVAudioEngine` 图构建、路由切换与启停操作的互斥锁（锁序层级：`audioGraphLock` -> `voiceLock`）。
  private let audioGraphLock = NSLock()

  /// 保护 `CHHapticEngine` 实例与 `needsHapticRestart` 状态位跨线程并发读写的互斥锁。
  private let hapticLock = NSLock()

  /// 固定长度复音声部池（受 `voiceLock` 保护）。
  private var voices: [VoiceSlot] = Array(repeating: VoiceSlot(), count: 20)

  /// 自增声部代数序号，用于在满池时淘汰最早声部（受 `voiceLock` 保护）。
  private var voiceSequence: UInt64 = 0

  /// 全局主音量增益 0.0 ~ 1.0（受 `voiceLock` 保护）。
  private var masterVolume: Double = 0.85

  /// 当前音频采样率（默认 44100 Hz，启动及路由切换时对齐硬件采样率，受 `voiceLock` 保护）。
  private var sampleRate: Double = 44100.0

  /// 系统应用/场景是否处于失活或后台挂起态（受 `voiceLock` 保护）。
  private var isAppBackgrounded: Bool = false

  /// Dart 业务层是否通过 MethodChannel 显式暂停了 MIDI 回放（受 `voiceLock` 保护，绝不阻塞 UI/游戏触觉）。
  private var isMidiPaused: Bool = false

  /// 插件是否已执行销毁（受 `voiceLock` 保护）。
  private var isDisposed: Bool = false

  /// 底层实时音频图引擎（受 `audioGraphLock` 保护）。
  private var audioEngine: AVAudioEngine?

  /// 实时 PCM 样本合成源节点（受 `audioGraphLock` 保护）。
  private var sourceNode: AVAudioSourceNode?

  /// 音频引擎是否已完成节点挂载（受 `audioGraphLock` 保护）。
  private var isAudioGraphConfigured: Bool = false

  /// 当前硬件是否支持 Core Haptics。
  private let supportsCoreHaptics: Bool

  /// Core Haptics 触觉引擎实例（受 `hapticLock` 保护，不支持硬件或模拟器上为空）。
  private var hapticEngine: CHHapticEngine?

  /// 触觉引擎是否需要重新启动（受 `hapticLock` 保护）。
  private var needsHapticRestart: Bool = true

  /// 初始化多感官插件实例并探测触觉硬件能力与生命周期通知。
  ///
  /// 【职责说明】检测当前设备硬件是否支持 `CHHapticEngine`，并挂载前后台、音频中断及路由切换观察者。
  /// 【设计模式】惰性资源初始化模式（Lazy Hardware Initialization）。
  /// 【设计原则】防御式编程原则，构造阶段不强占音频硬件，直到显式调用 `warmup` 或触发音符。
  public override init() {
    if #available(iOS 13.0, *) {
      self.supportsCoreHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    } else {
      self.supportsCoreHaptics = false
    }
    super.init()
    registerLifecycleNotifications()
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
    disposeEngine()
    voiceLock.deinitialize(count: 1)
    voiceLock.deallocate()
  }

  /// 向 Flutter 插件注册表绑定 `com.cadencekin.app/sensory` 通道处理器。
  ///
  /// 【职责说明】完成通道初始化并记录共享实例引用，便于宿主 `AppDelegate` / `SceneDelegate` 联动管理。
  /// 【设计模式】工厂注册模式（Plugin Registrar Factory）。
  /// 【设计原则】依赖倒置原则（DIP），Dart 侧仅依赖通道协议而不耦合原生类名。
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = CadenceSensoryPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)

    registryLock.lock()
    sharedInstance = instance
    registryLock.unlock()
  }

  /// 系统级退后台挂起全局共享感官插件的音频图与触觉硬件资源（供 `AppDelegate` / `SceneDelegate` 调用）。
  ///
  /// 【职责说明】标记 `isAppBackgrounded = true`，清空活跃声部并挂起 `AVAudioEngine` 与 `CHHapticEngine`。
  /// 【设计模式】外观模式（Lifecycle Facade）。
  /// 【设计原则】单一职责原则（SRP），集中收敛宿主失活与退后台清理动作。
  public static func pauseSharedResources() {
    registryLock.lock()
    let instance = sharedInstance
    registryLock.unlock()
    instance?.pauseFromLifecycle()
  }

  /// 系统级回前台唤醒全局共享感官插件的音频图与触觉引擎（供 `AppDelegate` / `SceneDelegate` 调用）。
  ///
  /// 【职责说明】复位 `isAppBackgrounded = false`，在未处于 MIDI 暂停时恢复音频图并预热触觉引擎。
  /// 【设计模式】外观模式（Lifecycle Facade）。
  /// 【设计原则】状态隔离原则，尊重业务层 `isMidiPaused` 状态，不在暂停菜单下强行出声。
  public static func resumeSharedResources() {
    registryLock.lock()
    let instance = sharedInstance
    registryLock.unlock()
    instance?.resumeFromLifecycle()
  }

  /// 彻底销毁并释放全局共享感官插件的音频节点与触觉引擎（供 `applicationWillTerminate` 调用）。
  ///
  /// 【职责说明】断开 `AVAudioSourceNode`、停止 `AVAudioEngine` 与 `CHHapticEngine`，释放底层硬件句柄。
  /// 【设计模式】资源确定性清理模式（Deterministic Disposal）。
  /// 【设计原则】防御式编程，确保进程退出或引擎重建时无悬挂实时线程回调。
  public static func disposeSharedResources() {
    registryLock.lock()
    let instance = sharedInstance
    sharedInstance = nil
    registryLock.unlock()
    instance?.disposeEngine()
  }

  /// 分发处理来自 Dart `MethodChannelSensoryBridge` 的全部方法调用。
  ///
  /// 【职责说明】解析通道参数、钳位边界值并路由至音频合成器或 Core Haptics 执行器。
  /// 【设计模式】命令分发模式（Command Dispatcher）。
  /// 【设计原则】接口隔离与容错返回原则，MethodChannel `pause`/`resume` 仅管理 `isMidiPaused` 而不阻断触觉反馈。
  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "warmup":
      result(warmupEngine())

    case "playMidiNote":
      guard let args = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      let channel = Self.intArg(args["channel"], fallback: 0, min: 0, max: 15)
      let timbre = (args["timbre"] as? String) ?? "solar_harp"
      let pitch = Self.intArg(args["pitch"], fallback: 69, min: 0, max: 127)
      let velocity = Self.intArg(args["velocity"], fallback: 96, min: 1, max: 127)
      let durationMs = Self.intArg(args["durationMs"], fallback: 220, min: 1, max: 60000)
      result(
        triggerMidiNote(
          channel: channel,
          timbre: timbre,
          pitch: pitch,
          velocity: velocity,
          durationMs: durationMs
        )
      )

    case "triggerHaptic":
      let args = call.arguments as? [String: Any]
      let pattern = (args?["pattern"] as? String) ?? "ui_tap"
      let intensity = Self.doubleArg(args?["intensity"], fallback: 1.0, min: 0.0, max: 1.0)
      result(triggerHapticPattern(pattern: pattern, intensity: intensity))

    case "setMasterVolume":
      let volume: Double
      if let args = call.arguments as? [String: Any] {
        volume = Self.doubleArg(args["volume"], fallback: 0.85, min: 0.0, max: 1.0)
      } else if let direct = call.arguments as? NSNumber {
        volume = min(1.0, max(0.0, direct.doubleValue))
      } else {
        volume = 0.85
      }
      os_unfair_lock_lock(voiceLock)
      masterVolume = volume
      os_unfair_lock_unlock(voiceLock)
      result(true)

    case "stopAll":
      clearAllVoices()
      result(true)

    case "pause":
      result(pauseMidiFromChannel())

    case "resume":
      result(resumeMidiFromChannel())

    #if targetEnvironment(simulator)
    case "getLaunchCaptureRoute":
      if let envValue = ProcessInfo.processInfo.environment["CADENCE_CAPTURE_ROUTE"]?
        .trimmingCharacters(in: .whitespacesAndNewlines),
        !envValue.isEmpty
      {
        result(envValue)
        return
      }
      for arg in ProcessInfo.processInfo.arguments {
        if arg.hasPrefix("--capture-route=") {
          let route = String(arg.dropFirst("--capture-route=".count))
            .trimmingCharacters(in: .whitespacesAndNewlines)
          if !route.isEmpty {
            result(route)
            return
          }
        }
      }
      result(nil)
    #endif

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - 锁封装辅助方法

  @inline(__always)
  private func withHapticLock<T>(_ body: () -> T) -> T {
    hapticLock.lock()
    defer { hapticLock.unlock() }
    return body()
  }

  @inline(__always)
  private func readLifecycleFlags() -> (isBackgrounded: Bool, isMidiPaused: Bool, isDisposed: Bool) {
    os_unfair_lock_lock(voiceLock)
    let flags = (isAppBackgrounded, isMidiPaused, isDisposed)
    os_unfair_lock_unlock(voiceLock)
    return flags
  }

  // MARK: - 生命周期通知与音频路由切换管理

  /// 注册系统前后台切换、音频会话中断及耳机/蓝牙路由变更通知。
  private func registerLifecycleNotifications() {
    let center = NotificationCenter.default
    center.addObserver(
      self,
      selector: #selector(handleAppWillResignActive),
      name: UIApplication.willResignActiveNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(handleAppDidEnterBackground),
      name: UIApplication.didEnterBackgroundNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(handleAppWillEnterForeground),
      name: UIApplication.willEnterForegroundNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(handleAppDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(handleAudioSessionInterruption(_:)),
      name: AVAudioSession.interruptionNotification,
      object: AVAudioSession.sharedInstance()
    )
    center.addObserver(
      self,
      selector: #selector(handleAudioRouteChange(_:)),
      name: AVAudioSession.routeChangeNotification,
      object: AVAudioSession.sharedInstance()
    )
  }

  @objc private func handleAppWillResignActive() {
    pauseFromLifecycle()
  }

  @objc private func handleAppDidEnterBackground() {
    pauseFromLifecycle()
  }

  @objc private func handleAppWillEnterForeground() {
    resumeFromLifecycle()
  }

  @objc private func handleAppDidBecomeActive() {
    resumeFromLifecycle()
  }

  @objc private func handleAudioSessionInterruption(_ notification: Notification) {
    guard
      let userInfo = notification.userInfo,
      let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
      let type = AVAudioSession.InterruptionType(rawValue: typeValue)
    else {
      return
    }
    switch type {
    case .began:
      clearAllVoices()
      audioGraphLock.lock()
      if let engine = audioEngine, engine.isRunning {
        engine.pause()
      }
      audioGraphLock.unlock()
      stopHapticEngineSafely()

    case .ended:
      let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
      let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
      let flags = readLifecycleFlags()
      if options.contains(.shouldResume) && !flags.isBackgrounded && !flags.isDisposed {
        if !flags.isMidiPaused {
          _ = ensureAudioEngineRunning(forceRebuildOnSampleRateChange: true)
        }
        prepareHapticEngineIfSupported()
      }

    @unknown default:
      break
    }
  }

  @objc private func handleAudioRouteChange(_ notification: Notification) {
    let flags = readLifecycleFlags()
    if flags.isDisposed || flags.isBackgrounded {
      return
    }

    if let userInfo = notification.userInfo,
      let reasonVal = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
      let reason = AVAudioSession.RouteChangeReason(rawValue: reasonVal),
      reason == .oldDeviceUnavailable
    {
      // 耳机拔出时先清空瞬态残音，防止外放突发刺耳余音
      clearAllVoices()
    }

    audioGraphLock.lock()
    let wasConfigured = isAudioGraphConfigured
    audioGraphLock.unlock()

    if wasConfigured && !flags.isMidiPaused {
      _ = ensureAudioEngineRunning(forceRebuildOnSampleRateChange: true)
    }
  }

  /// 预热低延迟音频会话、`AVAudioEngine` 合成节点及 `CHHapticEngine`。
  private func warmupEngine() -> Bool {
    let flags = readLifecycleFlags()
    if flags.isDisposed || flags.isBackgrounded {
      return false
    }
    os_unfair_lock_lock(voiceLock)
    isMidiPaused = false
    os_unfair_lock_unlock(voiceLock)

    let audioOk = ensureAudioEngineRunning(forceRebuildOnSampleRateChange: true)
    prepareHapticEngineIfSupported()
    return audioOk
  }

  /// MethodChannel `pause`：仅标记 MIDI 回放暂停并清空活跃 MIDI 声部，绝不禁用 UI/游戏触觉引擎。
  private func pauseMidiFromChannel() -> Bool {
    os_unfair_lock_lock(voiceLock)
    isMidiPaused = true
    for index in 0..<Self.maxVoices {
      voices[index].active = false
    }
    os_unfair_lock_unlock(voiceLock)
    return true
  }

  /// MethodChannel `resume`：解除 MIDI 回放暂停标志，并在非后台态时按需恢复音频图。
  private func resumeMidiFromChannel() -> Bool {
    os_unfair_lock_lock(voiceLock)
    isMidiPaused = false
    let backgrounded = isAppBackgrounded
    let disposed = isDisposed
    os_unfair_lock_unlock(voiceLock)

    if disposed || backgrounded {
      return true
    }

    audioGraphLock.lock()
    let configured = isAudioGraphConfigured
    audioGraphLock.unlock()

    if configured {
      return ensureAudioEngineRunning(forceRebuildOnSampleRateChange: true)
    }
    return true
  }

  /// 系统前后台生命周期挂起：标记后台态、清空声部并停止 `AVAudioEngine` 与 `CHHapticEngine`。
  private func pauseFromLifecycle() {
    os_unfair_lock_lock(voiceLock)
    isAppBackgrounded = true
    for index in 0..<Self.maxVoices {
      voices[index].active = false
    }
    os_unfair_lock_unlock(voiceLock)

    audioGraphLock.lock()
    if let engine = audioEngine, engine.isRunning {
      engine.pause()
    }
    audioGraphLock.unlock()

    stopHapticEngineSafely()
  }

  /// 系统前后台生命周期唤醒：解除后台态，恢复触觉引擎并在非 MIDI 暂停时恢复音频引擎。
  private func resumeFromLifecycle() {
    os_unfair_lock_lock(voiceLock)
    if isDisposed {
      os_unfair_lock_unlock(voiceLock)
      return
    }
    isAppBackgrounded = false
    let midiPaused = isMidiPaused
    os_unfair_lock_unlock(voiceLock)

    audioGraphLock.lock()
    let configured = isAudioGraphConfigured
    audioGraphLock.unlock()

    if configured && !midiPaused {
      _ = ensureAudioEngineRunning(forceRebuildOnSampleRateChange: true)
    }
    prepareHapticEngineIfSupported()
  }

  /// 确保音频会话与 `AVAudioSourceNode` 处于活跃输出状态，并在硬件采样率变更时安全重建音频图。
  private func ensureAudioEngineRunning(forceRebuildOnSampleRateChange: Bool = false) -> Bool {
    let flags = readLifecycleFlags()
    if flags.isDisposed || flags.isBackgrounded {
      return false
    }

    let session = AVAudioSession.sharedInstance()
    do {
      try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
      try? session.setPreferredIOBufferDuration(0.005)
      try session.setActive(true)
    } catch {
      // 模拟器或受限音频环境下继续尝试默认音频图，不抛未捕获异常
    }

    audioGraphLock.lock()
    defer { audioGraphLock.unlock() }

    if forceRebuildOnSampleRateChange, isAudioGraphConfigured, let existingEngine = audioEngine {
      let hwRate = existingEngine.outputNode.inputFormat(forBus: 0).sampleRate
      let sessionRate = session.sampleRate
      let candidateRate = hwRate > 8000 ? hwRate : (sessionRate > 8000 ? sessionRate : 44100.0)

      os_unfair_lock_lock(voiceLock)
      let currentRate = sampleRate
      os_unfair_lock_unlock(voiceLock)

      if abs(candidateRate - currentRate) > 1.0 {
        if existingEngine.isRunning {
          existingEngine.stop()
        }
        if let oldNode = sourceNode {
          existingEngine.detach(oldNode)
        }
        sourceNode = nil
        audioEngine = nil
        isAudioGraphConfigured = false
      }
    }

    if !isAudioGraphConfigured {
      let engine = AVAudioEngine()
      let outputFormat = engine.outputNode.inputFormat(forBus: 0)
      let sessionRate = session.sampleRate
      let detectedRate = outputFormat.sampleRate > 8000
        ? outputFormat.sampleRate
        : (sessionRate > 8000 ? sessionRate : 44100.0)

      os_unfair_lock_lock(voiceLock)
      self.sampleRate = detectedRate
      os_unfair_lock_unlock(voiceLock)

      guard
        let renderFormat = AVAudioFormat(
          standardFormatWithSampleRate: detectedRate,
          channels: 2
        )
      else {
        return false
      }

      let node = AVAudioSourceNode(format: renderFormat) {
        [weak self] isSilence, _, frameCount, audioBufferList -> OSStatus in
        guard let strongSelf = self else {
          isSilence.pointee = true
          Self.silenceAudioBuffers(audioBufferList)
          return noErr
        }
        strongSelf.renderAudioFrames(
          frameCount: Int(frameCount),
          audioBufferList: audioBufferList,
          isSilence: isSilence
        )
        return noErr
      }

      engine.attach(node)
      engine.connect(node, to: engine.mainMixerNode, format: renderFormat)
      self.audioEngine = engine
      self.sourceNode = node
      self.isAudioGraphConfigured = true
    }

    guard let engine = self.audioEngine else {
      return false
    }

    if !engine.isRunning {
      do {
        engine.prepare()
        try engine.start()
      } catch {
        return false
      }
    }
    return true
  }

  /// 幂等释放全部底层音频节点与触觉引擎实例（保证在 `deinit` 释放 `voiceLock` 前彻底停止音频回调）。
  private func disposeEngine() {
    os_unfair_lock_lock(voiceLock)
    isDisposed = true
    isAppBackgrounded = true
    for index in 0..<Self.maxVoices {
      voices[index].active = false
    }
    os_unfair_lock_unlock(voiceLock)

    audioGraphLock.lock()
    if let engine = audioEngine {
      if engine.isRunning {
        engine.stop()
      }
      if let node = sourceNode {
        engine.detach(node)
      }
    }
    sourceNode = nil
    audioEngine = nil
    isAudioGraphConfigured = false
    audioGraphLock.unlock()

    let engineToStop: CHHapticEngine? = withHapticLock {
      let current = hapticEngine
      hapticEngine = nil
      needsHapticRestart = true
      return current
    }
    if supportsCoreHaptics {
      engineToStop?.stop(completionHandler: nil)
    }
  }

  /// 清空所有正在发声的复音声部槽位。
  private func clearAllVoices() {
    os_unfair_lock_lock(voiceLock)
    for index in 0..<Self.maxVoices {
      voices[index].active = false
    }
    os_unfair_lock_unlock(voiceLock)
  }

  // MARK: - 实时多声部物理合成引擎

  /// 分配或抢占复音声部槽位并写入 MIDI 音符包络参数；后台态直接返回 `false` 严禁复活引擎。
  private func triggerMidiNote(
    channel: Int,
    timbre: String,
    pitch: Int,
    velocity: Int,
    durationMs: Int
  ) -> Bool {
    os_unfair_lock_lock(voiceLock)
    if isAppBackgrounded || isDisposed {
      os_unfair_lock_unlock(voiceLock)
      return false
    }
    if isMidiPaused {
      isMidiPaused = false
    }
    os_unfair_lock_unlock(voiceLock)

    audioGraphLock.lock()
    let running = audioEngine?.isRunning ?? false
    audioGraphLock.unlock()

    if !running {
      if !ensureAudioEngineRunning() {
        // 即使模拟器无音频输出设备导致 start 失败，也不崩溃
      }
    }

    let resolvedTimbre = SynthTimbre.resolve(timbre: timbre, channel: channel)
    let freq = 440.0 * pow(2.0, Double(pitch - 69) / 12.0)
    let normalizedVel = pow(Double(velocity) / 127.0, 0.82)
    let holdSec = max(0.025, min(12.0, Double(durationMs) / 1000.0))

    let releaseSec: Double
    switch resolvedTimbre {
    case .solarHarp:
      releaseSec = 0.28
    case .tideFlute:
      releaseSec = 0.22
    case .astralCarillon:
      releaseSec = 0.46
    case .emberDrum:
      releaseSec = 0.24
    case .percussion:
      releaseSec = (pitch >= 46) ? 0.26 : 0.11
    }

    os_unfair_lock_lock(voiceLock)
    if isAppBackgrounded || isDisposed {
      os_unfair_lock_unlock(voiceLock)
      return false
    }

    voiceSequence &+= 1
    let seq = voiceSequence

    var chosenIndex = 0
    var foundFree = false
    for idx in 0..<Self.maxVoices where !voices[idx].active {
      chosenIndex = idx
      foundFree = true
      break
    }

    if !foundFree {
      var oldestGen = UInt64.max
      for idx in 0..<Self.maxVoices {
        if voices[idx].generation < oldestGen {
          oldestGen = voices[idx].generation
          chosenIndex = idx
        }
      }
    }

    let seed = UInt32(truncatingIfNeeded: seq &* 0x9E37_79B9 ^ UInt64(pitch &* 131 + velocity))
    voices[chosenIndex] = VoiceSlot(
      active: true,
      timbre: resolvedTimbre,
      pitch: pitch,
      baseFreq: freq,
      velocityGain: normalizedVel,
      phase: 0.0,
      modPhase: 0.0,
      subPhase: 0.0,
      elapsedSec: 0.0,
      durationSec: holdSec,
      releaseSec: releaseSec,
      noiseState: seed == 0 ? 0xA5A5_5A5A : seed,
      prevNoise: 0.0,
      generation: seq
    )
    os_unfair_lock_unlock(voiceLock)

    return true
  }

  /// 实时音频线程回调：逐帧混合所有活跃声部并执行 `tanh` 软限幅防爆音。
  private func renderAudioFrames(
    frameCount: Int,
    audioBufferList: UnsafeMutablePointer<AudioBufferList>,
    isSilence: UnsafeMutablePointer<ObjCBool>
  ) {
    if frameCount <= 0 {
      return
    }

    os_unfair_lock_lock(voiceLock)
    if isDisposed || isAppBackgrounded || isMidiPaused {
      os_unfair_lock_unlock(voiceLock)
      isSilence.pointee = true
      Self.silenceAudioBuffers(audioBufferList)
      return
    }

    let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
    let invSampleRate = 1.0 / max(8000.0, sampleRate)
    let twoPi = Double.pi * 2.0
    let currentVolume = masterVolume
    var anyActiveVoice = false

    for frame in 0..<frameCount {
      var mixedSample: Double = 0.0

      for idx in 0..<Self.maxVoices {
        if !voices[idx].active {
          continue
        }
        anyActiveVoice = true

        var slot = voices[idx]
        let t = slot.elapsedSec
        let totalLife = slot.durationSec + slot.releaseSec
        if t >= totalLife {
          voices[idx].active = false
          continue
        }

        var rawWave: Double = 0.0
        var env: Double = 0.0

        switch slot.timbre {
        case .solarHarp:
          let attack = min(1.0, t / 0.008)
          let naturalDecay = exp(-t * 4.2)
          let tailFade = t > slot.durationSec
            ? max(0.0, 1.0 - (t - slot.durationSec) / slot.releaseSec)
            : 1.0
          env = attack * naturalDecay * tailFade

          let h1 = sin(slot.phase)
          let h2 = 0.44 * sin(2.0 * slot.phase) * exp(-t * 3.0)
          let h3 = 0.21 * sin(3.0 * slot.phase) * exp(-t * 5.5)
          let h4 = 0.09 * sin(4.0 * slot.phase) * exp(-t * 8.5)
          rawWave = (h1 + h2 + h3 + h4) * 0.76

          slot.phase += twoPi * slot.baseFreq * invSampleRate

        case .tideFlute:
          let breathAttack = 0.5 * (1.0 - cos(min(1.0, t / 0.048) * Double.pi))
          let sustainDecay = exp(-max(0.0, t - 0.048) * 1.15)
          let releaseFade = t > slot.durationSec
            ? 0.5 * (1.0 + cos(min(1.0, (t - slot.durationSec) / slot.releaseSec) * Double.pi))
            : 1.0
          env = breathAttack * sustainDecay * releaseFade

          let vibrato = 1.0 + 0.0045 * sin(twoPi * 5.4 * t)
          let fundamental = 0.78 * sin(slot.phase)
          let secondHarmonic = 0.22 * sin(2.0 * slot.phase + 0.35)
          let breathAir = 0.04 * Self.nextWhiteNoise(&slot.noiseState) * exp(-t * 14.0)
          rawWave = (fundamental + secondHarmonic + breathAir) * 0.78

          slot.phase += twoPi * (slot.baseFreq * vibrato) * invSampleRate

        case .astralCarillon:
          let attack = min(1.0, t / 0.003)
          let bellDecay = exp(-t * 2.85)
          let tailFade = t > slot.durationSec
            ? max(0.0, 1.0 - (t - slot.durationSec) / slot.releaseSec)
            : 1.0
          env = attack * bellDecay * tailFade

          let modIndex = 2.15 * exp(-t * 5.8)
          let fmCarrier = sin(slot.phase + modIndex * sin(slot.modPhase))
          let crystalShimmer = 0.24 * sin(slot.subPhase) * exp(-t * 8.2)
          rawWave = (fmCarrier + crystalShimmer) * 0.72

          slot.phase += twoPi * slot.baseFreq * invSampleRate
          slot.modPhase += twoPi * (slot.baseFreq * 2.756) * invSampleRate
          slot.subPhase += twoPi * (slot.baseFreq * 5.404) * invSampleRate

        case .emberDrum:
          let attack = min(1.0, t / 0.005)
          let drumDecay = exp(-t * 6.8)
          let tailFade = t > slot.durationSec
            ? max(0.0, 1.0 - (t - slot.durationSec) / slot.releaseSec)
            : 1.0
          env = attack * drumDecay * tailFade

          let instFreq = slot.baseFreq * (1.0 + 0.85 * exp(-t * 46.0))
          let subBody = sin(slot.phase)
          let warmOver = 0.32 * sin(slot.modPhase) * exp(-t * 12.0)
          let malletThump = 0.14 * Self.nextWhiteNoise(&slot.noiseState) * exp(-t * 55.0)
          rawWave = (subBody + warmOver + malletThump) * 0.92

          slot.phase += twoPi * instFreq * invSampleRate
          slot.modPhase += twoPi * (instFreq * 1.52) * invSampleRate

        case .percussion:
          let noise = Self.nextWhiteNoise(&slot.noiseState)
          if slot.pitch <= 37 {
            env = min(1.0, t / 0.002) * exp(-t * 13.5)
            let kickFreq = 46.0 + 112.0 * exp(-t * 62.0)
            let click = 0.22 * sin(slot.modPhase) * exp(-t * 95.0)
            rawWave = (sin(slot.phase) + click) * 0.98
            slot.phase += twoPi * kickFreq * invSampleRate
            slot.modPhase += twoPi * 920.0 * invSampleRate
          } else if slot.pitch >= 38 && slot.pitch <= 40 {
            env = min(1.0, t / 0.002) * exp(-t * 17.0)
            let bodyFreq = 182.0 + 55.0 * exp(-t * 45.0)
            let body = 0.48 * sin(slot.phase) * exp(-t * 10.0)
            let snareWire = 0.72 * (noise - 0.35 * slot.prevNoise)
            slot.prevNoise = noise
            rawWave = (body + snareWire) * 0.88
            slot.phase += twoPi * bodyFreq * invSampleRate
          } else if slot.pitch >= 42 {
            let decayRate = (slot.pitch == 42 || slot.pitch == 44) ? 34.0 : 9.5
            env = min(1.0, t / 0.0015) * exp(-t * decayRate)
            let highPassNoise = noise - slot.prevNoise
            slot.prevNoise = noise
            let metallicA = sin(slot.phase) >= 0 ? 0.22 : -0.22
            let metallicB = sin(slot.modPhase) >= 0 ? 0.18 : -0.18
            rawWave = (0.68 * highPassNoise + (metallicA + metallicB) * exp(-t * (decayRate * 1.3))) * 0.72
            slot.phase += twoPi * 3410.0 * invSampleRate
            slot.modPhase += twoPi * 4870.0 * invSampleRate
          } else {
            env = min(1.0, t / 0.003) * exp(-t * 12.0)
            let tomFreq = slot.baseFreq * (1.0 + 0.45 * exp(-t * 35.0))
            rawWave = (0.85 * sin(slot.phase) + 0.15 * noise * exp(-t * 40.0)) * 0.85
            slot.phase += twoPi * tomFreq * invSampleRate
          }
        }

        if slot.phase > twoPi * 1024.0 {
          slot.phase = slot.phase.truncatingRemainder(dividingBy: twoPi)
        }
        if slot.modPhase > twoPi * 1024.0 {
          slot.modPhase = slot.modPhase.truncatingRemainder(dividingBy: twoPi)
        }
        if slot.subPhase > twoPi * 1024.0 {
          slot.subPhase = slot.subPhase.truncatingRemainder(dividingBy: twoPi)
        }

        slot.elapsedSec = t + invSampleRate
        if env < 0.0004 && t > 0.06 {
          slot.active = false
        }
        voices[idx] = slot
        mixedSample += rawWave * env * slot.velocityGain
      }

      let scaled = mixedSample * 0.34 * currentVolume
      let limitedSample = Float(tanh(scaled))

      for buffer in ablPointer {
        guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
        let channelCount = Int(buffer.mNumberChannels)
        if channelCount <= 1 {
          data[frame] = limitedSample
        } else {
          let baseOffset = frame * channelCount
          for ch in 0..<channelCount {
            data[baseOffset + ch] = limitedSample
          }
        }
      }
    }

    os_unfair_lock_unlock(voiceLock)
    if !anyActiveVoice {
      isSilence.pointee = true
    }
  }

  /// 将音频输出缓冲区全部清零。
  private static func silenceAudioBuffers(
    _ audioBufferList: UnsafeMutablePointer<AudioBufferList>
  ) {
    let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
    for buffer in ablPointer {
      guard let data = buffer.mData else { continue }
      memset(data, 0, Int(buffer.mDataByteSize))
    }
  }

  /// 无锁确定性 Xorshift32 伪随机白噪声发生器（返回值域 `[-1.0, 1.0]`）。
  @inline(__always)
  private static func nextWhiteNoise(_ state: inout UInt32) -> Double {
    var x = state == 0 ? 0x6D2B_79F5 : state
    x ^= x << 13
    x ^= x >> 17
    x ^= x << 5
    state = x
    let normalized = Double(x & 0x00FF_FFFF) / Double(0x0080_0000)
    return normalized - 1.0
  }

  // MARK: - Core Haptics 高精度线程安全触觉引擎

  /// 在 `hapticLock` 保护下安全停止 `CHHapticEngine` 并标记待重启。
  private func stopHapticEngineSafely() {
    guard supportsCoreHaptics else {
      return
    }
    let engineToStop: CHHapticEngine? = withHapticLock {
      needsHapticRestart = true
      return hapticEngine
    }
    engineToStop?.stop(completionHandler: nil)
  }

  /// 在支持 Core Haptics 的真机上通过 `hapticLock` 线程安全初始化并启动 `CHHapticEngine`。
  @discardableResult
  private func prepareHapticEngineIfSupported() -> CHHapticEngine? {
    guard supportsCoreHaptics else {
      return nil
    }
    let flags = readLifecycleFlags()
    if flags.isDisposed || flags.isBackgrounded {
      return nil
    }

    return withHapticLock {
      if hapticEngine == nil {
        do {
          let engine = try CHHapticEngine()
          engine.isAutoShutdownEnabled = true
          engine.stoppedHandler = { [weak self] _ in
            self?.withHapticLock {
              self?.needsHapticRestart = true
            }
          }
          engine.resetHandler = { [weak self] in
            guard let strongSelf = self else { return }
            strongSelf.withHapticLock {
              strongSelf.needsHapticRestart = true
            }
            DispatchQueue.main.async { [weak strongSelf] in
              guard let target = strongSelf else { return }
              let currentFlags = target.readLifecycleFlags()
              if !currentFlags.isBackgrounded && !currentFlags.isDisposed {
                _ = target.prepareHapticEngineIfSupported()
              }
            }
          }
          self.hapticEngine = engine
          self.needsHapticRestart = true
        } catch {
          self.hapticEngine = nil
          self.needsHapticRestart = true
          return nil
        }
      }

      guard let engine = self.hapticEngine else {
        return nil
      }

      if self.needsHapticRestart {
        do {
          try engine.start()
          self.needsHapticRestart = false
        } catch {
          self.needsHapticRestart = true
          return nil
        }
      }

      return engine
    }
  }

  /// 触发八种跨端标准触觉波形；仅在后台/已销毁时静默拦截，绝不被 `isMidiPaused` 阻塞。
  private func triggerHapticPattern(pattern: String, intensity: Double) -> Bool {
    guard supportsCoreHaptics else {
      return true
    }
    let flags = readLifecycleFlags()
    if flags.isDisposed || flags.isBackgrounded {
      return true
    }

    let gain = Float(min(1.0, max(0.05, intensity)))
    let events = buildHapticEvents(for: pattern, gain: gain)
    guard !events.isEmpty else {
      return true
    }

    guard let engine = prepareHapticEngineIfSupported() else {
      return true
    }

    do {
      let chPattern = try CHHapticPattern(events: events, parameters: [])
      let player = try engine.makePlayer(with: chPattern)
      try player.start(atTime: CHHapticTimeImmediate)
    } catch {
      withHapticLock {
        needsHapticRestart = true
      }
    }
    return true
  }

  /// 同时兼容 `snake_case`（Dart `wireKey`）与 `camelCase` 的八种触觉事件编排构造器。
  private func buildHapticEvents(for rawPattern: String, gain: Float) -> [CHHapticEvent] {
    let normalized = rawPattern.replacingOccurrences(of: "_", with: "").lowercased()

    func transient(_ time: TimeInterval, _ intensity: Float, _ sharpness: Float) -> CHHapticEvent {
      return CHHapticEvent(
        eventType: .hapticTransient,
        parameters: [
          CHHapticEventParameter(parameterID: .hapticIntensity, value: min(1.0, intensity * gain)),
          CHHapticEventParameter(parameterID: .hapticSharpness, value: min(1.0, max(0.0, sharpness))),
        ],
        relativeTime: time
      )
    }

    func continuous(
      _ time: TimeInterval,
      duration: TimeInterval,
      _ intensity: Float,
      _ sharpness: Float
    ) -> CHHapticEvent {
      return CHHapticEvent(
        eventType: .hapticContinuous,
        parameters: [
          CHHapticEventParameter(parameterID: .hapticIntensity, value: min(1.0, intensity * gain)),
          CHHapticEventParameter(parameterID: .hapticSharpness, value: min(1.0, max(0.0, sharpness))),
        ],
        relativeTime: time,
        duration: duration
      )
    }

    switch normalized {
    case "beatpulse":
      return [transient(0.0, 0.48, 0.56)]

    case "perfecthit":
      return [
        transient(0.0, 0.95, 0.88),
        transient(0.038, 0.58, 0.95),
      ]

    case "parryclang":
      return [
        transient(0.0, 1.0, 0.98),
        continuous(0.012, duration: 0.085, 0.62, 0.86),
      ]

    case "dashwhoosh":
      return [
        transient(0.0, 0.42, 0.36),
        continuous(0.008, duration: 0.115, 0.54, 0.26),
      ]

    case "kinpurr":
      return [
        continuous(0.0, duration: 0.22, 0.44, 0.18),
        transient(0.06, 0.34, 0.24),
        transient(0.14, 0.38, 0.26),
      ]

    case "bossshift":
      return [
        transient(0.0, 1.0, 0.28),
        continuous(0.015, duration: 0.26, 0.86, 0.22),
        transient(0.14, 0.78, 0.32),
      ]

    case "evolutionchime":
      return [
        transient(0.0, 0.62, 0.72),
        transient(0.085, 0.80, 0.84),
        transient(0.170, 1.0, 0.96),
        continuous(0.180, duration: 0.26, 0.56, 0.74),
      ]

    case "uitap":
      return [transient(0.0, 0.35, 0.70)]

    default:
      return [transient(0.0, 0.40, 0.60)]
    }
  }

  // MARK: - 参数安全解析工具

  private static func intArg(_ raw: Any?, fallback: Int, min lower: Int, max upper: Int) -> Int {
    let parsed: Int
    if let intVal = raw as? Int {
      parsed = intVal
    } else if let numVal = raw as? NSNumber {
      parsed = numVal.intValue
    } else {
      parsed = fallback
    }
    return Swift.min(upper, Swift.max(lower, parsed))
  }

  private static func doubleArg(
    _ raw: Any?,
    fallback: Double,
    min lower: Double,
    max upper: Double
  ) -> Double {
    let parsed: Double
    if let dblVal = raw as? Double {
      parsed = dblVal
    } else if let numVal = raw as? NSNumber {
      parsed = numVal.doubleValue
    } else {
      parsed = fallback
    }
    return Swift.min(upper, Swift.max(lower, parsed))
  }
}
