# AGENTS.md — Cadence Kin 开发与 Gauntlet-Loop 宪章

## 1. 产品定位与市场红线
- **产品名称**：Cadence Kin（Beat-Driven Companion-Raising Action Game）
- **Bundle ID / Application ID**：`com.cadencekin.app`
- **目标商店**：Apple App Store（iOS / iPadOS）与 Google Play（Android），**100% 英文界面与全球商店元数据**，**明确不上架中国大陆市场**。
- **反同质化（Anti-4.3）硬规定**：
  - 严禁在 `lib/` 中导入 `package:flutter/material.dart` 或 `package:flutter/cupertino.dart`。全部界面必须基于 `package:flutter/widgets.dart` 与 `lib/design_system/` 自绘控件、120Hz `CustomPainter` 战斗舞台与精灵画布，以及 Impeller GLSL Fragment Shader。
  - **核心差异化融合**：360° 动作肉鸽闪避格挡战斗 × 真实多轨 SMF Type-1 `.mid` 节拍编舞与即时音色合成 × 音律灵宠（Kin）手势抚摸/喂食/词条天赋/遗物镶嵌/三阶进化养成（每只灵宠真实解锁并演奏对应 MIDI 声部与专属战斗连携技）。
  - **四层渐进新手引导**：从零文本阻塞的**唤醒孵蛋仪式**起步，经 4 个可玩性渐进试玩试炼（移动打击 → 节拍冲刺闪避 → 完美格挡反制与共鸣爆发 → 庇护所抚摸喂食）与**声画延迟校准实验室**，再由跨章节**语境微教练卡**与**图鉴实验室**兜底。

## 2. 六大设计原则与核心设计模式强制约束
1. **单一职责 (SRP)**、**开闭原则 (OCP)**、**里氏替换 (LSP)**、**接口隔离 (ISP)**、**依赖倒置 (DIP)**、**迪米特法则 (LoD)**。
2. 必用设计模式：
   - **抽象工厂 (Abstract Factory)**：`IKinThemeFactory` 派生 `TwilightConservatoryFactory`（暗夜星穹）与 `SunlitMeadowFactory`（晨光草甸）双极设计系统。
   - **策略模式 (Strategy)**：4 种音色触觉材料策略（`ISensoryMaterialStrategy`）、4 种灵宠爆发连携技策略（`ISynergyBurstStrategy`）、5 类敌人与 4 位章节 Boss 行为策略（`IEnemyBehaviorStrategy`）。
   - **状态模式 (State)**：4 阶段渐进新手引导状态机（`IOnboardingState`）与战斗生命周期状态机（`ICombatPhaseState`）。
   - **观察者模式 (Observer)**：`IDomainEventBus` 解耦战斗物理/养成领域事件与音画、震动、粒子及成就系统响应。
   - **装饰器模式 (Decorator)**：`GrainAuraDecorator`、`BeatGlowDecorator`、`HardBevelDecorator`、`TelegraphPulseDecorator`。
   - **命令模式 (Command)**：庇护所喂食、遗物装备、天赋激活与灵宠命名全部封装为支持 Undo / Redo 的 `IGameCommand`。

## 3. 文本极性与中文注释铁律
- **UI 英文铁律**：所有面向玩家的文本（标题、按钮、教学提示、灵宠描述、结算文案、曲目名、商店元数据）100% 使用地道英文，`lib/` 非注释字符串字面量严禁出现任何 CJK 字符。
- **代码文档全中文**：所有公开类型（`class` / `enum` / `mixin` / `extension`）必须包含含 `【职责说明】`、`【设计模式】`、`【设计原则】` 三标签的简体中文 `///` 文档注释；所有公开方法/构造器/字段及 GLSL 着色器必须具备规范简体中文注释。

## 4. 目录结构规范
```text
lib/
├── core/                  # 领域事件总线、Command 撤销栈、State 基类、持久化仓库、DI
├── design_system/         # 双极主题抽象工厂、装饰器、120Hz 灵宠绘制器、全非标控件
├── sensory_engine/        # 纯 Dart SMF MIDI 解析编译、4 音色触觉策略、双端原生音频/震动桥接
├── features/
│   ├── combat/            # 360° 节拍动作物理引擎、多相 Boss AI、双操控模式战斗舞台
│   ├── sanctuary/         # 音律灵宠三阶进化、交互抚摸物理、料理喂食、天赋树、遗物锻造、声部合奏
│   ├── onboarding/        # 孵蛋唤醒、4 试炼交互引导、声画校准实验室、语境微教练卡、图鉴
│   ├── campaign/          # 24 曲 4 幕渐进曲库星图、曲前节奏练习实验室、每日无尽回响
│   └── profile_store/     # StoreKit 2 / Play Billing 7 内购、18 项成就、无障碍与合规设置
├── app.dart
└── main.dart
```
