#version 460 core

// 战斗舞台星盘能量场着色器（Impeller 兼容）
// 职责：渲染 360 度战斗舞台的径向节拍扩散环、星云底噪、Boss 过载强度与受击闪脉冲。
// 铁律：所有输出必须严格预乘 Alpha（fragColor = vec4(rgb * alpha, alpha)），防止浅色模式出现灰白晕斑。

#include <flutter/runtime_effect.glsl>

// 视口分辨率（逻辑像素宽高）
uniform vec2 uSize;
// 连续运行时间（秒）
uniform float uTime;
// 当前节拍相位（0.0 ~ 1.0，每拍循环一次）
uniform float uBeatPhase;
// 主题主色调（归一化 RGB）
uniform vec3 uPrimaryRGB;
// 主题辅色调（归一化 RGB）
uniform vec3 uAccentRGB;
// 主题极性开关（0.0 表示暗夜星穹，1.0 表示晨光草甸）
uniform float uIsLight;
// Boss 过载强度（0.0 ~ 1.0，越接近 1.0 星盘脉动越炽烈）
uniform float uOverdrive;
// 受击或完美格挡瞬时闪脉冲强度（0.0 ~ 1.0）
uniform float uHitFlash;

// 最终预乘 Alpha 片元输出
out vec4 fragColor;

// 二维哈希伪随机数，用于星云噪声与微粒
float hash21(vec2 p) {
  p = fract(p * vec2(234.34, 435.345));
  p += dot(p, p + 34.23);
  return fract(p.x * p.y);
}

// 平滑值噪声，构造战斗舞台深空星云底噪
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
  float phase = fract(uBeatPhase);
  float overdrive = clamp(uOverdrive, 0.0, 1.0);
  float hitFlash = clamp(uHitFlash, 0.0, 1.0);
  float isLight = clamp(uIsLight, 0.0, 1.0);

  // 星盘刻线：12 方位音律射线
  float spokeWave = pow(abs(cos(angle * 6.0 + uTime * (0.18 + 0.45 * overdrive))), 18.0);
  float astrolabeRing = exp(-pow((dist - 0.34) * 32.0, 2.0)) + exp(-pow((dist - 0.62) * 26.0, 2.0));

  // 径向节拍扩散环：随 uBeatPhase 从中心向外扩散
  float pulseRadius = 0.08 + 0.78 * phase;
  float pulseRing = exp(-pow((dist - pulseRadius) * (16.0 - 4.0 * overdrive), 2.0)) * (1.0 - phase * 0.85);

  // 星云旋转底噪
  float rot = uTime * (0.10 + 0.25 * overdrive);
  mat2 rotMat = mat2(cos(rot), -sin(rot), sin(rot), cos(rot));
  vec2 nebulaCoord = rotMat * centered * 3.2;
  float nebula = 0.6 * valueNoise(nebulaCoord) + 0.4 * valueNoise(nebulaCoord * 2.15 - uTime * 0.14);

  // 过载红金色偏向与受击高光
  vec3 overdriveTint = vec3(0.95, 0.36, 0.26);
  vec3 baseColor = mix(uAccentRGB, uPrimaryRGB, clamp(nebula * 0.75 + pulseRing * 0.65, 0.0, 1.0));
  baseColor = mix(baseColor, overdriveTint, overdrive * (0.45 + 0.35 * pulseRing));

  // 受击闪脉冲边缘增强
  float edgeMask = smoothstep(0.28, 0.85, dist);
  vec3 flashColor = mix(uPrimaryRGB, vec3(1.0, 0.96, 0.88), 0.55);
  vec3 rgb = mix(baseColor, flashColor, hitFlash * (0.45 + 0.55 * edgeMask));

  // 细腻星尘颗粒
  float dust = (hash21(fragCoord + fract(uTime * 23.0) * 61.0) - 0.5) * 0.035;
  rgb = clamp(rgb + vec3(dust), 0.0, 1.0);

  // 双极不透明度计算：暗夜模式更深邃，晨光模式保持通透不发灰
  float intensity =
      nebula * 0.20 +
      astrolabeRing * 0.22 +
      spokeWave * 0.10 * smoothstep(0.12, 0.65, dist) +
      pulseRing * (0.36 + 0.24 * overdrive) +
      hitFlash * (0.28 + 0.22 * edgeMask);

  float darkAlpha = clamp(intensity * 0.85, 0.0, 0.86);
  float lightAlpha = clamp(intensity * 0.34, 0.0, 0.40);
  float alpha = mix(darkAlpha, lightAlpha, isLight);

  // 严格预乘 Alpha 输出
  fragColor = vec4(rgb * alpha, alpha);
}
