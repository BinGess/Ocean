# 瞬记 v1.7 ｜ Ocean 服务端需求与联调样例

三项 AI 代理已完成游客与登录用户联调。以下为请求、响应约定与虚构示例。

## P0 · 接管 Coze 调用

正式包不再内置 Coze Token。请在服务端配置各智能体，完成请求转发、结果解析和字段校验，撤销并轮换曾提交到仓库的凭证。请评估旧版直连客户端的影响，告知切换时间。请勿在日志中记录日记正文、对话或凭证。

- 三个请求都使用 POST 和 `Content-Type: application/json`。登录用户沿用 `Authorization: Bearer <Ocean access token>`。
- 游客在同意 AI 授权后通过 POST `/api/v1/ai/guest-token` 取得 `guestToken` 和 `expiresAt`。凭证只缓存在内存中，有效期 15 分钟，临近到期时重新申请。每凭证每分钟 3 次，收到 401 只重签一次，429 不自动重试。登录用户沿用账号 Token 和刷新流程，登录失败不会降级为游客。
- 成功时直接返回 JSON 对象，不加 `data` 包装，不返回 Coze 原始文本或流式事件。时间戳使用带时区的 ISO 8601。上游失败时返回非 2xx，不用空对象或假分数表示成功。

### 1. POST /api/v1/ai/nvc

使用 NVC 智能体。请求样例

```json
{"transcription":"会上我说到一半被打断了，有点难过。"}
```

响应样例

```json
{
  "observation":"会上发言时被打断。",
  "feelings":[{"feeling":"难过","intensity":3}],
  "needs":[{"need":"被倾听","reason":"希望能把自己的想法说完。"}],
  "request":"下次可以让我先说完吗？",
  "insight":"你在意的是有机会把想法完整表达出来。",
  "recommendedMethod":"boundarySupport",
  "analyzedAt":"2026-12-20T08:00:00Z"
}
```

intensity 是 1 至 5 的整数。request、insight、recommendedMethod 可为空。recommendedMethod 有值时取下文五个方法之一。

### 2. POST /api/v1/ai/daily-summary

使用日总结智能体。recordTime 是客户端本地时间的展示字符串，按请求中的 date 归日。

```json
{
  "date":"2026-12-20",
  "records":[
    {"recordTime":"2026-12-20 周日 10:30","content":"发言时被打断了。"},
    {"recordTime":"2026-12-20 周日 15:00","content":"后来同事听我把话说完了。"}
  ]
}
```

响应样例

```json
{
  "date":"2026-12-20",
  "mood_word":"释然",
  "one_sentence":"你把没说完的话说完了，也感到轻松了一些。",
  "score":7,
  "record_count":2,
  "generated_at":"2026-12-20T08:10:00Z"
}
```

date 必须与请求一致。score 为 0 至 10 的整数，0 是有效值。字段名保留下划线。

### 3. POST /api/v1/ai/deep-analysis

按 methodType 路由至对应智能体。下表中的配置组沿用客户端现有命名，供服务端迁移时对照。

| methodType | 配置组 |
| --- | --- |
| cognitiveReframe | COZE_DEEP_CBT_* |
| releaseControl | COZE_DEEP_ACT_* |
| selfCompassion | COZE_DEEP_ANALYSIS_* |
| boundarySupport | COZE_DEEP_DBT_* |
| gentleRecovery | COZE_DEEP_BA_* |

请求样例

```json
{"methodType":"boundarySupport","transcription":"会上我说到一半被打断了，有点难过。"}
```

响应必填字段样例

```json
{
  "type":"boundarySupport",
  "title":"把话说完",
  "methodLabel":"边界支持",
  "theorySource":"DBT",
  "overview":"你希望有机会完整表达。",
  "stuckPoint":"被打断时，很难马上接回话题。",
  "groundedUnderstanding":"你可以先说明自己还有一句话要说。",
  "oneSmallStep":"试着说，我想先把这一点说完。",
  "steadySentence":"我的表达也值得被听见。",
  "analyzedAt":"2026-12-20T08:15:00Z"
}
```

type 必须等于请求中的 methodType。请保留智能体已有的结构化结果，按可用情况补充 face（low 或 high）、enoughSignal（布尔值）、resonance、emotions（对象数组，含 name 和 0 至 100 的 intensity）、observedLabel、observedValue、truthLabel、truthValue、microActionKind。

## P1 · 确认已有趋势接口

请提供 `GET /api/v1/analysis/emotion-trend` 的脱敏成功和空数据 JSON，说明 start_date、end_date 的区间和时区、granularity 是否支持按天、top_n 及缺失日期的含义。当前客户端使用本地数据，暂不需要新增接口。

## 联调交付

1. 上线后复核游客凭证和账号刷新流程。
2. 请提供测试环境地址和测试账号获取方式。凭证走团队安全渠道。请附 3 个 AI 代理的成功与失败响应样例，以及趋势接口的真实脱敏样例。
3. 联调重点覆盖五种深入分析路由、日总结 0 分、游客和已登录用户、跨账号拒绝、限流、首次同步及记录删除。

周报继续使用现有定时任务。此轮无需新增主动周报生成、录音上传、月历、重复模式统计或每日提醒接口。完整的 App Store 收据验签与 ASR 代理迁移可独立排期。
