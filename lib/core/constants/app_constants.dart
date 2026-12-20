/// 应用核心常量配置
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  // 应用信息
  static const String appName = '瞬记';
  static const String appVersion = '1.5';

  // 豆包语音识别 API 配置
  // 官方文档: https://www.volcengine.com/docs/6561/1354869
  // 双向流式优化版（推荐）- 性能更优，只在结果变化时返回数据包
  static const String doubaoAsrEndpoint =
      'wss://openspeech.bytedance.com/api/v3/sauc/bigmodel_async';

  // 豆包大模型 API 配置
  static const String doubaoLlmEndpoint =
      'https://ark.cn-beijing.volces.com/api/v3';

  // 本地存储配置
  static const String recordsBoxName = 'records';
  static const String weeklyInsightsBoxName = 'weekly_insights';
  static const String settingsBoxName = 'settings';

  // 音频配置
  static const int audioSampleRate = 16000;
  static const int audioBitRate = 16;
  static const int audioChannels = 1;
  static const int audioChunkDurationMs = 200; // 每包 200ms

  // API 超时配置
  static const Duration apiTimeout = Duration(seconds: 30);
  static const Duration transcriptionTimeout = Duration(seconds: 60);
  static const Duration cozeApiTimeout = Duration(seconds: 30);
  static const Duration cozeReceiveTimeout = Duration(seconds: 60);

  // Coze AI 配置
  static const int cozeMaxRetries = 3;
  static const int cozeRetryDelaySeconds = 2;

  // Ocean backend
  static const String defaultOceanApiBaseUrl =
      'https://uunvcbiuhbet.sealoshzh.site';

  // UI 配置
  static const int maxRecentDays = 30; // 最近 N 天
  static const int weeklyInsightDays = 7; // 周洞察天数
}

/// 构建配置（仅允许指定的 dart-define）
class EnvConfig {
  // Debug opt-in only. Release always uses Ocean and never falls back to client Coze.
  static const useClientCoze =
      kDebugMode && bool.fromEnvironment('USE_CLIENT_COZE');

  /// Read only explicitly allowed --dart-define keys. Never package .env as an asset.
  static void initialize() {
    const values = {
      if (kDebugMode) 'MOCK_API': String.fromEnvironment('MOCK_API'),
      if (kDebugMode) 'MOCK_PRO': String.fromEnvironment('MOCK_PRO'),
      'DOUBAO_ASR_APP_KEY': String.fromEnvironment('DOUBAO_ASR_APP_KEY'),
      'DOUBAO_ASR_ACCESS_KEY': String.fromEnvironment('DOUBAO_ASR_ACCESS_KEY'),
      'DOUBAO_ASR_RESOURCE_ID':
          String.fromEnvironment('DOUBAO_ASR_RESOURCE_ID'),
      'OCEAN_API_BASE_URL': String.fromEnvironment('OCEAN_API_BASE_URL'),
      if (kDebugMode)
        'DOUBAO_LLM_API_KEY': String.fromEnvironment('DOUBAO_LLM_API_KEY'),
      'DOUBAO_MODEL_ID': String.fromEnvironment('DOUBAO_MODEL_ID'),
      if (useClientCoze)
        'COZE_API_TOKEN': String.fromEnvironment('COZE_API_TOKEN'),
      if (useClientCoze)
        'COZE_BASE_URL': String.fromEnvironment('COZE_BASE_URL'),
      if (useClientCoze)
        'COZE_PROJECT_ID': String.fromEnvironment('COZE_PROJECT_ID'),
      if (useClientCoze) 'COZE_BOT_ID': String.fromEnvironment('COZE_BOT_ID'),
      if (useClientCoze)
        'COZE_INSIGHT_API_TOKEN':
            String.fromEnvironment('COZE_INSIGHT_API_TOKEN'),
      if (useClientCoze)
        'COZE_INSIGHT_BASE_URL':
            String.fromEnvironment('COZE_INSIGHT_BASE_URL'),
      if (useClientCoze)
        'COZE_INSIGHT_PROJECT_ID':
            String.fromEnvironment('COZE_INSIGHT_PROJECT_ID'),
      if (useClientCoze)
        'COZE_DAILY_SUMMARY_API_TOKEN':
            String.fromEnvironment('COZE_DAILY_SUMMARY_API_TOKEN'),
      if (useClientCoze)
        'COZE_DAILY_SUMMARY_BASE_URL':
            String.fromEnvironment('COZE_DAILY_SUMMARY_BASE_URL'),
      if (useClientCoze)
        'COZE_DAILY_SUMMARY_PROJECT_ID':
            String.fromEnvironment('COZE_DAILY_SUMMARY_PROJECT_ID'),
      if (useClientCoze)
        'COZE_DEEP_ANALYSIS_API_TOKEN':
            String.fromEnvironment('COZE_DEEP_ANALYSIS_API_TOKEN'),
      if (useClientCoze)
        'COZE_DEEP_ANALYSIS_BASE_URL':
            String.fromEnvironment('COZE_DEEP_ANALYSIS_BASE_URL'),
      if (useClientCoze)
        'COZE_DEEP_ANALYSIS_PROJECT_ID':
            String.fromEnvironment('COZE_DEEP_ANALYSIS_PROJECT_ID'),
      if (useClientCoze)
        'COZE_DEEP_CBT_API_TOKEN':
            String.fromEnvironment('COZE_DEEP_CBT_API_TOKEN'),
      if (useClientCoze)
        'COZE_DEEP_CBT_BASE_URL':
            String.fromEnvironment('COZE_DEEP_CBT_BASE_URL'),
      if (useClientCoze)
        'COZE_DEEP_CBT_PROJECT_ID':
            String.fromEnvironment('COZE_DEEP_CBT_PROJECT_ID'),
      if (useClientCoze)
        'COZE_DEEP_ACT_API_TOKEN':
            String.fromEnvironment('COZE_DEEP_ACT_API_TOKEN'),
      if (useClientCoze)
        'COZE_DEEP_ACT_BASE_URL':
            String.fromEnvironment('COZE_DEEP_ACT_BASE_URL'),
      if (useClientCoze)
        'COZE_DEEP_ACT_PROJECT_ID':
            String.fromEnvironment('COZE_DEEP_ACT_PROJECT_ID'),
      if (useClientCoze)
        'COZE_DEEP_DBT_API_TOKEN':
            String.fromEnvironment('COZE_DEEP_DBT_API_TOKEN'),
      if (useClientCoze)
        'COZE_DEEP_DBT_BASE_URL':
            String.fromEnvironment('COZE_DEEP_DBT_BASE_URL'),
      if (useClientCoze)
        'COZE_DEEP_DBT_PROJECT_ID':
            String.fromEnvironment('COZE_DEEP_DBT_PROJECT_ID'),
      if (useClientCoze)
        'COZE_DEEP_BA_API_TOKEN':
            String.fromEnvironment('COZE_DEEP_BA_API_TOKEN'),
      if (useClientCoze)
        'COZE_DEEP_BA_BASE_URL':
            String.fromEnvironment('COZE_DEEP_BA_BASE_URL'),
      if (useClientCoze)
        'COZE_DEEP_BA_PROJECT_ID':
            String.fromEnvironment('COZE_DEEP_BA_PROJECT_ID'),
    };
    dotenv.testLoad(
        mergeWith: Map.of(values)..removeWhere((_, value) => value.isEmpty));
  }

  static bool get isMockApiEnabled =>
      dotenv.get('MOCK_API', fallback: 'false').trim().toLowerCase() == 'true';

  static bool get isMockProEnabled =>
      dotenv.get('MOCK_PRO', fallback: 'false').trim().toLowerCase() == 'true';

  // 豆包 ASR API
  static String get doubaoAsrAppKey =>
      dotenv.get('DOUBAO_ASR_APP_KEY', fallback: '').trim();

  static String get doubaoAsrAccessKey =>
      dotenv.get('DOUBAO_ASR_ACCESS_KEY', fallback: '').trim();

  static String get doubaoAsrResourceId => dotenv
      .get('DOUBAO_ASR_RESOURCE_ID', fallback: 'volc.seedasr.sauc.duration')
      .trim(); // 豆包2.0小时版

  static String get oceanApiBaseUrl => dotenv
      .get('OCEAN_API_BASE_URL', fallback: AppConstants.defaultOceanApiBaseUrl)
      .trim();

  // 豆包 LLM API
  static String get doubaoLlmApiKey =>
      dotenv.get('DOUBAO_LLM_API_KEY', fallback: '');

  static String get doubaoModelId =>
      dotenv.get('DOUBAO_MODEL_ID', fallback: 'doubao-pro-32k');

  // Coze AI (智能体) API
  static String get cozeApiToken =>
      dotenv.get('COZE_API_TOKEN', fallback: '').trim();

  static String get cozeBaseUrl =>
      dotenv.get('COZE_BASE_URL', fallback: '').trim();

  static String get cozeProjectId =>
      dotenv.get('COZE_PROJECT_ID', fallback: '').trim();

  static String get cozeBotId => dotenv.get('COZE_BOT_ID', fallback: '').trim();

  // Coze 洞察智能体配置（独立的 Token 和 URL）
  static String get cozeInsightApiToken =>
      dotenv.get('COZE_INSIGHT_API_TOKEN', fallback: '').trim();

  static String get cozeInsightBaseUrl =>
      dotenv.get('COZE_INSIGHT_BASE_URL', fallback: '').trim();

  static String get cozeInsightProjectId =>
      dotenv.get('COZE_INSIGHT_PROJECT_ID', fallback: '').trim();

  // Coze 日总结智能体配置
  static String get cozeDailySummaryApiToken =>
      dotenv.get('COZE_DAILY_SUMMARY_API_TOKEN', fallback: '').trim();

  static String get cozeDailySummaryBaseUrl =>
      dotenv.get('COZE_DAILY_SUMMARY_BASE_URL', fallback: '').trim();

  static String get cozeDailySummaryProjectId =>
      dotenv.get('COZE_DAILY_SUMMARY_PROJECT_ID', fallback: '').trim();

  // Coze 深入分析智能体配置（自我关怀与滋养，仅限显式开启的调试构建）
  static String get cozeDeepAnalysisApiToken =>
      dotenv.get('COZE_DEEP_ANALYSIS_API_TOKEN', fallback: '').trim();

  static String get cozeDeepAnalysisBaseUrl =>
      dotenv.get('COZE_DEEP_ANALYSIS_BASE_URL', fallback: '').trim();

  static String get cozeDeepAnalysisProjectId =>
      dotenv.get('COZE_DEEP_ANALYSIS_PROJECT_ID', fallback: '').trim();

  /// 验证配置是否完整
  static bool get isConfigured {
    return doubaoAsrAppKey.isNotEmpty &&
        doubaoAsrAccessKey.isNotEmpty &&
        (useClientCoze ? isCozeConfigured : oceanApiBaseUrl.isNotEmpty);
  }

  /// 验证调试用 Coze AI 配置是否完整
  static bool get isCozeConfigured {
    return useClientCoze &&
        cozeBaseUrl.isNotEmpty &&
        cozeApiToken.isNotEmpty &&
        cozeProjectId.isNotEmpty;
  }

  /// 验证洞察智能体配置是否完整
  static bool get isInsightConfigured {
    return useClientCoze &&
        cozeInsightBaseUrl.isNotEmpty &&
        cozeInsightApiToken.isNotEmpty &&
        cozeInsightProjectId.isNotEmpty;
  }

  /// 验证日总结智能体配置是否完整
  static bool get isDailySummaryConfigured {
    return useClientCoze &&
        cozeDailySummaryBaseUrl.isNotEmpty &&
        cozeDailySummaryApiToken.isNotEmpty &&
        cozeDailySummaryProjectId.isNotEmpty;
  }

  /// 验证深入分析智能体（自我关怀与滋养）配置是否完整
  static bool get isDeepAnalysisConfigured {
    return useClientCoze &&
        cozeDeepAnalysisBaseUrl.isNotEmpty &&
        cozeDeepAnalysisApiToken.isNotEmpty &&
        cozeDeepAnalysisProjectId.isNotEmpty;
  }

  /// 按深入分析方法查询智能体配置（一方法一智能体）
  ///
  /// [methodType] 为 DeeperSupportType 的 name。
  /// 自我关怀与滋养沿用 COZE_DEEP_ANALYSIS_* 组；其余方法用 COZE_DEEP_{CBT|ACT|DBT|BA}_* 组。
  /// 未知方法返回 null。
  static ({String token, String baseUrl, String projectId})?
      deepAnalysisConfigFor(String methodType) {
    String env(String key) => dotenv.get(key, fallback: '').trim();

    switch (methodType) {
      case 'selfCompassion':
        return (
          token: cozeDeepAnalysisApiToken,
          baseUrl: cozeDeepAnalysisBaseUrl,
          projectId: cozeDeepAnalysisProjectId,
        );
      case 'cognitiveReframe':
        return (
          token: env('COZE_DEEP_CBT_API_TOKEN'),
          baseUrl: env('COZE_DEEP_CBT_BASE_URL'),
          projectId: env('COZE_DEEP_CBT_PROJECT_ID'),
        );
      case 'releaseControl':
        return (
          token: env('COZE_DEEP_ACT_API_TOKEN'),
          baseUrl: env('COZE_DEEP_ACT_BASE_URL'),
          projectId: env('COZE_DEEP_ACT_PROJECT_ID'),
        );
      case 'boundarySupport':
        return (
          token: env('COZE_DEEP_DBT_API_TOKEN'),
          baseUrl: env('COZE_DEEP_DBT_BASE_URL'),
          projectId: env('COZE_DEEP_DBT_PROJECT_ID'),
        );
      case 'gentleRecovery':
        return (
          token: env('COZE_DEEP_BA_API_TOKEN'),
          baseUrl: env('COZE_DEEP_BA_BASE_URL'),
          projectId: env('COZE_DEEP_BA_PROJECT_ID'),
        );
    }
    return null;
  }

  /// 指定方法的深入分析智能体是否已配置
  static bool isDeepAnalysisConfiguredFor(String methodType) {
    final config = deepAnalysisConfigFor(methodType);
    if (config == null) return false;
    return config.token.isNotEmpty &&
        config.baseUrl.isNotEmpty &&
        config.projectId.isNotEmpty;
  }

  /// 获取配置状态信息（用于调试）
  static Map<String, dynamic> getConfigStatus() {
    return {
      'doubaoAsrAppKey': doubaoAsrAppKey.isEmpty ? '未配置' : '已配置',
      'doubaoAsrAccessKey': doubaoAsrAccessKey.isEmpty ? '未配置' : '已配置',
      'doubaoAsrResourceId': doubaoAsrResourceId,
      'doubaoLlmApiKey': doubaoLlmApiKey.isEmpty ? '未配置' : '已配置',
      'doubaoModelId': doubaoModelId,
      'isConfigured': isConfigured,
    };
  }
}
