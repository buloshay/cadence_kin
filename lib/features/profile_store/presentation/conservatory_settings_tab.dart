import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';

/// 圣殿外观、操控方案、无障碍辅助与全球隐私合规设置标签页视图组件。
///
/// 【职责说明】集中呈现暗夜星穹/晨光草甸双极主题实时切换、单指混合/双指动作操控方案选择、
/// 节奏宽容度辅助（`+45ms`）、触觉反馈开关、主音量滑块、校准与图鉴快捷入口及全球合规隐私声明。
/// 【设计模式】受控无状态视图组件（Controlled Stateless Presentation Widget）。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），所有配置修改通过强类型回调交由外层状态容器与 `ILocalVault` 落盘。
class ConservatorySettingsTab extends StatelessWidget {
  /// 构造圣殿设置与无障碍合规标签页。
  const ConservatorySettingsTab({
    required this.themeMode,
    required this.controlScheme,
    required this.audioProfile,
    required this.onThemeModeSelected,
    required this.onControlSchemeSelected,
    required this.onAudioProfileChanged,
    this.onOpenCalibration,
    this.onOpenCodex,
    this.onReplayOnboarding,
    super.key,
  });

  /// 当前激活的双极视觉主题模式。
  final ThemeModeId themeMode;

  /// 当前激活的战斗操控方案。
  final ControlScheme controlScheme;

  /// 当前生效的声画延迟校准、节奏辅助、震动与主音量配置。
  final AudioLatencyProfile audioProfile;

  /// 切换双极视觉主题模式时的回调。
  final ValueChanged<ThemeModeId> onThemeModeSelected;

  /// 切换战斗操控方案时的回调。
  final ValueChanged<ControlScheme> onControlSchemeSelected;

  /// 更新任意音频或无障碍触觉配置项时的回调。
  final ValueChanged<AudioLatencyProfile> onAudioProfileChanged;

  /// 打开声画延迟校准实验室的可选导航回调。
  final VoidCallback? onOpenCalibration;

  /// 打开音律战地百科图鉴的可选导航回调。
  final VoidCallback? onOpenCodex;

  /// 重播唤醒试炼新手引导的可选导航回调。
  final VoidCallback? onReplayOnboarding;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinSpacing sp = theme.spacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _buildAppearanceThemeCard(theme),
        SizedBox(height: sp.md),
        _buildControlSchemeCard(theme),
        SizedBox(height: sp.md),
        _buildAudioAccessibilityCard(theme),
        SizedBox(height: sp.md),
        _buildGuidesAndCalibrationCard(theme),
        SizedBox(height: sp.md),
        _buildPrivacyAndComplianceCard(theme),
      ],
    );
  }

  /// 构建双极外观主题（`Twilight Conservatory` / `Sunlit Meadow`）切换卡片。
  Widget _buildAppearanceThemeCard(KinThemeData theme) {
    final KinSpacing sp = theme.spacing;
    final bool isTwilight = themeMode == ThemeModeId.twilightConservatory;
    final bool isSunlit = themeMode == ThemeModeId.sunlitMeadow;

    return KinCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinGlyphIcon(
                glyph: isTwilight ? KinIconGlyph.moon : KinIconGlyph.sun,
                size: 20.0,
                color: theme.colors.primary,
              ),
              SizedBox(width: sp.xs),
              Expanded(
                child: Text(
                  'Appearance Theme',
                  style: theme.typography.headline,
                ),
              ),
              KinBadge(
                label: themeMode.displayName,
                tone: KinBadgeTone.primary,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: sp.xxs),
          Text(
            'Hot-swap between nocturnal obsidian luminescence and botanical parchment daylight.',
            style: theme.typography.bodySmall,
          ),
          SizedBox(height: sp.sm),
          Wrap(
            spacing: sp.sm,
            runSpacing: sp.xs,
            children: <Widget>[
              KinButton(
                key: const Key('settings_theme_twilight'),
                label: 'Twilight Conservatory',
                leadingIcon: KinIconGlyph.moon,
                trailingIcon: isTwilight ? KinIconGlyph.check : null,
                variant: isTwilight
                    ? KinButtonVariant.primary
                    : KinButtonVariant.secondary,
                onPressed: () =>
                    onThemeModeSelected(ThemeModeId.twilightConservatory),
              ),
              KinButton(
                key: const Key('settings_theme_sunlit'),
                label: 'Sunlit Meadow',
                leadingIcon: KinIconGlyph.sun,
                trailingIcon: isSunlit ? KinIconGlyph.check : null,
                variant: isSunlit
                    ? KinButtonVariant.primary
                    : KinButtonVariant.secondary,
                onPressed: () => onThemeModeSelected(ThemeModeId.sunlitMeadow),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建战斗操控方案（`One-Thumb Hybrid` / `Twin-Thumb Action`）切换卡片。
  Widget _buildControlSchemeCard(KinThemeData theme) {
    final KinSpacing sp = theme.spacing;
    final bool isOneThumb = controlScheme == ControlScheme.oneThumbHybrid;
    final bool isTwinThumb = controlScheme == ControlScheme.twinThumbAction;

    return KinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinGlyphIcon(
                glyph: KinIconGlyph.arena,
                size: 20.0,
                color: theme.colors.accent,
              ),
              SizedBox(width: sp.xs),
              Expanded(
                child: Text(
                  'Combat Control Scheme',
                  style: theme.typography.headline,
                ),
              ),
              KinBadge(
                label: controlScheme.displayName,
                tone: KinBadgeTone.accent,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: sp.xxs),
          Text(
            'One-Thumb Hybrid blends glide movement with beat strikes; Twin-Thumb separates movement stick and action buttons.',
            style: theme.typography.bodySmall,
          ),
          SizedBox(height: sp.sm),
          Wrap(
            spacing: sp.sm,
            runSpacing: sp.xs,
            children: <Widget>[
              KinButton(
                key: const Key('settings_scheme_one_thumb'),
                label: 'One-Thumb Hybrid',
                leadingIcon: KinIconGlyph.play,
                trailingIcon: isOneThumb ? KinIconGlyph.check : null,
                variant: isOneThumb
                    ? KinButtonVariant.primary
                    : KinButtonVariant.secondary,
                onPressed: () =>
                    onControlSchemeSelected(ControlScheme.oneThumbHybrid),
              ),
              KinButton(
                key: const Key('settings_scheme_twin_thumb'),
                label: 'Twin-Thumb Action',
                leadingIcon: KinIconGlyph.sword,
                trailingIcon: isTwinThumb ? KinIconGlyph.check : null,
                variant: isTwinThumb
                    ? KinButtonVariant.primary
                    : KinButtonVariant.secondary,
                onPressed: () =>
                    onControlSchemeSelected(ControlScheme.twinThumbAction),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建音频与触觉无障碍辅助卡片（节奏宽容度 `+45ms`、震动反馈与主音量 `0%..100%` 滑块）。
  Widget _buildAudioAccessibilityCard(KinThemeData theme) {
    final KinSpacing sp = theme.spacing;
    final int volumePercent = (audioProfile.masterVolume * 100.0).round();

    return KinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinGlyphIcon(
                glyph: KinIconGlyph.musicNote,
                size: 20.0,
                color: theme.colors.primary,
              ),
              SizedBox(width: sp.xs),
              Expanded(
                child: Text(
                  'Audio & Tactile Accessibility',
                  style: theme.typography.headline,
                ),
              ),
              KinBadge(
                label:
                    'Offset ${audioProfile.offsetMs >= 0 ? '+${audioProfile.offsetMs}' : '${audioProfile.offsetMs}'} ms',
                tone: KinBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: sp.sm),
          _SettingsToggleRow(
            title: 'Cadence Assist',
            subtitle:
                'Widens PERFECT and GREAT beat windows by +45ms for relaxed play.',
            enabledValue: audioProfile.cadenceAssist,
            buttonKey: const Key('settings_toggle_cadence_assist'),
            onToggle: () => onAudioProfileChanged(
              audioProfile.copyWith(cadenceAssist: !audioProfile.cadenceAssist),
            ),
          ),
          SizedBox(height: sp.sm),
          _SettingsToggleRow(
            title: 'Haptic Feedback',
            subtitle:
                'Tactile beat pulses, counter-chime clangs, and Kin purring resonance.',
            enabledValue: audioProfile.hapticsEnabled,
            buttonKey: const Key('settings_toggle_haptics'),
            onToggle: () => onAudioProfileChanged(
              audioProfile.copyWith(
                hapticsEnabled: !audioProfile.hapticsEnabled,
              ),
            ),
          ),
          SizedBox(height: sp.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  'Master Volume',
                  style: theme.typography.title,
                ),
              ),
              Text(
                '$volumePercent%',
                key: const Key('settings_master_volume_value'),
                style: theme.typography.monoMetric,
              ),
            ],
          ),
          SizedBox(height: sp.xxs),
          KinSlider(
            key: const Key('settings_master_volume_slider'),
            value: audioProfile.masterVolume,
            min: 0.0,
            max: 1.0,
            divisions: 20,
            semanticLabel: 'Master Volume',
            onChanged: (double nextVol) {
              onAudioProfileChanged(
                audioProfile.copyWith(masterVolume: nextVol),
              );
            },
          ),
        ],
      ),
    );
  }

  /// 构建声画校准实验室、战地百科图鉴与唤醒引导重播快捷入口卡片。
  Widget _buildGuidesAndCalibrationCard(KinThemeData theme) {
    final KinSpacing sp = theme.spacing;
    return KinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Guides & Calibration',
            style: theme.typography.headline,
          ),
          SizedBox(height: sp.xxs),
          Text(
            'Fine-tune audio-visual sync or revisit interactive conservatory lessons at any time.',
            style: theme.typography.bodySmall,
          ),
          SizedBox(height: sp.sm),
          Wrap(
            spacing: sp.sm,
            runSpacing: sp.xs,
            children: <Widget>[
              KinButton(
                key: const Key('settings_open_calibration_btn'),
                label: 'Latency Calibration Lab',
                variant: KinButtonVariant.secondary,
                leadingIcon: KinIconGlyph.settings,
                onPressed: onOpenCalibration ?? _noopCallback,
              ),
              KinButton(
                key: const Key('settings_open_codex_btn'),
                label: 'Field Codex',
                variant: KinButtonVariant.secondary,
                leadingIcon: KinIconGlyph.info,
                onPressed: onOpenCodex ?? _noopCallback,
              ),
              KinButton(
                key: const Key('settings_replay_onboarding_btn'),
                label: 'Replay Awakening',
                variant: KinButtonVariant.ghost,
                leadingIcon: KinIconGlyph.undo,
                onPressed: onReplayOnboarding ?? _noopCallback,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建全球隐私保护、无广告追踪与排除中国大陆发行的合规信息卡片。
  Widget _buildPrivacyAndComplianceCard(KinThemeData theme) {
    final KinSpacing sp = theme.spacing;
    return KinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinGlyphIcon(
                glyph: KinIconGlyph.shield,
                size: 18.0,
                color: theme.colors.success,
              ),
              SizedBox(width: sp.xs),
              Expanded(
                child: Text(
                  'Global Privacy & Support',
                  style: theme.typography.title,
                ),
              ),
              const KinBadge(
                label: 'Version 1.0.0',
                tone: KinBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: sp.xs),
          Text(
            'Zero Ad Trackers · Offline Local Vault · Excl. Mainland China · Support: support@cadencekin.app · Version 1.0.0',
            style: theme.typography.bodySmall,
          ),
          SizedBox(height: sp.xxs),
          Text(
            'All companion progress, settings, and achievement records stay encrypted inside your local device vault with zero personal profiling.',
            style: theme.typography.caption,
          ),
        ],
      ),
    );
  }

  /// 当宿主未注入外部导航回调时保持按钮可点击态的空操作兜底函数。
  static void _noopCallback() {}
}

class _SettingsToggleRow extends StatelessWidget {
  /// 构造单行无障碍开关控制项（右侧按钮强制满足 `>= 48x48dp` 触控热区）。
  const _SettingsToggleRow({
    required this.title,
    required this.subtitle,
    required this.enabledValue,
    required this.buttonKey,
    required this.onToggle,
  });

  /// 开关配置项英文标题。
  final String title;

  /// 开关配置项英文辅助说明。
  final String subtitle;

  /// 当前布尔开启状态。
  final bool enabledValue;

  /// 交互按钮语义测试键。
  final Key buttonKey;

  /// 点击切换布尔状态的回调。
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(title, style: theme.typography.title),
              const SizedBox(height: 2.0),
              Text(subtitle, style: theme.typography.bodySmall),
            ],
          ),
        ),
        SizedBox(width: theme.spacing.sm),
        KinButton(
          key: buttonKey,
          label: enabledValue ? 'ON' : 'OFF',
          compact: true,
          leadingIcon: enabledValue ? KinIconGlyph.check : KinIconGlyph.close,
          variant:
              enabledValue ? KinButtonVariant.primary : KinButtonVariant.secondary,
          semanticLabel: '$title ${enabledValue ? 'On' : 'Off'}',
          onPressed: onToggle,
        ),
      ],
    );
  }
}
