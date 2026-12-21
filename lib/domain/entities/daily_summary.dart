/// 日总结实体
/// 由 AI 智能体分析当天记录后生成的情绪总结
library;

class DailySummary {
  /// 日期（只保留年月日）
  final DateTime date;

  /// 情绪关键词（如：如释重负、焦虑、平静）
  final String moodWord;

  /// 一句简短的概括
  final String oneSentence;

  /// 情绪分数 (0-10)
  /// 0 = 非常消极, 10 = 非常积极
  final int score;

  /// 生成时的记录数量
  /// 用于判断是否需要重新生成
  final int recordCount;

  /// 生成时间
  final DateTime generatedAt;

  /// 用户是否已手动设置心情
  /// 如果为 true，则 AI 推荐不会覆盖用户选择
  final bool userOverridden;

  const DailySummary({
    required this.date,
    required this.moodWord,
    required this.oneSentence,
    required this.score,
    required this.recordCount,
    required this.generatedAt,
    this.userOverridden = false,
  });

  /// 从 JSON 创建
  factory DailySummary.fromJson(Map<String, dynamic> json) {
    return DailySummary(
      date: DateTime.parse(json['date'] as String),
      moodWord: json['mood_word'] as String,
      oneSentence: json['one_sentence'] as String,
      score: (json['score'] as num).round().clamp(0, 10),
      recordCount: (json['record_count'] as num).toInt(),
      generatedAt: DateTime.parse(json['generated_at'] as String),
      userOverridden: json['user_overridden'] as bool? ?? false,
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'date': _formatDateKey(date),
      'mood_word': moodWord,
      'one_sentence': oneSentence,
      'score': score,
      'record_count': recordCount,
      'generated_at': generatedAt.toIso8601String(),
      'user_overridden': userOverridden,
    };
  }

  /// 复制并修改
  DailySummary copyWith({
    DateTime? date,
    String? moodWord,
    String? oneSentence,
    int? score,
    int? recordCount,
    DateTime? generatedAt,
    bool? userOverridden,
  }) {
    return DailySummary(
      date: date ?? this.date,
      moodWord: moodWord ?? this.moodWord,
      oneSentence: oneSentence ?? this.oneSentence,
      score: score ?? this.score,
      recordCount: recordCount ?? this.recordCount,
      generatedAt: generatedAt ?? this.generatedAt,
      userOverridden: userOverridden ?? this.userOverridden,
    );
  }

  /// 根据情绪关键词与分数获取推荐的心情图片路径
  ///
  /// 1. 优先按 AI 总结的 [moodWord] 语义精准匹配 8 种心情图标，
  ///    避免出现「疲惫 · 焦虑」「低落 · 烦躁」等图标与状态打架的情况；
  /// 2. 未命中关键词时，按 0-10 分数梯度合理兜底：
  ///    0-2: sad.png (低落)
  ///    3-4: tired.png (疲惫)
  ///    5-6: calm.png (平静)
  ///    7-8: happy.png (开心)
  ///    9-10: loved.png (幸福)
  String get recommendedMoodImagePath {
    final semanticMatch = _matchMoodPathByWord(moodWord);
    if (semanticMatch != null) {
      return semanticMatch;
    }

    if (score <= 2) {
      return 'assets/images/moods/sad.png';
    } else if (score <= 4) {
      return 'assets/images/moods/tired.png';
    } else if (score <= 6) {
      return 'assets/images/moods/calm.png';
    } else if (score <= 8) {
      return 'assets/images/moods/happy.png';
    } else {
      return 'assets/images/moods/loved.png';
    }
  }

  static String? _matchMoodPathByWord(String rawWord) {
    final word = rawWord.trim().toLowerCase();
    if (word.isEmpty) return null;

    bool matchesAny(List<String> keywords) =>
        keywords.any((k) => word.contains(k));

    if (matchesAny(const [
      '焦虑',
      '紧张',
      '担忧',
      '担心',
      '不安',
      '慌张',
      '惶恐',
      '焦躁',
      '压力',
      '紧绷',
      '害怕',
      '恐惧',
      '忐忑',
      '心慌',
      'anxious',
      'nervous',
      'worried',
      'stressed',
      'tense',
      'uneasy',
    ])) {
      return 'assets/images/moods/anxious.png';
    }

    if (matchesAny(const [
      '烦躁',
      '生气',
      '愤怒',
      '恼火',
      '郁闷',
      '憋屈',
      '不耐烦',
      '火大',
      '厌烦',
      '烦闷',
      '暴躁',
      '懊恼',
      '不满',
      '委屈',
      'annoyed',
      'angry',
      'frustrated',
      'irritated',
      'upset',
    ])) {
      return 'assets/images/moods/annoyed.png';
    }

    if (matchesAny(const [
      '困惑',
      '迷茫',
      '纠结',
      '犹豫',
      '茫然',
      '不知所措',
      '矛盾',
      '疑惑',
      '徘徊',
      '挣扎',
      'confused',
      'uncertain',
      'lost',
      'torn',
      'puzzled',
    ])) {
      return 'assets/images/moods/confused.png';
    }

    if (matchesAny(const [
      '疲惫',
      '倦怠',
      '困倦',
      '乏力',
      '耗竭',
      '透支',
      '无力',
      '精疲力竭',
      '心力交瘁',
      '好累',
      '很累',
      '累',
      'tired',
      'exhausted',
      'drained',
      'weary',
      'sleepy',
    ])) {
      return 'assets/images/moods/tired.png';
    }

    if (matchesAny(const [
      '低落',
      '难过',
      '伤心',
      '沮丧',
      '失落',
      '悲伤',
      '孤单',
      '孤独',
      '绝望',
      '痛苦',
      '心酸',
      '崩溃',
      '压抑',
      '沉重',
      '无助',
      'sad',
      'down',
      'depressed',
      'lonely',
      'heartbroken',
      'gloomy',
    ])) {
      return 'assets/images/moods/sad.png';
    }

    if (matchesAny(const [
      '幸福',
      '甜蜜',
      '被爱',
      '温暖',
      '感恩',
      '满足',
      '充实',
      '感动',
      '欣慰',
      '温馨',
      '庆幸',
      '安心',
      'loved',
      'grateful',
      'blessed',
      'warm',
      'fulfilled',
    ])) {
      return 'assets/images/moods/loved.png';
    }

    if (matchesAny(const [
      '开心',
      '愉快',
      '喜悦',
      '高兴',
      '快乐',
      '兴奋',
      '雀跃',
      '舒畅',
      '畅快',
      '惊喜',
      '轻松',
      '如释重负',
      '明朗',
      '乐观',
      'happy',
      'joy',
      'excited',
      'cheerful',
      'delighted',
      'relieved',
    ])) {
      return 'assets/images/moods/happy.png';
    }

    if (matchesAny(const [
      '平静',
      '平和',
      '淡定',
      '安宁',
      '宁静',
      '沉静',
      '放松',
      '从容',
      '坦然',
      '踏实',
      '专注',
      '释怀',
      '释然',
      'calm',
      'peaceful',
      'serene',
      'relaxed',
      'steady',
    ])) {
      return 'assets/images/moods/calm.png';
    }

    return null;
  }

  @override
  String toString() {
    return 'DailySummary(date: $date, moodWord: $moodWord, score: $score)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DailySummary &&
        other.date == date &&
        other.moodWord == moodWord &&
        other.oneSentence == oneSentence &&
        other.score == score;
  }

  @override
  int get hashCode {
    return date.hashCode ^
        moodWord.hashCode ^
        oneSentence.hashCode ^
        score.hashCode;
  }
}

/// 格式化日期为存储 key
String _formatDateKey(DateTime date) {
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

/// 获取日总结的存储 key
String getDailySummaryKey(DateTime date) {
  return 'daily_summary_${_formatDateKey(date)}';
}
