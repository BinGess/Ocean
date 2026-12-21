# 瞬记 P0 / P1 联调与验收

本次以工作区 `v1.7` 为基线，保留四个 Tab 和现有记录结构。月历、7 / 30 天趋势及重复模式都从当前账号可见的本地记录读取。日总结真实的 0 分与缺失数据分开处理。音频仅存本机。Sarah 沿用每周来信。

## 构建与凭证

- Release 构建使用 [README 的 ASR 配置](../README.md#4-配置语音识别) 与 `tool/release_asr.py`。Xcode Archive 同样要求仓库外的 ASR JSON。Debug 缺少 ASR 配置时仍可手动输入。
- 构建参数仍可能从客户端中提取。发布配置只传必要字段，勿传 Coze Token。请立即在服务端撤销并轮换曾提交的凭证，后续改用短期 ASR 凭证。
- 默认走 Ocean 代理。仅本地 Debug 调试直连时运行 `flutter run --dart-define-from-file="$HOME/.config/ocean/debug.json" --dart-define=USE_CLIENT_COZE=true`。代理失败时正式包不回退至 Coze。
- 常规回归运行 `flutter test --no-pub`。真实 ASR 联网测试单独运行 `flutter test test/asr_connect_test.dart --dart-define=RUN_LIVE_ASR=true --dart-define-from-file="$HOME/.config/ocean/asr.json"`，仅使用专用测试凭证。

- 发布前运行 `python3 tool/check_release_coze.py build/ios/iphoneos/Runner.app`。也可传入签名后的 IPA、APK 或 AAB 路径，检查最终分发文件。

## Ocean 代理

游客在同意 AI 授权后通过 POST `/api/v1/ai/guest-token` 取得 `guestToken` 和 `expiresAt`。凭证只缓存在内存中，有效期 15 分钟，临近到期时重新申请。每凭证每分钟 3 次，收到 401 只重签一次，429 不自动重试。登录用户沿用账号 Token 和刷新流程，登录失败不会降级为游客。 已用虚构记录完成游客和审核账号的三类接口联调。

| 路径 | 请求 | 成功响应 |
| --- | --- | --- |
| `/api/v1/ai/nvc` | `{transcription}` | 按 [NVCAnalysis](../lib/domain/entities/nvc_analysis.dart) 返回 observation、feelings、needs、analyzedAt 等字段。感受强度为 1 至 5 的整数 |
| `/api/v1/ai/daily-summary` | `{date, records: [{recordTime, content}]}`，date 为 YYYY-MM-DD | date 与请求一致，包含 mood_word、one_sentence、score（0 至 10 整数）、record_count、generated_at |
| `/api/v1/ai/deep-analysis` | `{methodType, transcription}` | 按 [DeepAnalysisResult](../lib/domain/entities/deep_analysis_result.dart) 返回，type 与 methodType 一致 |

周报生成沿用服务端定时任务。情绪趋势接口尚无已登录账号的真实响应样本。确认 `/api/v1/analysis/emotion-trend` 字段、日期时区和缺失值语义后，再接入远端增强。

## iOS 验收

已用独立模拟器验证首次引导、年龄确认、本地模式、延迟处理 `shunji://record/voice`、拒绝麦克风权限、保存文字、月历标记和洞察空状态。检查了应用包内的 VoiceWidget 与 PrivacyInfo.xcprivacy，并确认包内无 `.env`。

本机 Xcode 模拟器构建临时指定 iOS 15 和 arm64，SDK 27 构建时主应用和组件均要求 iOS 15，更早的 SDK 分别沿用 iOS 13、iOS 14，锁屏组件需要 iOS 16。复现时在 ios 目录运行

```sh
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath ../build/shunji-ios \
  IPHONEOS_DEPLOYMENT_TARGET=15.0 ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGN_IDENTITY=- build
```

### 上线前还需完成

- [ ] 真机测试授予和撤销 AI 授权、连续两次录音、断网后文件补转写、播放和暂停、删除录音与换机后的缺失文件。文件补转写需要网络。
- [ ] 为 `com.mindflow.app.mindflow.VoiceWidget` 配置签名。在真机验证桌面与锁屏入口，应用锁应先于录音。验证提醒首次授权、改时、关闭和跳转，验证生产 APNs 的 Sarah 来信跳转。
- [ ] 在 App Store Connect 核对月卡 `mindflow_pro_monthly` 与暂定年卡 `mindflow_pro_yearly`，用沙盒验证单商品、双商品、购买、过期和恢复。价格来自 StoreKit，当前按交易时间加 30 / 365 天本地估算权益。仍需服务端验签及真实到期日校验。未获取到试用资格时不承诺试用。
- [ ] 核对应用商店截图、订阅说明、年龄分级、隐私披露和 AI 生成内容说明。用生产配置归档，复核正式签名与凭证范围。
