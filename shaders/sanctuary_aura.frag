#version 460 core

// 庇护所动态能量场着色器（Impeller 兼容）
// 职责：渲染庇护所双极主题（暗夜星穹 / 晨光草甸）的呼吸流光背景、节拍光环与细腻胶片颗粒。
// 铁律：所有输出必须严格预乘 Alpha（fragColor = vec4(rgb * alpha, alpha)），防止浅色模式出现灰白晕斑。

#include <flutter/runtime_effect.glsl>

// 视口分辨率（逻辑像素宽高）
uniform vec2 uSize;
// 连续运行时间（秒）
uniform float uTime;
// 当前节拍相位（0.0 ~ 1.0，每拍循环一次）
uniform float uBeatPhase;
// 主题主色调（线性化前的归一化 RGB）
uniform vec3 uPrimaryRGB;
// 主题辅色调（归一化 RGB）
uniform vec3 uAccentRGB;
// 主题极性开关（0.0 表示暗夜星穹，1.0 表示晨光草甸）
uniform float uIsLight;

// 最终预乘 Alpha 片元输出
out vec4 fragColor;

// 二维哈希伪随机数，用于程序化颗粒与柔和云雾
float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

// 平滑值噪声，构造柔和的能量云层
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

// 两层分形布朗运动，模拟流动乐谱微光
float fbm(vec2 p) {
  float v = 0.0;
  v += 0.62 * valueNoise(p);
  v += 0.38 * valueNoise(p * 2.07 + vec2(3.1, 1.7));
  return v;
}

void main() {
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = fragCoord / safeSize;

  // 保持宽高比的中心化坐标
  vec2 centered = (fragCoord - 0.5 * safeSize) / min(safeSize.x, safeSize.y);
  float dist = length(centered);

  // 节拍衰减包络：每拍起始明亮，随后平滑回落
  float beatEnvelope = exp(-4.2 * fract(uBeatPhase));
  float breath = 0.5 + 0.5 * sin(uTime * 0.9);

  // 流动能量雾场
  vec2 flowUv = centered * 2.1 + vec2(uTime * 0.08, -uTime * 0.05);
  float mist = fbm(flowUv + vec2(fbm(flowUv * 1.3 - uTime * 0.04)));

  // 柔和径向光环与音律涟漪
  float coreGlow = exp(-dist * (2.3 - 0.35 * beatEnvelope));
  float rippleRadius = 0.18 + 0.62 * fract(uBeatPhase);
  float ripple = exp(-pow((dist - rippleRadius) * 14.0, 2.0)) * (1.0 - fract(uBeatPhase));

  // 混合主色与辅色，兼顾暗夜星穹与晨光草甸的视觉通透度
  vec3 auraColor = mix(uPrimaryRGB, uAccentRGB, clamp(mist * 0.85 + uv.y * 0.25, 0.0, 1.0));
  auraColor = mix(auraColor, uPrimaryRGB, clamp(ripple * 0.75, 0.0, 1.0));

  // 细腻胶片颗粒（随时间和像素位置轻微抖动）
  float grain = (hash21(fragCoord + fract(uTime * 17.0) * 97.0) - 0.5) * 0.04;

  // 根据亮暗模式分别控制不透明度曲线，避免浅色羊皮纸发灰
  float darkAlpha = clamp(coreGlow * 0.42 + mist * 0.24 + ripple * 0.28 + beatEnvelope * 0.08, 0.0, 0.78);
  float lightAlpha = clamp(coreGlow * 0.18 + mist * 0.11 + ripple * 0.16 + beatEnvelope * 0.04, 0.0, 0.36);
  float alpha = mix(darkAlpha, lightAlpha, clamp(uIsLight, 0.0, 1.0));

  vec3 rgb = clamp(auraColor + vec3(grain), 0.0, 1.0);

  // 严格预乘 Alpha 输出
  fragColor = vec4(rgb * alpha, alpha);
}
