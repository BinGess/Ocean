/// Hive 数据库配置
/// 管理本地数据存储
library;

import 'package:mindflow/core/audio/voice_wav.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../models/record_model.dart';
import '../../models/sarah_letter_model.dart';
import '../../models/weekly_insight_model.dart';

class HiveDatabase {
  // Box 名称常量
  static const String recordsBoxName = 'records';
  static const String weeklyInsightsBoxName = 'weekly_insights';
  static const String sarahLettersBoxName = 'sarah_letters';
  static const String settingsBoxName = 'settings';
  static const String insightReportsBoxName = 'insight_reports_cache';
  static const String quotesBoxName = 'quotes';

  // Box 引用
  late Box<RecordModel> recordsBox;
  late Box<WeeklyInsightModel> weeklyInsightsBox;
  late Box<SarahLetterModel> sarahLettersBox;
  late Box<dynamic> settingsBox;
  late Box<String> insightReportsBox;
  late Box<String> quotesBox; // 存储Quote为JSON字符串

  /// 初始化数据库
  Future<void> init() async {
    // 初始化 Hive
    await Hive.initFlutter();

    // 注册类型适配器
    _registerAdapters();

    // 打开 Boxes
    recordsBox = await Hive.openBox<RecordModel>(recordsBoxName);
    weeklyInsightsBox =
        await Hive.openBox<WeeklyInsightModel>(weeklyInsightsBoxName);
    sarahLettersBox = await Hive.openBox<SarahLetterModel>(sarahLettersBoxName);
    settingsBox = await Hive.openBox(settingsBoxName);
    insightReportsBox = await Hive.openBox<String>(insightReportsBoxName);
    quotesBox = await Hive.openBox<String>(quotesBoxName);
  }

  /// 注册 Hive 类型适配器
  void _registerAdapters() {
    // 注册 RecordModel 适配器
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(RecordModelAdapter());
    }

    // 注册 WeeklyInsightModel 适配器
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(WeeklyInsightModelAdapter());
    }

    if (!Hive.isAdapterRegistered(SarahLetterModel.hiveTypeId)) {
      Hive.registerAdapter(SarahLetterModelAdapter());
    }
  }

  /// 清空所有数据（用于测试）
  Future<void> clearAll() async {
    for (final record in recordsBox.values.toList()) {
      await VoiceWav.removeLocal(record.audioUrl);
    }
    await recordsBox.clear();
    await weeklyInsightsBox.clear();
    await sarahLettersBox.clear();
    await settingsBox.clear();
    await insightReportsBox.clear();
    await quotesBox.clear();
  }

  /// 关闭数据库
  Future<void> close() async {
    await recordsBox.close();
    await weeklyInsightsBox.close();
    await sarahLettersBox.close();
    await settingsBox.close();
    await insightReportsBox.close();
    await quotesBox.close();
  }

  /// 获取数据库统计信息
  Map<String, dynamic> getStats() {
    return {
      'records_count': recordsBox.length,
      'insights_count': weeklyInsightsBox.length,
      'sarah_letters_count': sarahLettersBox.length,
      'settings_count': settingsBox.length,
      'insight_reports_count': insightReportsBox.length,
      'quotes_count': quotesBox.length,
    };
  }
}
