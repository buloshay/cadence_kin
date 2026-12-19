#version 460 core

// 战斗舞台神圣星盘双谐波能量场着色器（Impeller 兼容）
// 职责：叠合于 combat_arena_stage.png 之上，渲染主拍金波 + 半拍青波同心涟漪、神圣罗盘射线、赤金过载日冕与受击冲击闪晕。
// 铁律：保持完全一致的 uniform 顺序与槽位（0..12），且所有输出严格预乘 Alpha（fragColor = vec4(rgb * alpha, alpha)）。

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
// [11] Boss 过载强度（0.0 ~ 1.0）
uniform float uOverdrive;
// [12] 受击或完美格挡瞬时闪脉冲强度（0.0 ~ 1.0）
uniform float uHitFlash;

// 最终预乘 Alpha 片元输出
out vec4 fragColor;

// 二维哈希伪随机数
float hash21(vec2 p) {
  p = fract(p * vec2(234.34, 435.345));
  p += dot(p, p + 34.23);
  return fract(p.x * p.y);
}

// 平滑二维值噪声
float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
    mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
    u.y
  );
}

void main() {
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 centered = (fragCoord - 0.5 * safeSize) / min(safeSize.x, safeSize.y);

  float dist = length(centered);
  float angle = atan(centered.y, centered.x);
  float phasePrimary = fract(uBeatPhase);
  float phaseHalf = fract(uBeatPhase + 0.5);
  float downbeatSnap = exp(-4.5 * phasePrimary);
  float overdrive = clamp(uOverdrive, 0.0, 1.0);
  float hitFlash = clamp(uHitFlash, 0.0, 1.0);
  float isLight = clamp(uIsLight, 0.0, 1.0);

  // 1. 神圣罗盘放射射线与多层星盘刻度环（中心留透，清晰衬托舞台纹理与主角）
  float rotSpeed = uTime * (0.14 + 0.40 * overdrive);
  float radialMask = smoothstep(0.11, 0.38, dist) * (1.0 - smoothstep(0.60, 0.95, dist));
  float majorRays = pow(abs(cos(angle * 6.0 + rotSpeed)), 20.0);
  float vernierRays = pow(abs(cos(angle * 12.0 - rotSpeed * 0.65)), 28.0) * 0.55;
  float compassRays = (majorRays + vernierRays) * radialMask;

  float ringInner = exp(-pow((dist - 0.27) * 38.0, 2.0));
  float ringMid = exp(-pow((dist - 0.47) * 34.0, 2.0));
  float ringOuter = exp(-pow((dist - 0.67) * 28.0, 2.0));
  float astrolabeRings = ringInner * 0.75 + ringMid * 0.90 + ringOuter * 0.70;

  // 2. 双谐波同心节拍声波环（主拍皇金涟漪 + 半拍幽青泛音环）
  float goldRadius = 0.07 + 0.79 * phasePrimary;
  float goldSharpness = 18.0 - 4.5 * overdrive;
  float goldWave = exp(-pow((dist - goldRadius) * goldSharpness, 2.0)) * (1.0 - phasePrimary * 0.82);

  float cyanRadius = 0.09 + 0.72 * phaseHalf;
  float cyanWave = exp(-pow((dist - cyanRadius) * 20.0, 2.0)) * (1.0 - phaseHalf * 0.86);

  // 3. 旋涡星云纹理与赤金过载日冕（uOverdrive 升高时点燃环形熔金烈焰）
  float swirl = rotSpeed * 0.85 - dist * (1.2 + 1.6 * overdrive);
  mat2 rotMat = mat2(cos(swirl), -sin(swirl), sin(swirl), cos(swirl));
  vec2 nebulaUv = rotMat * centered * 3.4;
  float nebula = 0.62 * valueNoise(nebulaUv) + 0.38 * valueNoise(nebulaUv * 2.2 - uTime * 0.18);

  float coronaBand = exp(-pow((dist - (0.50 + 0.04 * sin(angle * 4.0 - uTime * 2.4))) * 6.5, 2.0));
  float coronaFlame = overdrive * coronaBand * (0.55 + 0.65 * nebula + 0.30 * downbeatSnap);

  // 4. 受击 / 完美格挡冲击波暗角闪脉冲（uHitFlash > 0）
  float shockRadius = 0.18 + 0.56 * (1.0 - hitFlash);
  float shockRing = hitFlash * exp(-pow((dist - shockRadius) * 22.0, 2.0));
  float vignetteEdge = smoothstep(0.24, 0.86, dist);
  float flashBurst = hitFlash * (0.38 * vignetteEdge + 0.75 * shockRing + 0.22);

  // 5. 多层色彩合成
  vec3 goldCrest = mix(uPrimaryRGB, vec3(1.0, 0.95, 0.80), 0.36);
  vec3 cyanCrest = mix(uAccentRGB, vec3(0.84, 0.99, 1.0), 0.24);
  vec3 crimsonCorona = mix(vec3(0.96, 0.24, 0.18), vec3(1.0, 0.76, 0.24), clamp(nebula * 0.8 + goldWave * 0.5, 0.0, 1.0));

  vec3 harmonicRgb = mix(uAccentRGB, uPrimaryRGB, clamp(nebula * 0.55 + compassRays * 0.65, 0.0, 1.0));
  harmonicRgb = mix(harmonicRgb, cyanCrest, clamp(cyanWave * 0.85, 0.0, 1.0));
  harmonicRgb = mix(harmonicRgb, goldCrest, clamp(goldWave * 0.92 + astrolabeRings * 0.35, 0.0, 1.0));
  harmonicRgb = mix(harmonicRgb, crimsonCorona, clamp(coronaFlame * 0.95 + overdrive * 0.34, 0.0, 0.92));

  vec3 flashTint = mix(goldCrest, vec3(1.0, 0.97, 0.91), 0.62);
  vec3 rgb = mix(harmonicRgb, flashTint, clamp(flashBurst, 0.0, 1.0));

  float dust = (hash21(fragCoord + fract(uTime * 23.0) * 61.0) - 0.5) * mix(0.028, 0.014, isLight);
  rgb = clamp(rgb + vec3(dust), 0.0, 1.0);

  // 6. 与 combat_arena_stage.png 自然叠合的清透不透明度曲线
  float intensity =
      nebula * 0.13 * smoothstep(0.08, 0.62, dist) +
      astrolabeRings * (0.20 + 0.08 * downbeatSnap) +
      compassRays * (0.15 + 0.10 * overdrive) +
      goldWave * (0.40 + 0.20 * overdrive) +
      cyanWave * 0.28 +
      coronaFlame * 0.46 +
      flashBurst * 0.58;

  float darkAlpha = clamp(intensity * 0.84, 0.0, 0.84);
  float lightAlpha = clamp(intensity * 0.35, 0.0, 0.40);
  float alpha = mix(darkAlpha, lightAlpha, isLight);

  // 严格预乘 Alpha 输出
  fragColor = vec4(rgb * alpha, alpha);
}
