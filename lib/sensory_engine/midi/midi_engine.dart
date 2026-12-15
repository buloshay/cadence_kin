export 'beat_clock.dart';
export 'combat_choreography_compiler.dart';
export 'smf_midi_parser.dart';
export 'tempo_map.dart';

/// 纯 Dart MIDI 编舞引擎元数据描述符。
///
/// 【职责说明】集中声明 SMF 解析与战斗编舞编译引擎支持的格式、声部映射与版本信息。
/// 【设计模式】外观模式（Facade）聚合导出入口与不可变描述符。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），调用方只需导入 midi_engine.dart 即可使用全套 MIDI 能力。
class MidiEngineManifest {
  /// 私有构造器，防止外部实例化纯静态引擎描述符。
  const MidiEngineManifest._();

  /// MIDI 编舞引擎语义化版本号。
  static const String engineVersion = '1.0.0';

  /// 标准声部与 MIDI 通道映射表（英文声部名 -> 通道编号）。
  static const Map<String, int> stemChannels = <String, int>{
    'lyra_melody': 0,
    'vesper_harmony': 1,
    'chime_arpeggio': 2,
    'taiko_telegraph': 3,
    'arena_percussion': 9,
  };

  /// 支持的标准 SMF 文件格式列表（Type-0 与 Type-1）。
  static const List<int> supportedSmfFormats = <int>[0, 1];

  /// 生成引擎能力的英文摘要映射，供诊断与测试校验。
  static Map<String, Object> describe() {
    return <String, Object>{
      'engine': 'pure_dart_smf_choreography',
      'version': engineVersion,
      'supportedFormats': supportedSmfFormats,
      'stemCount': stemChannels.length,
    };
  }
}
