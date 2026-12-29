/// 海报数据模型
library;

import '../../../domain/entities/nvc_analysis.dart';
import '../../../domain/entities/record.dart';

/// 海报风格枚举
enum PosterStyle {
  /// Sarah 安抚便签 - 手写信纸与陪伴签语风格
  sarahNote,

  /// 心灵票据 - 复古小票风格
  soulReceipt,

  /// 情绪光晕 - 弥散渐变风格
  auraGradient,

  /// 杂志封面 - 极简排版风格
  editorial,

  /// 瑞士极简 - 严格网格
  swissMinimal,

  /// 玻璃拟态 - 轻透卡片
  glass,
}

/// 海报数据
class PosterData {
  /// 记录ID
  final String recordId;

  /// 日期时间
  final DateTime dateTime;

  /// 主要情绪词（Top 1）
  final String? primaryEmotion;

  /// 所有情绪词
  final List<String> emotions;

  /// 需要列表
  final List<String> needs;

  /// NVC观察
  final String? observation;

  /// NVC感受（带强度）
  final List<Feeling>? feelings;

  /// NVC需要（带原因）
  final List<Need>? nvcNeeds;

  /// AI洞察/建议
  final String? insight;

  /// Sarah 的第一句安抚
  final String? sarahComfort;

  /// Sarah 的口语梳理
  final String? sarahNarrative;

  /// 隐私开关：是否在分享海报上隐藏用户原始心事文字
  final bool hideOriginalText;

  /// 原始转写文本
  final String transcription;

  const PosterData({
    required this.recordId,
    required this.dateTime,
    this.primaryEmotion,
    required this.emotions,
    required this.needs,
    this.observation,
    this.feelings,
    this.nvcNeeds,
    this.insight,
    this.sarahComfort,
    this.sarahNarrative,
    this.hideOriginalText = false,
    required this.transcription,
  });

  /// 从Record创建PosterData
  factory PosterData.fromRecord(Record record, {bool hideOriginalText = false}) {
    final moods = (record.moods != null && record.moods!.isNotEmpty)
        ? record.moods!
        : (record.nvc?.feelings.map((f) => f.feeling).toList() ?? const []);
    final needs = (record.needs != null && record.needs!.isNotEmpty)
        ? record.needs!
        : (record.nvc?.needs.map((n) => n.need).toList() ?? const []);

    return PosterData(
      recordId: record.id,
      dateTime: record.createdAt,
      primaryEmotion: moods.isNotEmpty ? moods.first : null,
      emotions: moods,
      needs: needs,
      observation: record.nvc?.observation,
      feelings: record.nvc?.feelings,
      nvcNeeds: record.nvc?.needs,
      insight: record.nvc?.insight,
      sarahComfort: record.nvc?.comfort,
      sarahNarrative: record.nvc?.narrative,
      hideOriginalText: hideOriginalText,
      transcription: record.transcription,
    );
  }

  PosterData copyWith({
    bool? hideOriginalText,
  }) {
    return PosterData(
      recordId: recordId,
      dateTime: dateTime,
      primaryEmotion: primaryEmotion,
      emotions: emotions,
      needs: needs,
      observation: observation,
      feelings: feelings,
      nvcNeeds: nvcNeeds,
      insight: insight,
      sarahComfort: sarahComfort,
      sarahNarrative: sarahNarrative,
      hideOriginalText: hideOriginalText ?? this.hideOriginalText,
      transcription: transcription,
    );
  }

  /// 获取主要感受词（优先使用NVC feelings）
  String? get mainFeeling {
    if (feelings != null && feelings!.isNotEmpty) {
      final sorted = [...feelings!]
        ..sort((a, b) => b.intensity.index.compareTo(a.intensity.index));
      return sorted.first.feeling;
    }
    return primaryEmotion;
  }

  /// 获取主要需要词
  String? get mainNeed {
    if (nvcNeeds != null && nvcNeeds!.isNotEmpty) {
      return nvcNeeds!.first.need;
    }
    if (needs.isNotEmpty) {
      return needs.first;
    }
    return null;
  }

  /// 检查是否有足够数据生成海报
  bool get hasEnoughData {
    return emotions.isNotEmpty ||
        (feelings != null && feelings!.isNotEmpty) ||
        observation != null ||
        (sarahComfort?.trim().isNotEmpty ?? false);
  }
}
