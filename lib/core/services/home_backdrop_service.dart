import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../data/datasources/local/hive_database.dart';
import '../di/injection.dart';
import 'pro_subscription_service.dart';

/// 首页画卷风格（湖畔轻舟与暖纸晨光免费，其余画卷为 Pro 权益）
enum HomeBackdropTheme {
  lake(id: 'lake', isPro: false, isDark: false),
  warmPaper(id: 'warm_paper', isPro: false, isDark: false),
  cherryBreeze(id: 'cherry_breeze', isPro: true, isDark: false),
  wheatField(id: 'wheat_field', isPro: true, isDark: false),
  sunsetLighthouse(id: 'sunset_lighthouse', isPro: true, isDark: false),
  mistyHills(id: 'misty_hills', isPro: true, isDark: false),
  morningMeadow(id: 'morning_meadow', isPro: true, isDark: false),
  rainyWindow(id: 'rainy_window', isPro: true, isDark: false),
  snowyCabin(id: 'snowy_cabin', isPro: true, isDark: true),
  moonlitLake(id: 'moonlit_lake', isPro: true, isDark: true);

  const HomeBackdropTheme({
    required this.id,
    required this.isPro,
    required this.isDark,
  });

  final String id;
  final bool isPro;
  final bool isDark;

  static HomeBackdropTheme fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return HomeBackdropTheme.lake;
  }

  String localizedName(String languageCode) {
    return switch ((this, languageCode)) {
      (HomeBackdropTheme.lake, 'en') => 'Still Lake',
      (HomeBackdropTheme.lake, 'ja') => '湖畔の小舟',
      (HomeBackdropTheme.lake, 'ko') => '호숫가 조각배',
      (HomeBackdropTheme.lake, _) => '湖畔轻舟',
      (HomeBackdropTheme.warmPaper, 'en') => 'Warm Paper',
      (HomeBackdropTheme.warmPaper, 'ja') => 'ぬくもりの紙',
      (HomeBackdropTheme.warmPaper, 'ko') => '따뜻한 종이빛',
      (HomeBackdropTheme.warmPaper, _) => '暖纸晨光',
      (HomeBackdropTheme.cherryBreeze, 'en') => 'Sakura Breeze',
      (HomeBackdropTheme.cherryBreeze, 'ja') => '桜風の庭',
      (HomeBackdropTheme.cherryBreeze, 'ko') => '벚꽃 바람',
      (HomeBackdropTheme.cherryBreeze, _) => '樱风庭院',
      (HomeBackdropTheme.wheatField, 'en') => 'Golden Wheat',
      (HomeBackdropTheme.wheatField, 'ja') => '黄金の麦畑',
      (HomeBackdropTheme.wheatField, 'ko') => '황금빛 밀밭',
      (HomeBackdropTheme.wheatField, _) => '秋日麦浪',
      (HomeBackdropTheme.sunsetLighthouse, 'en') => 'Dusk Beacon',
      (HomeBackdropTheme.sunsetLighthouse, 'ja') => '夕暮れの灯台',
      (HomeBackdropTheme.sunsetLighthouse, 'ko') => '노을 등대',
      (HomeBackdropTheme.sunsetLighthouse, _) => '暮色灯塔',
      (HomeBackdropTheme.mistyHills, 'en') => 'Misty Ridges',
      (HomeBackdropTheme.mistyHills, 'ja') => '山間の朝霧',
      (HomeBackdropTheme.mistyHills, 'ko') => '산안개 능선',
      (HomeBackdropTheme.mistyHills, _) => '山间听雾',
      (HomeBackdropTheme.morningMeadow, 'en') => 'Morning Meadow',
      (HomeBackdropTheme.morningMeadow, 'ja') => '朝露の野原',
      (HomeBackdropTheme.morningMeadow, 'ko') => '아침 꽃들판',
      (HomeBackdropTheme.morningMeadow, _) => '晨露花野',
      (HomeBackdropTheme.rainyWindow, 'en') => 'Cozy Rain',
      (HomeBackdropTheme.rainyWindow, 'ja') => '暖灯と雨窓',
      (HomeBackdropTheme.rainyWindow, 'ko') => '비 오는 창가',
      (HomeBackdropTheme.rainyWindow, _) => '暖灯雨窗',
      (HomeBackdropTheme.snowyCabin, 'en') => 'Snowy Cabin',
      (HomeBackdropTheme.snowyCabin, 'ja') => '雪夜の灯り',
      (HomeBackdropTheme.snowyCabin, 'ko') => '눈 내리는 오두막',
      (HomeBackdropTheme.snowyCabin, _) => '雪夜暖屋',
      (HomeBackdropTheme.moonlitLake, 'en') => 'Moonlit Bay',
      (HomeBackdropTheme.moonlitLake, 'ja') => '月夜の静湖',
      (HomeBackdropTheme.moonlitLake, 'ko') => '달빛 호수',
      (HomeBackdropTheme.moonlitLake, _) => '静夜月湖',
    };
  }

  String localizedSubtitle(String languageCode) {
    return switch ((this, languageCode)) {
      (HomeBackdropTheme.lake, 'en') => 'Sunlight ripples & a quiet sail',
      (HomeBackdropTheme.lake, 'ja') => 'ゆらめく水面と、静かな小舟',
      (HomeBackdropTheme.lake, 'ko') => '잔잔한 물결과 고요한 돛단배',
      (HomeBackdropTheme.lake, _) => '远山暖阳，轻舟随波',
      (HomeBackdropTheme.warmPaper, 'en') => 'Classic soft amber gradient',
      (HomeBackdropTheme.warmPaper, 'ja') => '文字に寄り添う、やわらかな紙色',
      (HomeBackdropTheme.warmPaper, 'ko') => '글에 집중하는 부드러운 미색',
      (HomeBackdropTheme.warmPaper, _) => '经典暖米渐变，专注书写',
      (HomeBackdropTheme.cherryBreeze, 'en') => 'Soft petals in spring sunlight',
      (HomeBackdropTheme.cherryBreeze, 'ja') => '春の陽だまり、舞う花びら',
      (HomeBackdropTheme.cherryBreeze, 'ko') => '봄햇살 아래 흩날리는 꽃잎',
      (HomeBackdropTheme.cherryBreeze, _) => '春日暖阳，落樱轻飘',
      (HomeBackdropTheme.wheatField, 'en') => 'Warm honey breeze & swaying grain',
      (HomeBackdropTheme.wheatField, 'ja') => '夕陽に揺れる、黄金の穂波',
      (HomeBackdropTheme.wheatField, 'ko') => '따스한 오후 바람에 흔들리는 밀밭',
      (HomeBackdropTheme.wheatField, _) => '蜜色暖风，穗浪轻摇',
      (HomeBackdropTheme.sunsetLighthouse, 'en') => 'Amber tide & distant warm light',
      (HomeBackdropTheme.sunsetLighthouse, 'ja') => '茜色の海と、遠くに灯る光',
      (HomeBackdropTheme.sunsetLighthouse, 'ko') => '노을빛 바다와 멀리 반짝이는 불빛',
      (HomeBackdropTheme.sunsetLighthouse, _) => '落日海湾，灯火微明',
      (HomeBackdropTheme.mistyHills, 'en') => 'Celadon peaks & drifting valley mist',
      (HomeBackdropTheme.mistyHills, 'ja') => '淡い青の山並みと、流れる朝霧',
      (HomeBackdropTheme.mistyHills, 'ko') => '담청빛 산마루와 흐르는 안개',
      (HomeBackdropTheme.mistyHills, _) => '青黛层峦，薄雾缓缓',
      (HomeBackdropTheme.morningMeadow, 'en') => 'Fresh hills & sunlit wildflowers',
      (HomeBackdropTheme.morningMeadow, 'ja') => '柔らかな丘と、陽だまりの野花',
      (HomeBackdropTheme.morningMeadow, 'ko') => '싱그러운 언덕과 햇살 속 들꽃',
      (HomeBackdropTheme.morningMeadow, _) => '清风草坡，微光花影',
      (HomeBackdropTheme.rainyWindow, 'en') => 'Warm bokeh & gentle rain streaks',
      (HomeBackdropTheme.rainyWindow, 'ja') => '柔らかな灯りと、窓辺の雨粒',
      (HomeBackdropTheme.rainyWindow, 'ko') => '따뜻한 불빛과 창가의 빗방울',
      (HomeBackdropTheme.rainyWindow, _) => '窗外细雨，室内微暖',
      (HomeBackdropTheme.snowyCabin, 'en') => 'Hearth glow in a quiet winter night',
      (HomeBackdropTheme.snowyCabin, 'ja') => '静かな雪夜、灯る小さな窓',
      (HomeBackdropTheme.snowyCabin, 'ko') => '고요한 겨울밤, 따뜻한 창문 불빛',
      (HomeBackdropTheme.snowyCabin, _) => '小雪初晴，屋窗暖灯',
      (HomeBackdropTheme.moonlitLake, 'en') => 'Indigo night, crescent & fireflies',
      (HomeBackdropTheme.moonlitLake, 'ja') => '深い藍の夜空と、水面の三日月',
      (HomeBackdropTheme.moonlitLake, 'ko') => '깊은 밤하늘과 호수 위 초승달',
      (HomeBackdropTheme.moonlitLake, _) => '夜色弯月，微光伴眠',
    };
  }
}

/// 首页画卷展示模式（固定画卷免费，每日一景与随昼夜为 Pro 权益）
enum HomeBackdropMode {
  fixed(id: 'fixed', isPro: false),
  daily(id: 'daily', isPro: true),
  timeOfDay(id: 'time_of_day', isPro: true);

  const HomeBackdropMode({
    required this.id,
    required this.isPro,
  });

  final String id;
  final bool isPro;

  static HomeBackdropMode fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return HomeBackdropMode.fixed;
  }

  String localizedLabel(String languageCode) {
    return switch ((this, languageCode)) {
      (HomeBackdropMode.fixed, 'en') => 'Pinned',
      (HomeBackdropMode.fixed, 'ja') => '固定',
      (HomeBackdropMode.fixed, 'ko') => '고정',
      (HomeBackdropMode.fixed, _) => '固定画卷',
      (HomeBackdropMode.daily, 'en') => 'Daily',
      (HomeBackdropMode.daily, 'ja') => '毎日切替',
      (HomeBackdropMode.daily, 'ko') => '매일 전환',
      (HomeBackdropMode.daily, _) => '每日一景',
      (HomeBackdropMode.timeOfDay, 'en') => 'Day & Night',
      (HomeBackdropMode.timeOfDay, 'ja') => '朝昼夜',
      (HomeBackdropMode.timeOfDay, 'ko') => '시간대별',
      (HomeBackdropMode.timeOfDay, _) => '随昼夜',
    };
  }
}

/// 管理首页画卷主题、轮换模式、实时预览与 Pro 权限联动
class HomeBackdropService extends ChangeNotifier {
  static const String _themeKey = 'home_backdrop_theme_v1';
  static const String _modeKey = 'home_backdrop_mode_v1';
  static const String _pickerSeenKey = 'home_backdrop_picker_seen_v1';

  static final HomeBackdropService _fallback = HomeBackdropService._internal();

  /// 安全获取全局实例（在未注册 DI 的测试环境中自动回退）
  static HomeBackdropService resolve() {
    if (getIt.isRegistered<HomeBackdropService>()) {
      return getIt<HomeBackdropService>();
    }
    return _fallback;
  }

  final HiveDatabase? _database;
  final ProSubscriptionService? _proService;
  StreamSubscription<bool>? _proSub;

  HomeBackdropTheme _selectedTheme = HomeBackdropTheme.lake;
  HomeBackdropMode _mode = HomeBackdropMode.fixed;
  HomeBackdropTheme? _previewTheme;
  bool _pickerSeen = false;

  HomeBackdropService._internal()
      : _database = null,
        _proService = null;

  HomeBackdropService({
    HiveDatabase? database,
    ProSubscriptionService? proService,
  })  : _database = database,
        _proService = proService {
    _load();
    _proSub = _proService?.statusStream.listen((_) {
      notifyListeners();
    });
  }

  Box<dynamic>? get _box {
    try {
      return _database?.settingsBox;
    } catch (_) {
      return null;
    }
  }

  bool get hasProAccess => _proService?.hasProFeatureAccess ?? false;

  HomeBackdropTheme get selectedTheme => _selectedTheme;
  HomeBackdropMode get mode => _mode;
  HomeBackdropTheme? get previewTheme => _previewTheme;

  /// 升级后首次进入首页展示「NEW」提示角标，点击画卷按钮后永久消失
  bool get showNewBadge => !_pickerSeen;

  bool isThemeUnlocked(HomeBackdropTheme theme) =>
      !theme.isPro || hasProAccess;

  bool isModeUnlocked(HomeBackdropMode mode) => !mode.isPro || hasProAccess;

  List<HomeBackdropTheme> get unlockedThemes =>
      HomeBackdropTheme.values.where(isThemeUnlocked).toList(growable: false);

  void _load() {
    final box = _box;
    if (box == null) return;
    _selectedTheme = HomeBackdropTheme.fromId(box.get(_themeKey) as String?);
    _mode = HomeBackdropMode.fromId(box.get(_modeKey) as String?);
    _pickerSeen = box.get(_pickerSeenKey) as bool? ?? false;
  }

  /// 标记用户已点击过首页画卷入口，隐藏首次升级提示角标
  Future<void> markPickerSeen() async {
    if (_pickerSeen) return;
    _pickerSeen = true;
    notifyListeners();
    final box = _box;
    if (box != null) {
      await box.put(_pickerSeenKey, true);
    }
  }

  /// 解析当前应显示的画卷（优先实时预览，其次按模式与权限计算）
  HomeBackdropTheme resolveTheme({DateTime? now}) {
    if (_previewTheme != null) return _previewTheme!;

    final current = now ?? DateTime.now();
    final effectiveMode =
        isModeUnlocked(_mode) ? _mode : HomeBackdropMode.fixed;

    switch (effectiveMode) {
      case HomeBackdropMode.fixed:
        return isThemeUnlocked(_selectedTheme)
            ? _selectedTheme
            : HomeBackdropTheme.lake;

      case HomeBackdropMode.daily:
        final pool = unlockedThemes;
        if (pool.isEmpty) return HomeBackdropTheme.lake;
        final dayIndex =
            current.difference(DateTime(current.year, 1, 1)).inDays;
        final seed = current.year * 366 + dayIndex;
        return pool[seed % pool.length];

      case HomeBackdropMode.timeOfDay:
        final hour = current.hour;
        final desired = switch (hour) {
          >= 5 && < 10 => HomeBackdropTheme.morningMeadow,
          >= 10 && < 15 => HomeBackdropTheme.lake,
          >= 15 && < 18 => HomeBackdropTheme.wheatField,
          >= 18 && < 20 => HomeBackdropTheme.sunsetLighthouse,
          >= 20 && < 23 => HomeBackdropTheme.snowyCabin,
          _ => HomeBackdropTheme.moonlitLake,
        };
        return isThemeUnlocked(desired) ? desired : HomeBackdropTheme.lake;
    }
  }

  /// 设置实时预览画卷（用于未解锁 Pro 皮肤时的即时体验）
  void setPreviewTheme(HomeBackdropTheme? theme) {
    if (_previewTheme == theme) return;
    _previewTheme = theme;
    notifyListeners();
  }

  /// 选中固定画卷（仅已解锁画卷可落盘）
  Future<bool> selectTheme(HomeBackdropTheme theme) async {
    if (!isThemeUnlocked(theme)) return false;
    _selectedTheme = theme;
    _mode = HomeBackdropMode.fixed;
    _previewTheme = null;
    await _persist();
    notifyListeners();
    return true;
  }

  /// 切换展示模式
  Future<bool> selectMode(HomeBackdropMode mode) async {
    if (!isModeUnlocked(mode)) return false;
    _mode = mode;
    _previewTheme = null;
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> _persist() async {
    final box = _box;
    if (box == null) return;
    await box.put(_themeKey, _selectedTheme.id);
    await box.put(_modeKey, _mode.id);
  }

  @override
  void dispose() {
    _proSub?.cancel();
    super.dispose();
  }
}
