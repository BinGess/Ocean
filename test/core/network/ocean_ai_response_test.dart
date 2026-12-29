import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/network/coze_ai_service.dart';
import 'package:mindflow/core/network/ocean_api_client.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:mindflow/core/services/sarah_companion_service.dart';
import 'package:mindflow/domain/entities/nvc_analysis.dart';

class _Consent extends Fake implements AIAuthService {
  @override
  Future<bool> get isAuthorized async => true;
}

class _Ocean extends Fake implements OceanApiClient {
  _Ocean(this.path, this.payload);
  final String path;
  final Map<String, dynamic> payload;

  @override
  Future<Map<String, dynamic>> postAI(String endpoint,
      Map<String, dynamic> body, Future<bool> Function() authorized) async {
    expect(endpoint, path);
    expect(await authorized(), isTrue);
    return payload;
  }
}

/// 记录实际发出的请求体，用于核对 NVC 请求是否携带个性化设置
class _CapturingOcean extends Fake implements OceanApiClient {
  String? endpoint;
  Map<String, dynamic>? body;

  @override
  Future<Map<String, dynamic>> postAI(String endpoint,
      Map<String, dynamic> body, Future<bool> Function() authorized) async {
    this.endpoint = endpoint;
    this.body = body;
    expect(await authorized(), isTrue);
    return {
      'observation': '记录下来了',
      'feelings': <dynamic>[],
      'needs': <dynamic>[],
    };
  }
}

CozeAIService _service(String path, Map<String, dynamic> data) =>
    CozeAIService(ocean: _Ocean(path, data), auth: _Consent());

void main() {
  test(
      'Ocean NVC accepts aliases, split tags and recommended_method without analyzedAt',
      () async {
    final start = DateTime.now();
    final result = await _service('ai/nvc-v2', {
      '感受': [
        {'name': '高兴、安心', 'intensity': 4}
      ],
      'needs': [
        '休息',
        {'value': '支持'}
      ],
      'recommended_method': ' selfCompassion ',
    }).analyzeNVC('假期开始了');
    expect(result.observation, '假期开始了');
    expect(result.feelings.map((f) => f.feeling), ['高兴', '安心']);
    expect(result.feelings.first.intensity, IntensityLevel.high);
    expect(result.needs.map((n) => n.need), ['休息', '支持']);
    expect(result.recommendedMethod, 'selfCompassion');
    expect(result.analyzedAt.isBefore(start), isFalse);
  });

  test('Ocean NVC preserves provided timestamp and camel case method',
      () async {
    final result = await _service('ai/nvc-v2', {
      'observation': '记下了今天的事',
      'analyzedAt': '2026-04-11T11:00:00Z',
      'recommendedMethod': 'gentleRecovery',
    }).analyzeNVC('内容');
    expect(result.analyzedAt, DateTime.utc(2026, 4, 11, 11));
    expect(result.recommendedMethod, 'gentleRecovery');
  });

  test('NVC v2 forwards existing Sarah style, nickname and avoidTopics settings',
      () async {
    final sarah = SarahCompanionService();
    await sarah.setResponseStyle(SarahResponseStyle.rational);
    await sarah.setNickname('小海');
    await sarah.addAvoidTopic('前任');

    final ocean = _CapturingOcean();
    final service = CozeAIService(
      ocean: ocean,
      auth: _Consent(),
      sarahCompanion: sarah,
    );
    await service.analyzeNVC('今天有点累');

    expect(ocean.endpoint, 'ai/nvc-v2');
    expect(ocean.body!['transcription'], '今天有点累');
    expect(ocean.body!['style'], 'rational');
    expect(ocean.body!['nickname'], '小海');
    expect(ocean.body!['avoidTopics'], ['前任']);
  });

  test('NVC v2 without Sarah companion sends only transcription (backward safe)',
      () async {
    final ocean = _CapturingOcean();
    final service = CozeAIService(ocean: ocean, auth: _Consent());
    await service.analyzeNVC('标题');

    expect(ocean.endpoint, 'ai/nvc-v2');
    expect(ocean.body!['transcription'], '标题');
    expect(ocean.body!.containsKey('style'), isFalse);
    expect(ocean.body!.containsKey('nickname'), isFalse);
    expect(ocean.body!.containsKey('avoidTopics'), isFalse);
  });

  test('daily summary accepts score 7.0 and uses local generation metadata',
      () async {
    final summary = await _service('ai/daily-summary-v2', {
      'date': '2026-04-11',
      'score': 7.0,
      'mood_word': '轻松',
      'one_sentence': '今天休息得很好',
    }).generateDailySummary(
        const [DailySummaryRecord(recordTime: '10:00', content: '放假')],
        DateTime(2026, 4, 11));
    expect(summary.score, 7);
    expect(summary.recordCount, 1);
  });

  test('daily summary unwraps data and choices with numeric record_count',
      () async {
    final summary = await _service('ai/daily-summary-v2', {
      'data': {
        'choices': [
          {
            'message': {
              'content': {
                'date': '2026-04-11',
                'score': 7.0,
                'record_count': 3.0,
                'mood_word': '轻松',
                'one_sentence': '今天休息得很好',
              }
            }
          }
        ]
      }
    }).generateDailySummary(const [], DateTime(2026, 4, 11));
    expect(summary.score, 7);
    expect(summary.recordCount, 3);
  });

  test(
      'Ocean deep analysis accepts nested and flattened responses and checks method',
      () async {
    analyze(Map<String, dynamic> data) =>
        _service('ai/deep-analysis', data).generateDeepAnalysis(
            methodType: 'selfCompassion', transcription: '放假');
    final nested = await analyze({
      'face': 'high',
      'analysis': {
        'emotions': [
          {'name': '放松', 'intensity': 7}
        ]
      },
      'response': {
        'insight': '看见自己',
        'micro_action': {'text': '深呼吸'}
      },
    });
    expect(nested.emotions.single.intensity, 70);
    expect(nested.groundedUnderstanding, '看见自己');
    expect(nested.oneSmallStep, '深呼吸');
    final flat = await analyze(nested.toJson()..remove('analyzedAt'));
    expect(flat.groundedUnderstanding, nested.groundedUnderstanding);
    expect(flat.emotions.single.intensity, 70);
    await expectLater(
        analyze({'type': 'gentleRecovery'}), throwsFormatException);
  });
}
