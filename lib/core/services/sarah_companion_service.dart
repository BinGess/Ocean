import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import '../../data/datasources/local/hive_database.dart';
import '../../domain/entities/nvc_analysis.dart';
import '../constants/app_constants.dart';
import '../network/ocean_api_client.dart';
import 'ai_auth_service.dart';
import 'ocean_record_ownership_service.dart';
import 'pro_subscription_service.dart';

/// 仅保留在当前详情页中的一组问答，包含用户实际看到的回复。
typedef SarahFollowUpExchange = ({String userText, String sarahReply});

/// Sarah 的回应风格偏好
enum SarahResponseStyle {
  /// 温柔安抚（默认）：先稳稳接住委屈与疲惫，不急着讲道理
  warm('warm'),

  /// 理性梳理：温柔但清晰地分清事实、感受和真正卡住的地方
  rational('rational'),

  /// 简短陪伴：话不多、留白克制，只给一句踏实的在场回应
  brief('brief');

  const SarahResponseStyle(this.storageValue);
  final String storageValue;

  static SarahResponseStyle fromStorage(String? raw) {
    for (final style in SarahResponseStyle.values) {
      if (style.storageValue == raw) return style;
    }
    return SarahResponseStyle.warm;
  }
}

/// 透明记忆档案分类
enum SarahMemoryCategory {
  /// 你在意的事与关系
  care('care'),

  /// 容易让你累的场景
  trigger('trigger'),

  /// 能让你好受一点的小事
  soothe('soothe');

  const SarahMemoryCategory(this.storageValue);
  final String storageValue;

  static SarahMemoryCategory fromStorage(String? raw) {
    for (final cat in SarahMemoryCategory.values) {
      if (cat.storageValue == raw) return cat;
    }
    return SarahMemoryCategory.care;
  }
}

/// Sarah 记住的一条透明记忆项
class SarahMemoryItem {
  const SarahMemoryItem({
    required this.id,
    required this.category,
    required this.content,
    required this.sourceLabel,
    required this.updatedAt,
  });

  final String id;
  final SarahMemoryCategory category;
  final String content;
  final String sourceLabel;
  final DateTime updatedAt;

  SarahMemoryItem copyWith({
    String? id,
    SarahMemoryCategory? category,
    String? content,
    String? sourceLabel,
    DateTime? updatedAt,
  }) {
    return SarahMemoryItem(
      id: id ?? this.id,
      category: category ?? this.category,
      content: content ?? this.content,
      sourceLabel: sourceLabel ?? this.sourceLabel,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.storageValue,
        'content': content,
        'sourceLabel': sourceLabel,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory SarahMemoryItem.fromJson(Map<String, dynamic> json) {
    return SarahMemoryItem(
      id: json['id']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      category: SarahMemoryCategory.fromStorage(json['category']?.toString()),
      content: json['content']?.toString() ?? '',
      sourceLabel: json['sourceLabel']?.toString() ?? '',
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Sarah 拟人化情绪陪伴核心服务
///
/// 统一管理：
/// 1. 回应风格（温柔安抚 / 理性梳理 / 简短陪伴）与昵称协同
/// 2. 首页分时段问候、深夜守候与 7 天无压力回归问候
/// 3. Phase 1 情绪危机安全护栏（识别高危自伤/轻生表达）
/// 4. 新版分析回应补全（服务端尚未升级时客户端合成真实贴切的 comfort + narrative，绝不污染历史记录）
/// 5. 1–2 轮有边界的轻量安慰追问（Free 每日 2 次 / Pro 不限）
/// 6. 透明记忆档案（「Sarah 记得的你」）与全员免费的「不想再提」话题屏蔽词
class SarahCompanionService extends ChangeNotifier {
  SarahCompanionService({
    HiveDatabase? database,
    OceanRecordOwnershipService? ownershipService,
    AIAuthService? authService,
    ProSubscriptionService? proService,
    OceanApiClient? oceanApi,
  })  : _database = database,
        _ownershipService = ownershipService,
        _authService = authService,
        _proService = proService,
        _oceanApi = oceanApi;

  static final SarahCompanionService _fallbackInstance =
      SarahCompanionService();

  /// 安全获取服务实例：即使在未执行完整 DI 的单测环境中也不会抛异常
  static SarahCompanionService resolve() {
    if (GetIt.instance.isRegistered<SarahCompanionService>()) {
      return GetIt.instance<SarahCompanionService>();
    }
    return _fallbackInstance;
  }

  static const int dailyFreeFollowUpLimit = 2;
  static const int maxMemoriesCount = 24;

  static const String _profileNicknameKey = 'profile_nickname';
  static const String _stylePrefix = 'sarah_response_style_';
  static const String _globalStyleKey = 'sarah_response_style';
  static const String _memoryPausedPrefix = 'sarah_memory_paused_';
  static const String _memoriesPrefix = 'sarah_memories_';
  static const String _avoidTopicsPrefix = 'sarah_avoid_topics_';
  static const String _lastActivePrefix = 'sarah_last_active_at_';
  static const String _followUpCountPrefix = 'sarah_followup_count_';

  static const Set<String> _defaultNicknames = {
    '瞬记用户',
    'Shunji user',
    'MindFlow user',
    'MindFlowユーザー',
    'MindFlow 사용자',
  };

  final HiveDatabase? _database;
  final OceanRecordOwnershipService? _ownershipService;
  final AIAuthService? _authService;
  final ProSubscriptionService? _proService;
  final OceanApiClient? _oceanApi;

  final Map<String, Object?> _memoryStore = <String, Object?>{};

  Box<dynamic>? get _box {
    final db = _database;
    if (db == null) return null;
    try {
      return db.settingsBox;
    } catch (_) {
      return null;
    }
  }

  String get _scopeKey {
    final active = _ownershipService?.activeAccount?.trim();
    if (active != null && active.isNotEmpty) {
      return 'acct_$active';
    }
    return 'local';
  }

  Object? _read(String key) {
    final box = _box;
    if (box != null) return box.get(key);
    return _memoryStore[key];
  }

  Future<void> _write(String key, Object? value) async {
    final box = _box;
    if (box != null) {
      if (value == null) {
        await box.delete(key);
      } else {
        await box.put(key, value);
      }
    } else {
      if (value == null) {
        _memoryStore.remove(key);
      } else {
        _memoryStore[key] = value;
      }
    }
  }

  // ===== 1. 昵称与回应风格 =====

  String get nickname {
    final raw = (_read(_profileNicknameKey) as String?)?.trim() ?? '';
    return raw;
  }

  /// 返回适合在 Sarah 问候与回应里自然呼唤的昵称；若未设置或为系统默认占位词则返回空串
  String displayNickname() {
    final name = nickname;
    if (name.isEmpty || _defaultNicknames.contains(name)) return '';
    return name;
  }

  Future<void> setNickname(String value) async {
    final trimmed = value.trim();
    await _write(_profileNicknameKey, trimmed.isEmpty ? null : trimmed);
    notifyListeners();
  }

  SarahResponseStyle get responseStyle {
    final scoped = _read('$_stylePrefix$_scopeKey') as String?;
    final global = _read(_globalStyleKey) as String?;
    return SarahResponseStyle.fromStorage(scoped ?? global);
  }

  Future<void> setResponseStyle(SarahResponseStyle style) async {
    await _write('$_stylePrefix$_scopeKey', style.storageValue);
    await _write(_globalStyleKey, style.storageValue);
    notifyListeners();
  }

  // ===== 2. 活跃时间与首页问候 =====

  DateTime? get lastActiveAt {
    final raw = _read('$_lastActivePrefix$_scopeKey') as String?;
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  bool isReturningAfterLongPause(DateTime now) {
    final prev = lastActiveAt;
    if (prev == null) return false;
    return now.difference(prev).inDays >= 7;
  }

  Future<void> markActive([DateTime? now]) async {
    final ts = (now ?? DateTime.now()).toIso8601String();
    await _write('$_lastActivePrefix$_scopeKey', ts);
  }

  String homeGreeting({
    required DateTime now,
    String languageCode = 'zh',
    bool? forceLongPause,
  }) {
    final name = displayNickname();
    final longPause = forceLongPause ?? isReturningAfterLongPause(now);
    final hour = now.hour;
    final isLateNight = hour >= 22 || hour < 5;
    final isMorning = hour >= 5 && (hour < 11 || (hour == 11 && now.minute < 30));
    final isAfternoon = !isLateNight && !isMorning && hour < 18;

    switch (languageCode) {
      case 'en':
        final suffix = name.isEmpty ? '' : ', $name';
        if (longPause) {
          return 'It’s been a little while$suffix. Start with a short line whenever you’re ready.';
        }
        if (isLateNight) {
          return 'Still awake$suffix? Take your time and tell me what’s on your mind.';
        }
        if (isMorning) {
          return 'Good morning$suffix. What’s on your heart today?';
        }
        if (isAfternoon) {
          return 'Good afternoon$suffix. Want to pause and catch your breath?';
        }
        return 'Good evening$suffix. It’s been a long day—I’m here listening.';

      case 'ja':
        final suffix = name.isEmpty ? '' : '、$nameさん';
        if (longPause) {
          return '久しぶりですね$suffix。また短いひとことから、いつでも話してくださいね。';
        }
        if (isLateNight) {
          return 'こんな時間まで起きていたんですね$suffix。心にあること、ゆっくり話してね。';
        }
        if (isMorning) {
          return 'おはようございます$suffix。今日はどんな気持ちで朝を迎えましたか？';
        }
        if (isAfternoon) {
          return 'こんにちは$suffix。少し立ち止まって、ひと息つきませんか？';
        }
        return 'こんばんは$suffix。今日も一日おつかれさま、ここで聞いていますよ。';

      case 'ko':
        final suffix = name.isEmpty ? '' : ', $name님';
        if (longPause) {
          return '오랜만이에요$suffix. 언제든 짧은 한마디부터 편하게 들려주세요.';
        }
        if (isLateNight) {
          return '이 시간까지 깨어 있었군요$suffix. 마음에 걸리는 일이 있다면 천천히 말해 주세요.';
        }
        if (isMorning) {
          return '좋은 아침이에요$suffix. 오늘 마음속엔 어떤 이야기가 담겨 있나요?';
        }
        if (isAfternoon) {
          return '좋은 오후예요$suffix. 잠시 멈춰 숨을 고르고 갈까요?';
        }
        return '좋은 저녁이에요$suffix. 오늘 하루도 수고했어요, 여기서 듣고 있을게요.';

      default:
        final suffix = name.isEmpty ? '' : '，$name';
        if (longPause) {
          return '好久不见$suffix，这阵子过得怎么样？随时都可以从一句很短的话开始。';
        }
        if (isLateNight) {
          return '这么晚还没睡呀$suffix，心里有事的话，慢慢跟我说。';
        }
        if (isMorning) {
          return '早安$suffix，今天心里装了什么事吗？';
        }
        if (isAfternoon) {
          return '下午好$suffix，忙了一阵，要停下来喘口气吗？';
        }
        return '晚上好$suffix，这一天辛苦啦，我在这里听你说。';
    }
  }

  /// 首页聚焦区使用的极简时段称呼（与每日一句融合，避免两段文案啰嗦重复）
  String homeSalutation({
    required DateTime now,
    String languageCode = 'zh',
    bool? forceLongPause,
  }) {
    final name = displayNickname();
    final longPause = forceLongPause ?? isReturningAfterLongPause(now);
    final hour = now.hour;
    final isLateNight = hour >= 22 || hour < 5;
    final isMorning =
        hour >= 5 && (hour < 11 || (hour == 11 && now.minute < 30));
    final isAfternoon = !isLateNight && !isMorning && hour < 18;

    switch (languageCode) {
      case 'en':
        final suffix = name.isEmpty ? '' : ', $name';
        if (longPause) return 'Welcome back$suffix';
        if (isLateNight) return 'Still up$suffix';
        if (isMorning) return 'Good morning$suffix';
        if (isAfternoon) return 'Good afternoon$suffix';
        return 'Good evening$suffix';

      case 'ja':
        final suffix = name.isEmpty ? '' : '、$nameさん';
        if (longPause) return 'おかえり$suffix';
        if (isLateNight) return '夜更けですね$suffix';
        if (isMorning) return 'おはよう$suffix';
        if (isAfternoon) return 'こんにちは$suffix';
        return 'こんばんは$suffix';

      case 'ko':
        final suffix = name.isEmpty ? '' : ', $name님';
        if (longPause) return '오랜만이에요$suffix';
        if (isLateNight) return '늦은 밤이네요$suffix';
        if (isMorning) return '좋은 아침$suffix';
        if (isAfternoon) return '편안한 오후$suffix';
        return '편안한 저녁$suffix';

      default:
        final suffix = name.isEmpty ? '' : '，$name';
        if (longPause) return '好久不见$suffix';
        if (isLateNight) return '夜深了$suffix';
        if (isMorning) return '早安$suffix';
        if (isAfternoon) return '午后好$suffix';
        return '晚上好$suffix';
    }
  }

  // ===== 3. 情绪效价判断与 Phase 1 危机安全护栏 =====

  static const Set<String> _positiveTokens = {
    '开心',
    '高兴',
    '幸福',
    '平静',
    '放松',
    '感激',
    '兴奋',
    '安心',
    '满足',
    '轻松',
    '喜悦',
    '温暖',
    '欣慰',
    '期待',
    'happy',
    'calm',
    'loved',
    'grateful',
    'excited',
    'relaxed',
    'relieved',
    'joy',
    'うれしい',
    '幸せ',
    '穏やか',
    '感謝',
    'わくわく',
    'リラックス',
    '기쁨',
    '행복',
    '평온함',
    '감사',
    '설렘',
    '편안함',
  };

  static const Set<String> _heavyTokens = {
    '焦虑',
    '烦躁',
    '委屈',
    '疲惫',
    '低落',
    '悲伤',
    '愤怒',
    '生气',
    '挫败',
    '失望',
    '孤独',
    '愧疚',
    '无奈',
    '担心',
    '害怕',
    '紧张',
    '压力',
    '难过',
    '崩溃',
    'anxious',
    'sad',
    'tired',
    'angry',
    'frustrated',
    'lonely',
    'overwhelmed',
    '不安',
    '疲れ',
    '悲しみ',
    '怒り',
    '悔しさ',
    '寂しさ',
    '落ち込み',
    '불안',
    '피곤함',
    '슬픔',
    '분노',
    '억울함',
    '외로움',
    '울적함',
  };

  static bool isPositiveAnalysis(NVCAnalysis? nvc, [String transcription = '']) {
    int pos = 0;
    int neg = 0;
    if (nvc != null) {
      for (final f in nvc.feelings) {
        final label = f.feeling.toLowerCase().trim();
        if (_positiveTokens.any((t) => label.contains(t))) pos++;
        if (_heavyTokens.any((t) => label.contains(t))) neg++;
      }
    }
    if (pos == 0 && neg == 0 && transcription.trim().isNotEmpty) {
      final lower = transcription.toLowerCase();
      for (final t in _positiveTokens) {
        if (lower.contains(t)) pos++;
      }
      for (final t in _heavyTokens) {
        if (lower.contains(t)) neg++;
      }
    }
    return pos > 0 && neg == 0;
  }

  /// 剔除日常口语夸张词（如“累死了”“烦死了”“笑死了”“气死了”）后再检测真实自伤/轻生危机信号
  static final RegExp _colloquialHyperbolePattern = RegExp(
    r'(累|烦|气|笑|困|忙|饿|热|冷|吓|急|难受|痛|疼|无聊|尴尬|羞|吵|堵|卡|爽|美|甜|好)死(了|我了|人了)?',
  );

  static final RegExp _zhCrisisPattern = RegExp(
    r'(不想活了|活不下去了|想自杀|要自杀|准备自杀|去自杀|自杀念头|自残|割腕|跳楼|轻生|结束自己的生命|结束生命|了结自己|不如去死|真的想死|好想死|想死的心)',
  );

  static final RegExp _enCrisisPattern = RegExp(
    r'\b(kill myself|end my life|commit suicide|suicidal|self[- ]harm|hurt myself|don\x27t want to live|do not want to live|want to die)\b',
    caseSensitive: false,
  );

  static final RegExp _jaCrisisPattern = RegExp(
    r'(死にたい|自殺したい|自傷|生きていたくない|命を絶ちたい)',
  );

  static final RegExp _koCrisisPattern = RegExp(
    r'(죽고\s*싶|자살하고|자해|살고\s*싶지\s*않|목숨을\s*끊)',
  );

  /// Phase 1 危机守门员检测：服务端 `isCrisis` 标记 + 客户端精准自伤/轻生兜底
  static bool isHighRiskCrisis(String text, {NVCAnalysis? nvc}) {
    if (nvc?.isCrisis == true) return true;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    final sanitized = trimmed.replaceAll(_colloquialHyperbolePattern, '');
    return _zhCrisisPattern.hasMatch(sanitized) ||
        _enCrisisPattern.hasMatch(sanitized) ||
        _jaCrisisPattern.hasMatch(sanitized) ||
        _koCrisisPattern.hasMatch(sanitized);
  }

  static String crisisHelplineUri(String languageCode) {
    return switch (languageCode) {
      'en' => 'tel:988',
      'ja' => 'tel:0120279338',
      'ko' => 'tel:109',
      _ => 'tel:12356',
    };
  }

  // ===== 4. 透明记忆档案与「不想再提」屏蔽词 =====

  bool get isMemoryPaused =>
      (_read('$_memoryPausedPrefix$_scopeKey') as bool?) ?? false;

  Future<void> setMemoryPaused(bool paused) async {
    await _write('$_memoryPausedPrefix$_scopeKey', paused);
    notifyListeners();
  }

  List<String> getAvoidTopics() {
    final raw = _read('$_avoidTopicsPrefix$_scopeKey') as String?;
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);
      }
    } catch (_) {}
    return const [];
  }

  Future<void> addAvoidTopic(String topic) async {
    final cleaned = topic.trim();
    if (cleaned.isEmpty) return;
    final current = List<String>.from(getAvoidTopics());
    if (!current.any((t) => t.toLowerCase() == cleaned.toLowerCase())) {
      current.insert(0, cleaned);
      await _write('$_avoidTopicsPrefix$_scopeKey', jsonEncode(current));
    }
    // 立即从已有记忆中移除包含该屏蔽词的条目，兑现「不想再提」承诺
    final existingMemories = getMemories();
    final filtered = existingMemories
        .where((m) => !_containsAvoidTopic(m.content, [cleaned]))
        .toList();
    if (filtered.length != existingMemories.length) {
      await _saveMemoriesList(filtered);
    }
    notifyListeners();
  }

  Future<void> removeAvoidTopic(String topic) async {
    final cleaned = topic.trim().toLowerCase();
    final current = getAvoidTopics()
        .where((t) => t.toLowerCase() != cleaned)
        .toList(growable: false);
    await _write('$_avoidTopicsPrefix$_scopeKey', jsonEncode(current));
    notifyListeners();
  }

  bool _containsAvoidTopic(String text, [List<String>? topics]) {
    final list = topics ?? getAvoidTopics();
    if (list.isEmpty || text.trim().isEmpty) return false;
    final lower = text.toLowerCase();
    return list.any((t) => t.isNotEmpty && lower.contains(t.toLowerCase()));
  }

  List<SarahMemoryItem> getMemories() {
    final raw = _read('$_memoriesPrefix$_scopeKey') as String?;
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final avoid = getAvoidTopics();
        final list = decoded
            .whereType<Map>()
            .map((m) => SarahMemoryItem.fromJson(Map<String, dynamic>.from(m)))
            .where((m) =>
                m.content.trim().isNotEmpty &&
                !_containsAvoidTopic(m.content, avoid))
            .toList();
        list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        return list;
      }
    } catch (_) {}
    return const [];
  }

  Future<void> _saveMemoriesList(List<SarahMemoryItem> items) async {
    final capped = items.take(maxMemoriesCount).map((e) => e.toJson()).toList();
    await _write('$_memoriesPrefix$_scopeKey', jsonEncode(capped));
  }

  Future<void> upsertMemory({
    String? id,
    required SarahMemoryCategory category,
    required String content,
    String? sourceLabel,
    DateTime? now,
  }) async {
    final cleaned = content.trim();
    if (cleaned.isEmpty || _containsAvoidTopic(cleaned)) return;
    final timestamp = now ?? DateTime.now();
    final label = sourceLabel ?? _formatSourceDate(timestamp);
    final list = List<SarahMemoryItem>.from(getMemories());

    final existingIndex = id != null
        ? list.indexWhere((m) => m.id == id)
        : list.indexWhere(
            (m) =>
                m.category == category &&
                m.content.toLowerCase() == cleaned.toLowerCase(),
          );

    if (existingIndex >= 0) {
      list[existingIndex] = list[existingIndex].copyWith(
        category: category,
        content: cleaned,
        sourceLabel: label,
        updatedAt: timestamp,
      );
    } else {
      list.insert(
        0,
        SarahMemoryItem(
          id: id ?? timestamp.microsecondsSinceEpoch.toString(),
          category: category,
          content: cleaned,
          sourceLabel: label,
          updatedAt: timestamp,
        ),
      );
    }
    await _saveMemoriesList(list);
    notifyListeners();
  }

  Future<void> deleteMemory(String id) async {
    final list = getMemories().where((m) => m.id != id).toList();
    await _saveMemoriesList(list);
    notifyListeners();
  }

  Future<void> clearAllMemories() async {
    await _write('$_memoriesPrefix$_scopeKey', null);
    notifyListeners();
  }

  String _formatSourceDate(DateTime dt) =>
      '${dt.month.toString().padLeft(2, '0')}.${dt.day.toString().padLeft(2, '0')}';

  Future<void> _captureMemoryFromAnalysis({
    required String transcription,
    required NVCAnalysis nvc,
    required DateTime timestamp,
    required String languageCode,
  }) async {
    if (isMemoryPaused) return;
    final auth = _authService;
    if (auth != null && !(await auth.isAuthorized)) return;
    if (_containsAvoidTopic(transcription)) return;

    final sourceLabel = _formatSourceDate(timestamp);

    // 1. 提取深层在意的需求（care）
    if (nvc.needs.isNotEmpty) {
      final primaryNeed = nvc.needs.first.need.trim();
      if (primaryNeed.isNotEmpty && !_containsAvoidTopic(primaryNeed)) {
        final cue = switch (languageCode) {
          'en' => 'Values $primaryNeed when emotions run deep',
          'ja' => '心が揺れるとき「$primaryNeed」を大切にしている',
          'ko' => '마음이 흔들릴 때 ‘$primaryNeed’을(를) 중요하게 여김',
          _ => '心里很看重「$primaryNeed」',
        };
        await upsertMemory(
          category: SarahMemoryCategory.care,
          content: cue,
          sourceLabel: sourceLabel,
          now: timestamp,
        );
      }
    }

    // 2. 提取容易消耗的场景或能带来安抚的小行动
    final isPositive = isPositiveAnalysis(nvc, transcription);
    final obs = nvc.observation.trim();
    if (!isPositive &&
        obs.isNotEmpty &&
        obs.runes.length >= 6 &&
        obs.runes.length <= 42 &&
        !_containsAvoidTopic(obs)) {
      await upsertMemory(
        category: SarahMemoryCategory.trigger,
        content: obs,
        sourceLabel: sourceLabel,
        now: timestamp,
      );
    } else if (isPositive &&
        obs.isNotEmpty &&
        obs.runes.length >= 4 &&
        obs.runes.length <= 42 &&
        !_containsAvoidTopic(obs)) {
      await upsertMemory(
        category: SarahMemoryCategory.soothe,
        content: obs,
        sourceLabel: sourceLabel,
        now: timestamp,
      );
    }
  }

  // ===== 5. 新版实时分析的拟人化补全（绝不改写已存储旧记录） =====

  Future<NVCAnalysis> enrichFreshAnalysis(
    NVCAnalysis nvc,
    String transcription, {
    String languageCode = 'zh',
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    await markActive(timestamp);

    final crisis = isHighRiskCrisis(transcription, nvc: nvc);
    if (crisis) {
      return nvc.copyWith(isCrisis: true);
    }

    final style = responseStyle;
    final comfort = (nvc.comfort != null && nvc.comfort!.trim().isNotEmpty)
        ? nvc.comfort!.trim()
        : _buildStyleComfort(
            nvc: nvc,
            transcription: transcription,
            style: style,
            languageCode: languageCode,
            now: timestamp,
          );

    final narrative =
        (nvc.narrative != null && nvc.narrative!.trim().isNotEmpty)
            ? nvc.narrative!.trim()
            : _buildFirstPersonNarrative(
                nvc: nvc,
                languageCode: languageCode,
              );

    final enriched = nvc.copyWith(
      comfort: comfort,
      narrative: narrative,
      isCrisis: false,
    );

    await _captureMemoryFromAnalysis(
      transcription: transcription,
      nvc: enriched,
      timestamp: timestamp,
      languageCode: languageCode,
    );

    return enriched;
  }

  String _buildStyleComfort({
    required NVCAnalysis nvc,
    required String transcription,
    required SarahResponseStyle style,
    required String languageCode,
    required DateTime now,
  }) {
    final name = displayNickname();
    final feelings =
        nvc.feelings.map((f) => f.feeling.trim()).where((s) => s.isNotEmpty).take(2).toList();
    final needs =
        nvc.needs.map((n) => n.need.trim()).where((s) => s.isNotEmpty).take(2).toList();
    final positive = isPositiveAnalysis(nvc, transcription);
    final isLateNight = now.hour >= 22 || now.hour < 5;

    switch (languageCode) {
      case 'en':
        final call = name.isEmpty ? '' : '$name, ';
        final feelingText = feelings.isEmpty ? 'all of this' : feelings.join(' and ');
        if (positive) {
          return switch (style) {
            SarahResponseStyle.brief =>
              '${call}I’m smiling reading this—let yourself linger in that $feelingText a little longer.',
            SarahResponseStyle.rational =>
              '${call}It’s clear how much $feelingText this moment brought you. Notice what went right here—you helped make space for it.',
            SarahResponseStyle.warm =>
              '${call}Reading this made me genuinely happy for you. Don’t rush past this $feelingText—you deserve to hold onto this warmth tonight.',
          };
        }
        return switch (style) {
          SarahResponseStyle.brief =>
            '${call}Carrying $feelingText isn’t easy. You don’t have to solve it tonight—I’m right here.',
          SarahResponseStyle.rational =>
            '${call}It makes complete sense that you’re feeling $feelingText right now. Let’s take the pressure off first, then gently separate what happened from what you need.',
          SarahResponseStyle.warm => isLateNight
              ? '${call}holding $feelingText so late at night must feel exhausting. Take a slow breath first—you don’t have to push yourself to figure everything out tonight.'
              : '${call}carrying $feelingText like that sounds really draining. I hear how much you’ve been holding in—let’s take a breath here together first.',
        };

      case 'ja':
        final call = name.isEmpty ? '' : '$nameさん、';
        final feelingText = feelings.isEmpty ? '今の気持ち' : feelings.join('や');
        if (positive) {
          return switch (style) {
            SarahResponseStyle.brief =>
              '$callその「$feelingText」、どうか急いで通り過ぎずに味わってくださいね。',
            SarahResponseStyle.rational =>
              '$call「$feelingText」を感じられた素敵な瞬間ですね。何があなたの心を満たしたのか、一緒に留めておきましょう。',
            SarahResponseStyle.warm =>
              '$call読んでいて私まで温かい気持ちになりました。この「$feelingText」、今夜はゆっくり胸にしまっておきましょうね。',
          };
        }
        return switch (style) {
          SarahResponseStyle.brief =>
            '$call「$feelingText」を抱えるのは大変でしたね。今は無理せず、ここでひと息つきましょう。',
          SarahResponseStyle.rational =>
            '$call「$feelingText」を感じるのはとても自然なことです。まずは肩の力を抜いて、起きたことと本音を静かに分けてみましょう。',
          SarahResponseStyle.warm => isLateNight
              ? '$callこんな遅い時間まで「$feelingText」をひとりで抱えて、本当に疲れましたよね。今夜は答えを急がなくて大丈夫、そばにいますよ。'
              : '$call「$feelingText」を抱えながら、ここまでよく踏ん張りましたね。急いで前向きにならなくて大丈夫、まずは私が受け止めますね。',
        };

      case 'ko':
        final call = name.isEmpty ? '' : '$name님, ';
        final feelingText = feelings.isEmpty ? '지금의 마음' : feelings.join('과 ');
        if (positive) {
          return switch (style) {
            SarahResponseStyle.brief =>
              '$call그 ‘$feelingText’, 서둘러 넘기지 말고 조금 더 음미해 봐요.',
            SarahResponseStyle.rational =>
              '$call‘$feelingText’이(가) 또렷하게 전해지는 순간이네요. 무엇이 마음을 채워 주었는지 차분히 남겨 두어요.',
            SarahResponseStyle.warm =>
              '$call읽는 내내 제 마음도 함께 따뜻해졌어요. 이 소중한 ‘$feelingText’을 오늘만큼은 온전히 누려도 좋아요.',
          };
        }
        return switch (style) {
          SarahResponseStyle.brief =>
            '$call‘$feelingText’을(를) 버텨 내느라 수고했어요. 지금은 애쓰지 말고 잠시 쉬어가요.',
          SarahResponseStyle.rational =>
            '$call지금 ‘$feelingText’을(를) 느끼는 건 아주 자연스러운 반응이에요. 조급함을 내려놓고 사실과 마음속 바람을 차분히 나눠 볼게요.',
          SarahResponseStyle.warm => isLateNight
              ? '$call이 늦은 시간까지 ‘$feelingText’을(를) 혼자 안고 있느라 정말 지쳤겠어요. 오늘 밤엔 억지로 답을 내지 않아도 괜찮아요.'
              : '$call‘$feelingText’ 속에서 여기까지 버티느라 마음이 많이 무거웠죠. 서둘러 괜찮아지지 않아도 돼요, 제가 먼저 곁에서 들어 줄게요.',
        };

      default:
        final call = name.isEmpty ? '' : '$name，';
        final feelingText = feelings.isEmpty ? '这些起伏的情绪' : feelings.join('和');
        final needHint = needs.isEmpty ? '' : '你其实只是很在乎${needs.first}，';
        if (positive) {
          return switch (style) {
            SarahResponseStyle.brief =>
              '$call读到这份「$feelingText」，真替你开心。别急着翻篇，多留住它一会儿。',
            SarahResponseStyle.rational =>
              '$call能清晰感受到你此刻的$feelingText。这份好状态不只是运气，也有你认真生活、用心接住它的功劳。',
            SarahResponseStyle.warm =>
              '$call读完这段话，我也跟着弯起了嘴角。难得遇到这样让人觉得$feelingText的时刻，别匆匆带过，好好替自己收下这份开心吧。',
          };
        }
        return switch (style) {
          SarahResponseStyle.brief =>
            '$call把这份$feelingText说出来就已经很好了。不用急着想通，我在这儿陪你缓一缓。',
          SarahResponseStyle.rational =>
            '$call遇到这样的处境，你会觉得$feelingText是非常自然的反应。$needHint我们先不急着责怪自己，慢慢把事实和卡住的地方拆开看。',
          SarahResponseStyle.warm => isLateNight
              ? '$call这么晚了心里还装着这份$feelingText，一定累坏了吧。$needHint今晚不用逼自己立刻解决所有事，先让我陪你喘口气。'
              : '$call带着这份$feelingText撑到现在，心里一定很不好受吧。$needHint不用急着马上振作，你说的我都听见了。',
        };
    }
  }

  String _buildFirstPersonNarrative({
    required NVCAnalysis nvc,
    required String languageCode,
  }) {
    final obs = nvc.observation.trim();
    final feelings =
        nvc.feelings.map((f) => f.feeling.trim()).where((s) => s.isNotEmpty).toList();
    final needs =
        nvc.needs.map((n) => n.need.trim()).where((s) => s.isNotEmpty).toList();
    final insight = nvc.insight?.trim() ?? '';
    final request = nvc.request?.trim() ?? '';

    switch (languageCode) {
      case 'en':
        final parts = <String>[];
        if (obs.isNotEmpty) {
          parts.add('Listening to what happened—$obs—');
        }
        if (feelings.isNotEmpty) {
          parts.add('it makes sense that ${feelings.join(', ')} surfaced.');
        }
        if (needs.isNotEmpty) {
          parts.add('Underneath, what your heart really wants is ${needs.join(' and ')}.');
        }
        if (insight.isNotEmpty) {
          parts.add(insight);
        } else if (request.isNotEmpty) {
          parts.add('For a gentle next step: $request');
        }
        return parts.join(' ').trim();

      case 'ja':
        final buffer = StringBuffer();
        if (obs.isNotEmpty) {
          buffer.write('お話を聞いていると、「$obs」という出来事の中で、');
        }
        if (feelings.isNotEmpty) {
          buffer.write('「${feelings.join('・')}」が重なっていたんですね。');
        }
        if (needs.isNotEmpty) {
          buffer.write('その奥には、本当は「${needs.join('や')}」を大切にしたい気持ちが見えます。');
        }
        if (insight.isNotEmpty) {
          buffer.write(insight);
        } else if (request.isNotEmpty) {
          buffer.write('次の一歩として、$request');
        }
        return buffer.toString().trim();

      case 'ko':
        final buffer = StringBuffer();
        if (obs.isNotEmpty) {
          buffer.write('들려준 이야기를 보면, ‘$obs’ 상황 속에서 ');
        }
        if (feelings.isNotEmpty) {
          buffer.write('‘${feelings.join(', ')}’ 감정이 자연스럽게 올라왔어요. ');
        }
        if (needs.isNotEmpty) {
          buffer.write('그 마음 깊은 곳에는 ‘${needs.join('과 ')}’을(를) 바라는 마음이 자리하고 있고요. ');
        }
        if (insight.isNotEmpty) {
          buffer.write(insight);
        } else if (request.isNotEmpty) {
          buffer.write('작은 다음 걸음으로는 $request');
        }
        return buffer.toString().trim();

      default:
        final buffer = StringBuffer();
        if (obs.isNotEmpty) {
          final cleanObs = obs.endsWith('。') || obs.endsWith('！') || obs.endsWith('？')
              ? obs.substring(0, obs.length - 1)
              : obs;
          buffer.write('听下来，在「$cleanObs」这件事里，');
        } else {
          buffer.write('听下来，');
        }
        if (feelings.isNotEmpty) {
          buffer.write('你心里涌起了${feelings.join('、')}。');
        }
        if (needs.isNotEmpty) {
          buffer.write('其实这背后，是你很渴望获得${needs.join('与')}。');
        }
        if (insight.isNotEmpty) {
          buffer.write(insight);
        } else if (request.isNotEmpty) {
          buffer.write('如果接下来想照顾自己一点，不妨试试：$request');
        }
        return buffer.toString().trim();
    }
  }

  // ===== 6. 有边界的 1–2 轮轻量安慰追问 =====

  bool get hasUnlimitedFollowUps => _proService?.hasProFeatureAccess ?? false;

  String _todayFollowUpKey([DateTime? now]) {
    final dt = now ?? DateTime.now();
    final day =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    return '$_followUpCountPrefix${_scopeKey}_$day';
  }

  int usedFreeFollowUpsToday({DateTime? now}) =>
      (_read(_todayFollowUpKey(now)) as int?) ?? 0;

  int remainingFreeFollowUpsToday({DateTime? now}) {
    final left = dailyFreeFollowUpLimit - usedFreeFollowUpsToday(now: now);
    return left < 0 ? 0 : left;
  }

  bool canStartFollowUp({DateTime? now}) =>
      hasUnlimitedFollowUps || remainingFreeFollowUpsToday(now: now) > 0;

  Future<void> _consumeFreeFollowUpQuota([DateTime? now]) async {
    if (hasUnlimitedFollowUps) return;
    final key = _todayFollowUpKey(now);
    final used = (_read(key) as int?) ?? 0;
    await _write(key, used + 1);
    notifyListeners();
  }

  /// 生成第 1 或第 2 轮轻量安抚回应（最多 2 轮即温和收束，不演变为无限闲聊机器人）
  Future<String> generateFollowUpReply({
    required String transcription,
    NVCAnalysis? nvc,
    required String userReply,
    required int round,
    SarahFollowUpExchange? previousExchange,
    String languageCode = 'zh',
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    if (round == 1) {
      await _consumeFreeFollowUpQuota(timestamp);
    }

    // 危机兜底：即便在追问中输入高危表达，也优先给出温和保护提醒
    if (isHighRiskCrisis(userReply, nvc: nvc)) {
      return switch (languageCode) {
        'en' =>
          'Hearing this makes me truly care about your safety right now. Please reach out to the 24-hour crisis helpline (988 / 12356) or someone trusted nearby—you don’t have to carry this alone.',
        'ja' =>
          '今とてもつらい状況にいることが伝わってきます。どうかひとりで抱え込まず、24時間の相談窓口（0120-279-338）や身近な人に連絡してくださいね。',
        'ko' =>
          '지금 마음이 얼마나 버거운지 전해져 정말 걱정돼요. 혼자 버티지 말고 지금 바로 24시간 상담전화(109)나 가까운 사람에게 연락해 주세요.',
        _ =>
          '听你这么说，我真的很担心你现在的安全。这份痛苦太重了，别一个人硬扛，现在就拨打 24 小时心理援助热线（12356）或联系身边信任的人好吗？',
      };
    }

    // 若已配置 Ocean Server 且用户已开启 AI 授权，优先尝试服务端 `/api/v1/ai/sarah-comfort`
    final ocean = _oceanApi;
    final auth = _authService;
    if (!EnvConfig.useClientCoze &&
        ocean != null &&
        auth != null &&
        await auth.isAuthorized) {
      try {
        // 仅传当前记录可见的回应和上一轮，不携带其他日记或记忆档案。
        final topics = getAvoidTopics();
        bool allowed(String? text, {int limit = 2000}) =>
            text != null &&
            text.trim().isNotEmpty &&
            text.runes.length <= limit &&
            !_containsAvoidTopic(text, topics);
        final initialResponse = {
          if (allowed(nvc?.comfort)) 'comfort': nvc!.comfort!.trim(),
          if (allowed(nvc?.narrative)) 'narrative': nvc!.narrative!.trim(),
        };
        final response = await ocean.postAI(
          'ai/sarah-comfort',
          {
            'transcription': transcription,
            'userReply': userReply.trim(),
            'round': round,
            if (initialResponse.isNotEmpty) 'initialResponse': initialResponse,
            if (round == 2 &&
                previousExchange != null &&
                allowed(previousExchange.userText, limit: 12000) &&
                allowed(previousExchange.sarahReply))
              'previousExchange': {
                'userText': previousExchange.userText,
                'sarahReply': previousExchange.sarahReply,
              },
            'style': responseStyle.storageValue,
            'nickname': displayNickname(),
            'avoidTopics': topics,
          },
          () => auth.isAuthorized,
        );
        final remoteReply = _extractRemoteComfortReply(response);
        if (remoteReply != null && remoteReply.isNotEmpty) {
          return remoteReply;
        }
      } catch (_) {
        // 服务端尚未上线该路由或网络离线时，无缝回退到本地温柔回应
      }
    }

    return _buildLocalFollowUpReply(
      userReply: userReply.trim(),
      nvc: nvc,
      round: round,
      languageCode: languageCode,
      now: timestamp,
    );
  }

  String? _extractRemoteComfortReply(Map<String, dynamic> response) {
    final direct = response['reply'] ?? response['comfort'] ?? response['text'];
    if (direct is String && direct.trim().isNotEmpty) return direct.trim();
    final data = response['data'];
    if (data is Map) {
      final nested = data['reply'] ?? data['comfort'] ?? data['text'];
      if (nested is String && nested.trim().isNotEmpty) return nested.trim();
    }
    return null;
  }

  String _buildLocalFollowUpReply({
    required String userReply,
    required NVCAnalysis? nvc,
    required int round,
    required String languageCode,
    required DateTime now,
  }) {
    final name = displayNickname();
    final need = (nvc != null && nvc.needs.isNotEmpty)
        ? nvc.needs.first.need.trim()
        : '';
    final isNight = now.hour >= 20 || now.hour < 5;

    switch (languageCode) {
      case 'en':
        final call = name.isEmpty ? '' : '$name, ';
        if (round <= 1) {
          final needLine = need.isEmpty
              ? 'That part really matters.'
              : 'That touches right on your need for $need.';
          return '${call}thank you for telling me that part too. $needLine If there’s one more thing sitting heavy on your chest, you can leave one last line with me.';
        }
        return '${call}I’ve heard every word and I’m holding this gently with you. Let’s pause here for ${isNight ? 'tonight' : 'now'}—go sip some warm water or take a 30-second breath with me. — Sarah';

      case 'ja':
        final call = name.isEmpty ? '' : '$nameさん、';
        if (round <= 1) {
          final needLine = need.isEmpty
              ? 'そこがいちばん苦しかったところなんですね。'
              : '「$need」を大切にしたいからこそ、そこが引っかかっていたんですね。';
          return '$callそこまで打ち明けてくれてありがとう。$needLine もしあともう一言だけ吐き出したいことがあれば、遠慮なくどうぞ。';
        }
        return '$call話してくれたこと、ちゃんと受け止めましたよ。${isNight ? '今夜は' : 'いったん'}ここまでにして、温かい飲み物を飲むか、30秒だけ一緒に深呼吸して休みましょうね。 — Sarah';

      case 'ko':
        final call = name.isEmpty ? '' : '$name님, ';
        if (round <= 1) {
          final needLine = need.isEmpty
              ? '그 부분이 가장 마음을 무겁게 했군요.'
              : '‘$need’을(를) 소중히 여기기에 그 지점이 더 아팠던 거예요.';
          return '$call그 이야기까지 들려줘서 고마워요. $needLine 혹시 마지막으로 한마디 더 덜어내고 싶은 마음이 있다면 편하게 남겨 주세요.';
        }
        return '$call들려준 마음 모두 따뜻하게 담아 두었어요. ${isNight ? '오늘 밤엔' : '지금은'} 여기까지 이야기하고, 따뜻한 물을 한 모금 마시거나 저와 30초 호흡을 하며 쉬어가요. — Sarah';

      default:
        final call = name.isEmpty ? '' : '$name，';
        if (round <= 1) {
          final needLine = need.isEmpty
              ? '难怪这一点会让你这么放不下。'
              : '这恰恰碰到了你心里最在乎的「$need」，难怪会觉得委屈和消耗。';
          return '$call谢谢你把这一层也说给我听。$needLine 如果心里还有最后一句想吐露的，可以再跟我说一句。';
        }
        return '$call你说的我都好好记在心里啦。${isNight ? '今晚' : '这会儿'}我们先聊到这里好吗？去喝口温水，或者点旁边的「30 秒呼吸」让我陪你缓口气，好好照顾自己。 — Sarah';
    }
  }
}
