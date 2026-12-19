#version 460 core

// 庇护所动态极光星尘能量场着色器（Impeller 兼容）
// 职责：渲染庇护所双极主题（暗夜星穹 / 晨光草甸）的流光丝绸极光带、上升闪烁谐音星尘、双环节拍声波涟漪与胶片微粒。
// 铁律：保持完全一致的 uniform 顺序与槽位（0..10），且所有输出严格预乘 Alpha（fragColor = vec4(rgb * alpha, alpha)）。

#include <flutter/runtime_effect.glsl>

// [0, 1] 视口分辨率（逻辑像素宽高）
uniform vec2 uSize;
// [2] 连续运行时间（秒）
uniform float uTime;
// [3] 当前节拍相位（0.0 ~ 1.0，每拍循环一次）
uniform float uBeatPhase;
// [4, 5, 6] 主题主色调（归一化 RGB）
uniform vec3 uPrimaryRGB;
// [7, 8, 9] 主题辅色调（归一化 RGB）
uniform vec3 uAccentRGB;
// [10] 主题极性开关（0.0 表示暗夜星穹，1.0 表示晨光草甸）
uniform float uIsLight;

// 最终预乘 Alpha 片元输出
out vec4 fragColor;

// 二维哈希伪随机数（0.0 ~ 1.0）
float hash21(vec2 p) {
  p = fract(p * vec2(127.1, 311.7));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

// 二维哈希伪随机向量
vec2 hash22(vec2 p) {
  float n = hash21(p);
  return vec2(n, hash21(p + vec2(19.19, 73.41)));
}

// 平滑二维值噪声
float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// 三阶分形布朗运动，生成丝滑气韵流场
float fbm(vec2 p) {
  float v = 0.0;
  v += 0.54 * valueNoise(p);
  v += 0.30 * valueNoise(p * 2.05 + vec2(3.1, 1.7));
  v += 0.16 * valueNoise(p * 4.13 - vec2(1.9, 2.8));
  return v;
}

// 单层上升闪烁谐音星尘粒子场
float stardustLayer(vec2 uv, float scale, float riseSpeed, float timeSec) {
  vec2 scrolled = vec2(
    uv.x * scale + sin(uv.y * 3.2 + timeSec * 0.35) * 0.22,
    (uv.y + timeSec * riseSpeed) * scale
  );
  vec2 cell = floor(scrolled);
  vec2 local = fract(scrolled) - 0.5;
  vec2 rnd = hash22(cell);

  // 稀疏度门控，仅保留精选星点
  float gate = step(0.76, rnd.x);
  vec2 jitter = (rnd - 0.5) * 0.52;
  float d = length(local - jitter);

  float twinkle = 0.5 + 0.5 * sin(timeSec * (2.2 + rnd.y * 3.6) + rnd.x * 6.28318);
  float core = smoothstep(0.11, 0.012, d) * (0.35 + 0.65 * twinkle);
  return gate * core;
}

void main() {
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = fragCoord / safeSize;
  float aspect = safeSize.x / safeSize.y;

  // 保持宽高比的中心化坐标（略偏舞台中上部以呼应合唱灵宠位置）
  vec2 centered = (fragCoord - vec2(0.5, 0.46) * safeSize) / min(safeSize.x, safeSize.y);
  float dist = length(centered);

  float phase = fract(uBeatPhase);
  float halfPhase = fract(uBeatPhase + 0.5);
  float beatEnvelope = exp(-4.0 * phase);
  float isLight = clamp(uIsLight, 0.0, 1.0);

  // 1. 丝绸天穹极光带（三道流淌起伏的光幕）
  vec2 flowUv = centered * 1.85 + vec2(uTime * 0.06, -uTime * 0.035);
  float warp = fbm(flowUv + vec2(uTime * 0.03, -uTime * 0.02));

  float waveA = centered.y + 0.18 + 0.16 * sin(centered.x * 2.4 + uTime * 0.42 + warp * 2.2);
  float ribbonA = exp(-abs(waveA) * 7.5) * smoothstep(1.05, 0.05, abs(centered.x) * 0.72);

  float waveB = centered.y - 0.06 + 0.14 * cos(centered.x * 3.1 - uTime * 0.34 + warp * 1.8);
  float ribbonB = exp(-abs(waveB) * 9.0) * (0.65 + 0.35 * sin(uTime * 0.7 + centered.x * 2.0));

  float waveC = (centered.y * 0.85 + centered.x * 0.35) + 0.08 + 0.12 * sin(centered.x * 1.9 + uTime * 0.28);
  float ribbonC = exp(-abs(waveC) * 10.5) * warp;

  float auroraSilk = clamp(ribbonA * 0.72 + ribbonB * 0.58 + ribbonC * 0.48, 0.0, 1.25);

  // 2. 多环谐音节拍脉冲波（主拍金波 + 半拍泛音青环）
  float r1 = 0.12 + 0.68 * phase;
  float pulseWave1 = exp(-pow((dist - r1) * 15.0, 2.0)) * (1.0 - phase) * (0.85 + 0.25 * beatEnvelope);

  float r2 = 0.10 + 0.58 * halfPhase;
  float pulseWave2 = exp(-pow((dist - r2) * 18.0, 2.0)) * (1.0 - halfPhase) * 0.65;

  float sanctuaryCore = exp(-dist * (2.15 - 0.32 * beatEnvelope));

  // 3. 上升闪烁谐音星尘微粒（远近两层视差漂移）
  vec2 starUv = vec2(uv.x * max(aspect, 0.65), 1.0 - uv.y);
  float motesNear = stardustLayer(starUv, 9.5, 0.032, uTime);
  float motesFar = stardustLayer(starUv + vec2(0.37, 0.19), 15.0, 0.019, uTime + 4.7);
  float stardust = clamp((motesNear + motesFar * 0.68) * (0.82 + 0.38 * beatEnvelope), 0.0, 1.0);

  // 4. 色彩调和：暗夜星穹深邃璀璨，晨光草甸温润灿金不发灰
  vec3 warmCrest = vec3(1.0, 0.95, 0.82);
  vec3 silkTint = mix(uPrimaryRGB, uAccentRGB, clamp(ribbonB * 0.75 + warp * 0.45, 0.0, 1.0));
  silkTint = mix(silkTint, warmCrest, clamp(auroraSilk * 0.28 + stardust * 0.55, 0.0, 0.75));

  vec3 waveTint = mix(uPrimaryRGB, uAccentRGB, clamp(pulseWave2 / max(pulseWave1 + pulseWave2, 0.001), 0.0, 1.0));
  vec3 darkPalette = mix(silkTint, waveTint, clamp((pulseWave1 + pulseWave2) * 0.65, 0.0, 0.85));
  darkPalette = mix(darkPalette, warmCrest, stardust * 0.52);

  // 浅色羊皮纸模式下偏暖琥珀与晨曦金辉，杜绝冷灰污浊感
  vec3 sunlitGold = mix(uPrimaryRGB, vec3(1.0, 0.90, 0.66), 0.52);
  vec3 sunlitTeal = mix(uAccentRGB, vec3(0.92, 0.98, 0.94), 0.38);
  vec3 lightPalette = mix(sunlitGold, sunlitTeal, clamp(ribbonB * 0.45 + pulseWave2 * 0.45, 0.0, 0.72));
  lightPalette = mix(lightPalette, vec3(1.0, 0.97, 0.88), stardust * 0.45 + pulseWave1 * 0.25);

  vec3 auraColor = mix(darkPalette, lightPalette, isLight);

  // 细腻动态胶片纹理
  float grain = (hash21(fragCoord + fract(uTime * 17.0) * 97.0) - 0.5) * mix(0.032, 0.016, isLight);
  vec3 rgb = clamp(auraColor + vec3(grain), 0.0, 1.0);

  // 双极不透明度包络：保留底层插画通透度
  float darkAlpha = clamp(
      sanctuaryCore * 0.34 +
      auroraSilk * 0.30 +
      pulseWave1 * 0.28 +
      pulseWave2 * 0.18 +
      stardust * 0.42 +
      beatEnvelope * 0.07,
      0.0,
      0.80
  );
  float lightAlpha = clamp(
      sanctuaryCore * 0.14 +
      auroraSilk * 0.13 +
      pulseWave1 * 0.15 +
      pulseWave2 * 0.09 +
      stardust * 0.18 +
      beatEnvelope * 0.035,
      0.0,
      0.32
  );
  float alpha = mix(darkAlpha, lightAlpha, isLight);

  // 严格预乘 Alpha 输出
  fragColor = vec4(rgb * alpha, alpha);
}
