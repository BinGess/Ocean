import 'dart:ui';
import '../../l10n/supported_languages.dart';
import 'package:injectable/injectable.dart';
import '../../data/datasources/local/hive_database.dart';

/// 语言设置服务
/// 管理应用的语言偏好设置
@lazySingleton
class LocaleService {
  final HiveDatabase _database;

  static const String _localeKey = 'app_locale';

  // 支持的语言列表
  static const supportedLocales = appLocales;

  LocaleService(this._database);

  /// 获取当前保存的语言设置
  /// 返回 null 表示跟随系统
  Locale? getSavedLocale() {
    final localeCode = _database.settingsBox.get(_localeKey) as String?;
    if (localeCode == null || localeCode.isEmpty) {
      return null; // 跟随系统
    }
    return appLanguageNames.containsKey(localeCode) ? Locale(localeCode) : null;
  }

  /// 保存语言设置
  /// 传入 null 表示跟随系统
  Future<void> setLocale(Locale? locale) async {
    if (locale == null) {
      await _database.settingsBox.delete(_localeKey);
    } else {
      await _database.settingsBox.put(_localeKey, locale.languageCode);
    }
  }

  /// 获取实际使用的语言
  /// 如果没有设置，则返回系统语言（如果支持），否则返回中文
  Locale getEffectiveLocale() {
    final savedLocale = getSavedLocale();
    if (savedLocale != null) {
      return savedLocale;
    }

    return resolveAppLocale(PlatformDispatcher.instance.locales);
  }

  /// 检查是否为跟随系统设置
  bool isFollowingSystem() {
    return getSavedLocale() == null;
  }
}
