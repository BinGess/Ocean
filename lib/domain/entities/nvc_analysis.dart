/// NVC 分析结果实体（非暴力沟通 + Sarah 拟人化回应扩展）
/// 对应 TypeScript / Ocean Server 的 NVCAnalysis 模型
library;

import 'package:freezed_annotation/freezed_annotation.dart';

part 'nvc_analysis.freezed.dart';
part 'nvc_analysis.g.dart';

/// 感受强度等级
enum IntensityLevel {
  @JsonValue(1)
  veryLow,
  @JsonValue(2)
  low,
  @JsonValue(3)
  medium,
  @JsonValue(4)
  high,
  @JsonValue(5)
  veryHigh,
}

/// 感受项
@freezed
class Feeling with _$Feeling {
  const factory Feeling({
    required String feeling,
    required IntensityLevel intensity,
  }) = _Feeling;

  factory Feeling.fromJson(Map<String, dynamic> json) =>
      _$FeelingFromJson(json);
}

/// 需要项
@freezed
class Need with _$Need {
  const factory Need({
    required String need,
    required String reason,
  }) = _Need;

  factory Need.fromJson(Map<String, dynamic> json) => _$NeedFromJson(json);
}

/// NVC 分析结果
@freezed
class NVCAnalysis with _$NVCAnalysis {
  const factory NVCAnalysis({
    /// 观察（客观事实描述）
    required String observation,

    /// 感受列表
    required List<Feeling> feelings,

    /// 需要列表
    required List<Need> needs,

    /// 请求（可选）
    String? request,

    /// AI 洞察（可选）
    String? insight,

    /// 智能体推荐的深入分析方法（可选，向后兼容）
    /// 取值为 DeeperSupportType 的 name：
    /// cognitiveReframe / releaseControl / selfCompassion /
    /// boundarySupport / gentleRecovery
    String? recommendedMethod,

    /// Sarah 的第一句安抚（2–3 句拟人化共情接住，旧版历史记录为 null）
    String? comfort,

    /// Sarah 帮你理一理（第一人称口语化梳理段落，旧版历史记录为 null）
    String? narrative,

    /// 高危情绪危机保护标记（触发时进入危机守门员卡片）
    @Default(false) bool isCrisis,

    /// 分析时间戳
    required DateTime analyzedAt,
  }) = _NVCAnalysis;

  factory NVCAnalysis.fromJson(Map<String, dynamic> json) =>
      _$NVCAnalysisFromJson(json);
}

extension NVCAnalysisSarahX on NVCAnalysis {
  /// 是否包含 Sarah 2.0 拟人化回应字段（用于区分新版回应与旧版纯结构化历史记录）
  bool get hasSarahCompanionCopy =>
      (comfort?.trim().isNotEmpty ?? false) ||
      (narrative?.trim().isNotEmpty ?? false);
}
