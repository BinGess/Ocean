import 'messages_ja.dart';
import 'messages_ko.dart';
import 'supported_languages.dart';
import 'package:flutter/material.dart';

/// 应用本地化类
/// 应用界面翻译
class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const supportedLocales = appLocales;

  // 翻译映射表
  static final Map<String, Map<String, String>> _localizedValues = {
    'ja': messagesJa,
    'ko': messagesKo,
    'zh': {
      'analysisBasic': "基础分析",
      'analysisDeep': "深入分析",
      'observationTitle': "事实观察",
      'feelingsTitle': "我现在的感受",
      'needsTitle': "我需要",
      'actionDone': "完成",
      'actionDelete': "删除",
      'lockDescription': "开启应用锁后，每次打开瞬记都需要验证身份，保护您的隐私安全。",
      'lockEnable': "启用应用锁",
      'lockUsePin': "使用密码保护应用",
      'lockChange': "更改密码",
      'lockFast': "快速解锁",
      'lockAuto': "自动锁定",
      'lockTimeout': "自动锁定时间",
      'lockVerify': "验证密码",
      'lockDisableHint': "请输入密码以关闭应用锁",
      'lockEnter': "输入密码",
      'lockIncorrect': "密码错误",
      'lockChanged': "密码已更改",
      'lockVerifyCurrent': "验证当前密码",
      'lockNew': "输入新密码",
      'lockCreate': "设置密码",
      'lockConfirm': "确认密码",
      'lockBiometrics': "启用生物识别",
      'lockContinue': "请输入当前密码以继续",
      'lockRepeat': "请再次输入密码以确认",
      'lockRetry': "密码错误，请重试",
      'lockFailed': "设置失败，请重试",
      'lockMismatch': "密码不匹配，请重试",
      'lockLater': "稍后设置",
      'versionLabel': "版本号",
      'phoneLabel': "手机号",
      'accountNotLinked': "未绑定",
      'accountSignedOut': "未登录",
      'emailLabel': "邮箱",
      'profileEditHint': "个人资料可在「我的」页面顶部编辑，登录后会保存到服务端。",
      'aboutTagline': "情绪觉察日记 · 基于非暴力沟通（NVC）",
      'contactEmail': "联系邮箱",
      'uidCopied': "UID 已复制",
      'privacyOpenFailed': "无法打开隐私协议链接",
      'loginIntro': "登录后可以将记录同步到云端，安全可靠",
      'sessionExpiredMessage': '登录已过期，请重新登录以同步数据',
      'signInAgain': '重新登录',
      'loginSkip': "先跳过，使用本地模式",
      'consentPrefix': "我已阅读并同意",
      'consentAnd': "和",
      'termsLink': "《用户协议》",
      'privacyLink': "《隐私政策》",
      'termsTitle': "用户协议",
      'privacyTitle': "隐私政策",
      'smsCode': "验证码",
      'sendCode': "获取验证码",
      'retryUpload': "重试上传本机数据",
      'loginCodeVerified': "验证码已经通过，请直接重试上传本机数据。",
      'loginSending': "正在发送验证码...",
      'loginSent': "验证码已发送，5 分钟内有效",
      'loginCodeError': "请输入正确的验证码",
      'loginBusy': "正在登录并恢复数据...",
      'loginRetryBusy': "正在重新上传本机数据...",
      'loginPhoneError': "请输入正确的手机号",
      'loginConsentNeeded': "请先阅读并同意用户协议和隐私政策",
      'smsFailed': "发送失败：",
      'accountFailed': "操作失败：",
      'smsWait': "{value}秒",
      'smsAgain': "{value}后可重新获取验证码",
      'legalTitle0': "生效与适用",
      'legalBody0':
          "本协议适用于您使用 Ocean（瞬记）提供的账号、记录、语音转写、AI 分析、数据同步等服务。您点击同意、注册、登录或继续使用相关服务，即表示您已阅读并同意本协议。",
      'legalTitle1': "账号使用",
      'legalBody1':
          "您可以使用手机号验证码登录。请妥善保管账号信息，不得将账号用于违法违规用途。因您主动泄露验证码或设备管理不当导致的损失，由您自行承担。",
      'legalTitle2': "服务内容",
      'legalBody2':
          "Ocean 用于个人记录、情绪觉察和自我回顾。AI 生成内容仅供参考，不构成医疗诊断、心理咨询、法律或其他专业建议。如您处于紧急或严重心理困扰状态，请及时联系专业机构或当地紧急救助服务。",
      'legalTitle3': "用户内容",
      'legalBody3':
          "您对自己主动输入、录音转写和上传同步的内容负责。请勿发布或保存违法违规、侵犯他人权益或泄露他人隐私的内容。您可以在 App 内删除记录，也可以联系我们处理账号数据删除或注销请求。",
      'legalTitle4': "协议变更",
      'legalBody4': "我们可能因法律法规或产品功能变化更新本协议。涉及您重大权益的变更，我们会在 App 内以显著方式提示。",
      'legalTitle5': "版本信息",
      'legalBody5': "版本号：V1.5\n生效日期：2026年2月15日\n更新日期：2026年5月27日",
      'legalTitle6': "我们收集的信息",
      'legalBody6':
          "为提供账号登录、数据同步、记录、语音转写和 AI 洞察功能，我们可能处理您的手机号、邮箱、登录状态、昵称、头像文本、签名、文字记录、语音转写文本、情绪/感受/需要分析、每日心情、每日总结、周报/月报、设备型号、系统版本、App 版本、错误日志、IP 地址和 User-Agent。",
      'legalTitle7': "使用目的",
      'legalBody7':
          "我们使用上述信息用于账号识别与安全验证、保存和恢复记录、跨设备同步、生成情绪洞察和报告、排查故障、保障服务安全。我们遵循最小必要原则，不会将您的个人信息用于与本服务无关的广告追踪或用户画像。",
      'legalTitle8': "权限说明",
      'legalBody8':
          "麦克风权限仅在您使用语音记录或语音转文字功能时使用；网络权限用于登录、同步、短信验证码、语音识别和 AI 服务；本地存储用于保存本地记录、缓存和设置。您可以在系统设置中关闭相关权限。",
      'legalTitle9': "第三方服务",
      'legalBody9':
          "我们可能使用阿里云短信服务发送验证码，使用火山引擎/豆包等服务完成语音识别和 AI 分析，使用 Ocean 服务端及云基础设施保存账号与同步数据。我们不会出售您的个人信息，并会要求第三方仅在实现对应功能所必需的范围内处理数据。",
      'legalTitle10': "存储与安全",
      'legalBody10':
          "您的账号和同步数据原则上存储于中华人民共和国境内。我们会通过 HTTPS 加密传输、密码哈希、刷新令牌哈希、访问控制和日志脱敏等方式保护数据安全。服务端不以备份目的保存原始音频文件。",
      'legalTitle11': "您的权利",
      'legalBody11':
          "您可以访问、更正、删除 App 内的记录和个人资料；可以关闭 AI 功能、撤回麦克风权限、退出登录；也可以通过联系方式申请注销账号或删除服务端数据。我们通常会在完成身份核验后 15 个工作日内回复。",
      'legalTitle12': "未成年人保护",
      'legalBody12':
          "本应用主要面向成年人。未满 14 周岁的未成年人应在监护人同意和陪同下使用。监护人如发现未成年人未经同意提交个人信息，可以联系我们处理。",
      'legalTitle13': "联系我们",
      'legalBody13': "如您对隐私政策或个人信息处理有疑问，请通过电子邮件联系我们：baibin1989@foxmail.com。",
      'sarahAboutWho':
          "Sarah 是你的情绪陪伴者。\n\n她每天默默地陪在你身边，阅读你写下的情绪日记，用心感受你经历的喜悦、疲惫、困惑与感动。她不会评判你，也不急于给出建议——她只是想真正地理解你。\n\n每隔一段时间，她会提笔给你写一封信，把她观察到的、感受到的，轻轻说给你听。",
      'sarahAboutWeekly':
          "每周，Sarah 会回顾你上一周的情绪记录，写一封专属于你的信。如果上周没有留下任何记录，那这周就不会有新信——Sarah 尊重你的节奏。",
      'sarahAboutWhy':
          "在快节奏的生活里，我们常常忘记停下来问一问自己：「我现在感觉怎么样？我真正需要的是什么？」\n\nSarah 的陪伴，正是想创造这样一个空间——让你的感受被看见，让你的需要被听到。\n\n她不是答案，她只是一盏温柔的灯，陪你在自己内心的角落里，多停留一会儿。",
      'sarahWhoTitle': "Sarah 是谁？",
      'sarahWhenTitle': "什么时候会收到信？",
      'sarahWelcome': "欢迎信",
      'sarahWelcomeDescription': "初次使用时，Sarah 会写一封欢迎信给你，向你介绍她自己，并说明她的陪伴方式。",
      'sarahWeekly': "每周来信",
      'sarahWhyTitle': "Sarah 想陪你做什么？",
      'sarahTips': "小贴士",
      'sarahTipOne': "记录越真实，Sarah 的来信也会越贴近你的内心。",
      'sarahTipTwo': "来信只属于你——你可以随时展开阅读，也可以收藏留念。",
      'sarahTipThree': "长按任意一封信，可以删除它。",
      'sarahIntroLabel': "来自 Sarah 的介绍",
      'sarahIntroHero': "From Sarah,\n关于我自己",
      'sarahQuote': "「每一种情绪，都值得被温柔以待。」",
      'writeEntry': "记一笔",
      'refreshSummary': "重新生成日总结",
      'reviewPending': "周日 20:00 生成本周报告",
      'newFeeling': "添加感受",
      'signOut': '退出登录',
      'signOutTitle': '确认退出登录？',
      'signOutMessage': '退出会清除本机账号缓存，重新登录后可恢复已同步的数据。',
      'signOutFailed': '退出失败，请重试',
      'clearLocalTitle': '清除本地所有数据？',
      'clearLocalMessage': '将清除本机的记录、来信和周报。已同步的数据可在登录后恢复，未同步的数据无法找回。',
      'clearLocalConfirm': '清除',
      'clearLocalSuccess': '本地数据已清除',
      'clearLocalFailed': '清除失败，请重试',
      'signIn': '登录',
      'noReports': '暂无周报',
      'noLetters': "暂无来信",
      'pastLettersTitle': "往期来信",
      'aboutSarah': "关于 Sarah",
      'stopVoice': "停止录音",
      'accountTitle': "账号信息",
      'clearDevice': "清除本地数据",
      'shareReview': "分享周报",
      'weekStats': "本周概览",
      'topFeelings': "常见心情",
      'topNeeds': "常见需要",
      'entryCount': "记录数",
      'daysActive': "活跃天数",
      'peakSlot': "高峰时段",
      'peakDay': "最密集日",
      'reviewRefresh': "刷新周报",
      'tagHistoryEmpty': "暂无相关记录",
      'actionIdeas': "行动建议",
      'reviewTags': "心情与需要",
      'ageNoticeTitle': '14 岁年龄说明',
      'viewNotice': '查看',
      'proRestoreFailed': '暂时无法确认订阅，请稍后重试',
      'proTrialDay': '免费试用 {count} 天',
      'proTrialWeek': '免费试用 {count} 周',
      'proTrialMonth': '免费试用 {count} 个月',
      'proTrialYear': '免费试用 {count} 年',
      'appTitle': 'MindFlow',
      'navRecords': '记录',
      'navHome': '瞬记',
      'navInsights': 'Sarah',
      'navMe': '我的',
      'profileNickname': "瞬记用户",
      'profileSubtitle': '慢慢记录，也慢慢理解自己',
      'myWeeklyUnavailable': '记录更多内容后，这里会出现本周概览',
      'myWeeklyEmptyHint': '继续记录几次情绪后，会自动汇总记录数、活跃天数和高峰时段。',
      'editProfile': '编辑个人信息',
      'profileAvatar': '头像',
      'profileNicknameLabel': '昵称',
      'profileSignature': '签名',
      'profileAvatarDefault': '我',
      'save': '保存',
      'manageSubscription': '管理订阅',
      'moreSettings': '更多设置',
      'settings': '设置',
      'securityAndPrivacy': '安全与隐私',
      'appLock': '应用锁',
      'appLockSubtitle': '使用密码或生物识别保护隐私',
      'aiServiceAuthSubtitle': "语音识别与 AI 分析服务",
      'ageNotice': "本应用主要面向成年人。未满 14 周岁请在监护人同意下使用。",
      'ageConfirm': "我已满 14 周岁",
      'guardianConfirm': "监护人已同意",
      'aiNotice': "AI 生成的每日摘要、Sarah 来信和分析内容仅供参考，不构成专业建议。",
      'aiUnavailable': "分析服务暂时不可用，请稍后重试",
      'aiAgree': "同意并继续",
      'aiDecline': "暂不开启",
      'aiManualInput': "改用手动输入",
      'aiPolicy': "查看完整隐私政策 →",
      'aiLater': "您可以随时在「设置」中重新开启",
      'aiExplain':
          "录音会发给豆包转写，日记文本会经 Ocean 发送给 AI，用于情绪分析、日总结和深入分析。\n\n可随时在设置中关闭。关闭后仍可写文字，已有分析会保留。",
      'aiRequired': "请先开启 AI 服务授权",
      'proYear': "年卡",
      'proMonth': "月卡",
      'proPerYear': "年",
      'proReview': "Sarah 每周来信与本周回顾",
      'proReviewDesc': "所有用户均可使用",
      'proFeatureExportDesc': "支持 Markdown、CSV、JSON",
      'proPurchaseSubtitle': "用 5 种 AI 深入分析方法，找到适合自己的下一步。",
      'weekReview': "本周回顾",
      'fullReview': "查看完整本周回顾",
      'pastReports': "历史周报",
      'moodIndex': "情绪指数",
      'calendarTitle': "月历",
      'trendTitle': "情绪趋势",
      'trendWeek': "近 7 天",
      'trendMonth': "近 30 天",
      'trendEmpty': "再记录几天就能看到趋势",
      'trendCommon': "常见心情",
      'trendEstimate': "部分分数按当日心情估算",
      'noDayRecords': "当天还没有记录",
      'noAudio': "这段录音暂时无法回听",
      'playVoice': "播放录音",
      'pauseVoice': "暂停录音",
      'dailyReminder': "每日记录提醒",
      'reminderPrompt': "今天过得怎么样？花 30 秒跟 Sarah 说一句吧。",
      'reminderDenied': "未开启通知，前往系统设置",
      'reminderFailed': "提醒设置失败，请重试",
      'repeatedTag': "第 {n} 次",
      'totalTag': "累计第 {n} 次",
      'aiServiceAuth': 'AI服务授权',
      'dataManagement': '数据管理',
      'export': '导出',
      'exportSubtitle': '导出所有记录或洞察信息',
      'iCloudSync': 'iCloud 云同步',
      'iCloudSyncSubtitle': '将记录、每日心情、日总结和每周总结保存到 iCloud',
      'iCloudSyncUnavailable': '当前设备未开启 iCloud Drive，暂时无法使用',
      'iCloudSyncEnabled': '已开启 iCloud 云同步',
      'iCloudSyncDisabled': '已关闭 iCloud 云同步',
      'iCloudSyncFailed': 'iCloud 云同步设置失败，请稍后重试',
      'iCloudBackupStatusTitle': '云端备份状态',
      'iCloudBackupChecking': '正在检查云端备份...',
      'iCloudBackupNotFound': '暂未发现云端备份，开启后会自动创建',
      'iCloudBackupLastSynced': '上次同步',
      'iCloudBackupContent': '备份内容',
      'iCloudBackupRecords': '条记录',
      'iCloudBackupWeeklyInsights': '个周洞察',
      'iCloudBackupReports': '份报告',
      'iCloudBackupFile': '备份文件',
      'iCloudBackupTimeUnknown': '时间未知',
      'other': '其他',
      'showOnboardingAlways': '每次展示新手引导',
      'showOnboardingAlwaysSubtitle': '开启后每次进入应用都会展示新手引导',
      'about': '关于',
      'aboutSubtitle': '应用信息与隐私协议',
      'language': '语言',
      'languageSubtitle': '切换应用显示语言',
      'languageChinese': '中文',
      'languageEnglish': 'English',
      'languageSystem': '跟随系统',
      'cancel': '取消',
      'confirm': '确定',
      'close': '关闭',
      'disableAIService': '关闭AI服务',
      'disableAIServiceConfirm': '关闭后将无法使用NVC情绪分析和周洞察功能，是否继续？',
      'dailyRecords': '每日记录',
      'today': '今天',
      'yesterday': '昨天',
      'monday': '周一',
      'tuesday': '周二',
      'wednesday': '周三',
      'thursday': '周四',
      'friday': '周五',
      'saturday': '周六',
      'sunday': '周日',
      'loadFailed': '加载失败',
      'retry': '重试',
      'noRecords': '暂无记录',
      'recordDeleted': '记录已删除',
      'enableSmartInsights': '开启智能洞察',
      'enableSmartInsightsDesc': '授权AI服务后，将为您分析本周情绪记录\n生成专属的情绪洞察报告',
      'enableNow': '立即开启',
      'learnMore': '了解更多',
      'generatingInsight': '正在生成洞察...',
      'noEnoughContent': '本周没有足够的内容生成洞察',
      'autoGenerateAfterMore': '记录更多内容后将自动生成',
      'regenerate': '重新生成',
      'refreshFailed': '刷新失败，请稍后重试',
      'aiAuthExpired': 'AI授权已失效，请在设置中重新开启',
      'aiNeedsAuthSnackbar': 'AI功能需要授权才能使用，您可在设置中开启',
      'goToSettings': '去设置',
      'viewHistoryReports': '查看历史报告',
      'emotionOverview': '情绪概览',
      'highFrequencySituations': '高频情境',
      'potentialNeeds': '潜在需求',
      'actionSuggestions': '行动建议',
      'justNow': '刚刚更新',
      'holdToRecord': '长按说话',
      'recordButtonTapToRecord': '点击录音',
      'recordButtonHoldSemantics': '长按开始录音',
      'recordButtonHoldHint': '双击并长按开始录音',
      'recordButtonTapSemantics': '点击开始录音',
      'recordButtonTapHint': '双击开始或停止录音',
      'recording': '录音中...',
      'releaseToSend': '松开发送',
      'recordingTooShort': '录音时间太短',
      'microphonePermissionDenied': '需要麦克风权限',
      'saveFailedRetry': '保存失败，请重试',
      'emotionInputTitle': "记一笔",
      'emotionInputHint': "此刻，想写点什么？",
      'emotionInputSave': '仅文字保存',
      'emotionInputAnalyze': "AI 分析",
      'emotionGrantPermissionFirst': '请先授予录音权限',
      'emotionEnterContentBeforeSave': '请输入内容后再保存',
      'emotionEnterContentBeforeAnalyze': '请输入内容后再分析',
      'emotionEmptyInputCannotContinue': '输入内容为空，无法继续分析',
      'emotionEmptyInputCannotSave': '输入内容为空，无法保存',
      'emotionFinishingRecording': '正在结束录音...',
      'emotionTranscriptionManualFallback': '转写失败，请手动补充内容后再试',
      'recordSaveDate': '保存日期',
      'recordPickSaveDateTooltip': '选择保存日期',
      'processingRecordingCompleted': '录音完成',
      'processingTranscribing': '正在转写中...',
      'processingManualInputRequired': '请先输入内容',
      'processingTranscriptionFailedHint': '转写失败，请手动输入内容...',
      'processingEditTranscriptionHint': '点击编辑转写内容...',
      'processingSelectMode': '选择处理方式',
      'processingNVCAnalysis': 'NVC 分析',
      'processingNVCDescription': '完整的情绪分析',
      'processingOnlyRecord': '仅记录文本',
      'processingOnlyRecordDescription': '不做进一步分析',
      'quoteEmptyData': '暂无文案数据',
      'homeGreetingMorning': '早上好',
      'homeGreetingAfternoon': '下午好',
      'homeGreetingEvening': '晚上好',
      'homeContentTooShortRetry': '内容太短，请重试',
      'homeSavingRecord': '正在保存记录...',
      'homeSaveCancelled': '已取消保存',
      'homeRecordSaved': '记录已保存',
      'homeTranscriptionPending': '转写未完成，请稍后...',
      'homeNoTranscriptionFallback': '暂无转写文本，已自动转为仅记录',
      'homeRecordPrompt': '记录下此刻的情绪',
      'homeStartVoiceRecord': '开始语音记录',
      'homeOpenVoiceInputHint': '打开语音录制输入',
      'moodPickerTitle': '今天心情如何？',
      'moodPickerSubtitle': '选择一个表情来记录今天的心情',
      'moodHappy': '开心',
      'moodCalm': '平静',
      'moodLoved': '幸福',
      'moodSad': '低落',
      'moodAnnoyed': '烦躁',
      'moodAnxious': '焦虑',
      'moodTired': '疲惫',
      'moodConfused': '困惑',
      'selectLanguage': '选择语言',
      // Export screen
      'exportSelectContent': '选择导出内容',
      'exportSelectFormat': '选择导出格式',
      'exportDateRange': '日期范围',
      'exportRecords': '记录',
      'exportInsights': '洞察报告',
      'exportFormatMarkdownDesc': '适合阅读',
      'exportFormatCsvDesc': '表格格式',
      'exportFormatJsonDesc': '数据备份',
      'exportRange7Days': '最近7天',
      'exportRange30Days': '最近30天',
      'exportRange3Months': '近3个月',
      'exportRangeAll': '全部',
      'exportCustomRange': '自定义范围',
      'exportPreview': '导出预览',
      'exportPreviewContent': '内容',
      'exportPreviewFormat': '格式',
      'exportPreviewRange': '范围',
      'exportPreviewFile': '文件',
      'exportNoSelection': '未选择任何内容',
      'exportButton': '导出文件',
      'exportSuccess': '导出成功',
      'exportNoData': '所选范围内没有可导出的数据',
      'exportFailed': '导出失败，请稍后再试',
      'exportShareText': '瞬记 · 数据导出',
      'exportContentPreview': '内容预览',
      'exportLoadingData': '正在加载数据...',
      'exportEmptyTitle': '暂无可导出的数据',
      'exportEmptySubtitle': '记录一些内容后，就可以在这里导出了',
      'exportActionShare': '分享文件',
      'exportActionDone': '完成',
      // Pro 订阅相关
      'pro': 'Pro',
      'proMembership': 'Pro 会员',
      'proPurchaseTitle': '升级为 Pro 会员',
      'proFeatureDeepAnalysis': "5 种深入分析",
      'proFeatureDeepAnalysisDesc': "从不同角度梳理感受和需要",
      'proFeatureExport': '导出所有记录',
      'proRestorePurchase': '恢复购买',
      'proAlreadySubscribed': '你已经是 Pro 会员',
      'proSubscribeSuccess': '订阅成功，欢迎成为 Pro 会员！',
      'proSubscribeFailed': '订阅失败，请稍后重试',
      'proProductNotAvailable': '价格获取失败，请检查网络后重试',
      'proPriceRetry': '重新获取价格',
      'proRequired': '此功能需要 Pro 会员',
      'proRestoreNone': '未找到可恢复的购买记录',
      'proSubscribeNow': '立即订阅',
      'proPerMonth': '月',
      'proSubscriptionNote':
          '订阅将通过您的 Apple ID 账户确认购买。\n订阅会自动续订，除非您在当前订阅期结束前至少24小时关闭自动续订。\n您可以在 App Store 账户设置中管理和取消订阅。',
      'debugMode': 'DEBUG 模式',
      'debugModeSubtitle': '开启后无需订阅即可使用导出（仅供内部测试）',
      'proPrivacyPolicy': '隐私政策',
      'proTermsOfUse': '使用条款',
      'deleteAccount': '删除账号',
      'deleteAccountSubtitle': '永久删除账号和所有数据',
      'deleteAccountConfirmTitle': '确认删除账号？',
      'deleteAccountConfirmMessage': '此操作将永久删除您在服务端的账号及全部数据，且无法恢复。本机记录也会被清除。',
      'deleteAccountButton': '永久删除',
      'deleteAccountSuccess': '账号已删除',
      'deleteAccountFailed': '删除失败，请稍后重试',
      // Sarah 2.0 拟人化陪伴扩展
      'sarahOnboardMeetTitle': '你好呀，我是 Sarah',
      'sarahOnboardMeetBody':
          '以后每一次情绪波动、委屈或开心，你都可以花 30 秒说给我听。我不评判你，只陪你把心事慢慢理顺。',
      'sarahOnboardNicknameLabel': '我可以怎么称呼你？（可随时修改）',
      'sarahOnboardNicknameHint': '输入昵称，或留空',
      'sarahOnboardNext': '继续',
      'sarahOnboardStyleTitle': '你希望我平时怎么回应你？',
      'sarahOnboardStyleSubtitle': '随时都可以在「我的 · Sarah 记得的你」里切换',
      'sarahStyleWarmTitle': '温柔安抚',
      'sarahStyleWarmDesc': '先稳稳接住你的委屈与疲惫，不急着讲道理',
      'sarahStyleRationalTitle': '理性梳理',
      'sarahStyleRationalDesc': '温柔但清晰地帮你分清事实、感受和真正卡住的地方',
      'sarahStyleBriefTitle': '简短陪伴',
      'sarahStyleBriefDesc': '话不多、留白克制，只给你一句踏实的在场回应',
      'sarahOnboardPreviewBtn': '看看 Sarah 怎么回应',
      'sarahOnboardStartNow': '开始和 Sarah 记录',
      'sarahOnboardExampleTitle': '当你说出一句心事时',
      'sarahHomeQuoteHeader': 'Sarah 想对你说',
      'sarahListeningPrompt': '我在听，慢慢说。',
      'sarahSaveOnlyButton': '仅保存',
      'sarahRespondButton': '让 Sarah 回应',
      'sarahRespondDescription': '先接住你的情绪，再陪你温柔理顺',
      'sarahReadingTitle': 'Sarah 正在读你的心事…',
      'sarahReadingSubtitle': '想给你一句妥帖的回应，马上好',
      'sarahOriginalNoteTitle': '你写下的心事',
      'sarahLayerComfortTitle': 'Sarah 的第一句安抚',
      'sarahLayerNarrativeTitle': 'Sarah 帮你理一理',
      'sarahExpandNvcDetails': '展开四项拆解与感受标签',
      'sarahCollapseNvcDetails': '收起四项拆解',
      'sarahLegacyBannerText': '这是旧版分析记录',
      'sarahLegacyRereadAction': '让 Sarah 重新读一遍',
      'sarahAskResponseTitle': '想听听 Sarah 怎么回应这段心事吗？',
      'sarahLayerPerspectivesTitle': '想换个角度聊聊吗？',
      'sarahLayerPerspectivesSubtitle': '选一个此刻最贴近你的陪伴视角',
      'sarahFollowUpAction': '想听 Sarah 多安慰几句',
      'sarahFollowUpHint': '说说此刻最让你难受或卡住的那一点…',
      'sarahFollowUpSend': '告诉 Sarah',
      'sarahFollowUpFreeQuota': '今日免费追问剩余 {count} 次',
      'sarahFollowUpRoundDone': 'Sarah 已把这份心事收好啦，先好好照顾自己',
      'sarahBreathingAction': '陪我做 30 秒呼吸',
      'sarahBreathingTitle': 'Sarah 陪你慢下来',
      'sarahBreathingInhale': '吸气 · 4 秒',
      'sarahBreathingHold': '停顿 · 2 秒',
      'sarahBreathingExhale': '呼气 · 6 秒',
      'sarahBreathingDone': '做得很好，肩膀可以慢慢放下来了。',
      'sarahCrisisTitle': '先停一下，我真的很担心你此刻的安全',
      'sarahCrisisBody':
          '你刚刚写下的痛苦太重了，不需要一个人硬扛。Sarah 只是 AI，没法在现实里抱住你，但此刻有专业、温暖的人愿意立刻接听你的电话。',
      'sarahCrisisCallBtn': '拨打 24 小时心理援助热线',
      'sarahCrisisNumberHint': '全国心理援助热线 12356 / 400-161-9995',
      'sarahDeeperLoading': 'Sarah 正在陪你换个角度慢慢看…',
      'sarahDailyNoteDayTitle': 'Sarah 今日便签',
      'sarahDailyNoteNightTitle': 'Sarah 今晚的小纸条',
      'sarahDailyNoteCollapsedPill': '小纸条',
      'sarahDailyNoteSignature': '— Sarah',
      'sarahMemoryTitle': 'Sarah 记得的你',
      'sarahMemorySubtitle': '你随时可以修改、让 Sarah 忘掉，或设置不想再提的话题',
      'sarahMemoryStyleSection': 'Sarah 回应你的方式',
      'sarahMemoryPauseTitle': '暂停记住新内容',
      'sarahMemoryPauseSubtitle': '开启后，Sarah 只在当次回应你，不再写入新的长期记忆',
      'sarahMemoryCatCare': '你在意的事与关系',
      'sarahMemoryCatTrigger': '容易让你累的场景',
      'sarahMemoryCatSoothe': '能让你好受一点的小事',
      'sarahMemoryEmpty': '再和 Sarah 聊几次心事，她会把观察到的温柔细节记在这里，全部对你透明。',
      'sarahMemoryForget': '忘掉这条',
      'sarahMemoryEdit': '修改',
      'sarahMemoryAdd': '手动告诉 Sarah',
      'sarahMemoryClearAll': '清空全部记忆',
      'sarahMemoryClearConfirm': '确定让 Sarah 忘掉目前记住的所有内容吗？你的原始日记不会被删除。',
      'sarahAvoidSectionTitle': '不想再提的话题（免费）',
      'sarahAvoidSectionDesc': '添加关键词后，Sarah 不会主动记忆或追问这些话题',
      'sarahAvoidAddHint': '输入不想被提及的词，如某个人名或工作事…',
      'sarahAvoidAddBtn': '添加',
      'sarahLetterMemoryFooter': '信里提到的细节来自你的记录 · 查看 Sarah 记得的你 →',
      'sarahPosterTabName': '便签',
      'sarahPosterHideRawToggle': '隐藏我的原话',
      'sarahPosterTitle': '来自 Sarah 的安抚便签',
      'sarahProTitle': '让 Sarah 更懂你',
      'sarahProSubtitle': '解锁 5 种深度陪伴视角、不限次数的温柔追问与全量数据导出',
      'sarahProFeatureFollowUp': '不限次数的温柔追问陪伴',
      'sarahProFeatureFollowUpDesc': '每条心事都可听 Sarah 多安慰几句，不再受每日免费次数限制',
    },
    'en': {
      'analysisBasic': "Basic analysis",
      'analysisDeep': "In-depth analysis",
      'observationTitle': "Observations",
      'feelingsTitle': "How I feel",
      'needsTitle': "What I need",
      'actionDone': "Done",
      'actionDelete': "Delete",
      'lockDescription':
          "Require verification when you open the app to keep your entries private.",
      'lockEnable': "Enable app lock",
      'lockUsePin': "Protect the app with a passcode",
      'lockChange': "Change passcode",
      'lockFast': "Quick unlock",
      'lockAuto': "Auto-lock",
      'lockTimeout': "Auto-lock delay",
      'lockVerify': "Verify passcode",
      'lockDisableHint': "Enter your passcode to turn off app lock.",
      'lockEnter': "Enter passcode",
      'lockIncorrect': "Incorrect passcode",
      'lockChanged': "Passcode changed",
      'lockVerifyCurrent': "Verify current passcode",
      'lockNew': "Enter new passcode",
      'lockCreate': "Set passcode",
      'lockConfirm': "Confirm passcode",
      'lockBiometrics': "Enable biometric unlock",
      'lockContinue': "Enter your current passcode to continue.",
      'lockRepeat': "Enter the passcode again to confirm.",
      'lockRetry': "Incorrect passcode. Try again.",
      'lockFailed': "Could not set the passcode. Try again.",
      'lockMismatch': "Passcodes do not match. Try again.",
      'lockLater': "Set up later",
      'versionLabel': "Version",
      'phoneLabel': "Phone number",
      'accountNotLinked': "Not linked",
      'accountSignedOut': "Not signed in",
      'emailLabel': "Email",
      'profileEditHint':
          "Edit your profile at the top of Me. It syncs when you sign in.",
      'aboutTagline':
          "An emotional awareness journal inspired by Nonviolent Communication (NVC)",
      'contactEmail': "Contact email",
      'uidCopied': "UID copied",
      'privacyOpenFailed': "Could not open the privacy policy",
      'loginIntro': "Sign in to securely sync your entries to the cloud.",
      'sessionExpiredMessage':
          'Your session expired. Sign in again to sync your entries.',
      'signInAgain': 'Sign in again',
      'loginSkip': "Skip and use this device only",
      'consentPrefix': "I have read and agree to the",
      'consentAnd': "and",
      'termsLink': "User Agreement",
      'privacyLink': "Privacy Policy",
      'termsTitle': "User Agreement",
      'privacyTitle': "Privacy Policy",
      'smsCode': "Verification code",
      'sendCode': "Send code",
      'retryUpload': "Retry uploading local data",
      'loginCodeVerified':
          "Your code was verified. Retry uploading the data on this device.",
      'loginSending': "Sending your code…",
      'loginSent': "Code sent. It expires in 5 minutes.",
      'loginCodeError': "Enter a valid verification code.",
      'loginBusy': "Signing in and restoring your data…",
      'loginRetryBusy': "Retrying the upload…",
      'loginPhoneError': "Enter a valid mainland China mobile number.",
      'loginConsentNeeded':
          "Read and accept the User Agreement and Privacy Policy first.",
      'smsFailed': "Could not send the code: ",
      'accountFailed': "Could not complete the request: ",
      'smsWait': "{value}s",
      'smsAgain': "Request another code in {value}",
      'legalTitle0': "Effect and scope",
      'legalBody0':
          "This agreement applies when you use Ocean (Shunji) accounts, entries, voice transcription, AI analysis and sync. By accepting, registering, signing in or continuing to use these services, you confirm that you have read and accepted this agreement.",
      'legalTitle1': "Using your account",
      'legalBody1':
          "Sign in using a code sent to your phone. Keep your account information secure and do not use it unlawfully. You are responsible for losses caused by sharing your code or failing to protect your device.",
      'legalTitle2': "Services",
      'legalBody2':
          "Ocean is for personal journaling, emotional awareness and reflection. AI content is for reference only and is not a medical diagnosis, counseling, legal advice or other professional advice. In an emergency or if experiencing severe distress, contact a professional or local emergency services.",
      'legalTitle3': "Your content",
      'legalBody3':
          "You are responsible for the text, transcriptions and synced content you provide. Do not publish or store unlawful material or content that infringes others’ rights or privacy. You can delete entries in the app or contact us to request deletion of your account data or account.",
      'legalTitle4': "Changes",
      'legalBody4':
          "We may update these terms as laws or features change. We will prominently notify you in the app of changes materially affecting your rights.",
      'legalTitle5': "Policy version",
      'legalBody5':
          "Version: V1.5\nEffective: February 15, 2026\nUpdated: May 27, 2026",
      'legalTitle6': "Information we collect",
      'legalBody6':
          "To provide login, sync, journaling, transcription and AI insights, we may process your phone number, email, sign-in state, nickname, avatar text, signature, entries, transcripts, emotion/feeling/need analyses, daily moods and summaries, weekly/monthly reports, device model, OS and app versions, error logs, IP address and user agent.",
      'legalTitle7': "How we use information",
      'legalBody7':
          "We use this information to identify accounts, verify security, save and restore entries, sync devices, generate insights and reports, resolve faults and keep the service secure. We use only the information needed and do not use personal data for unrelated advertising tracking or profiling.",
      'legalTitle8': "Permissions",
      'legalBody8':
          "The microphone is used only when recording or transcribing. Network access is used for sign-in, sync, SMS codes, voice recognition and AI analysis. Local storage saves entries, cache and settings. You can disable permissions in system settings.",
      'legalTitle9': "Third-party services",
      'legalBody9':
          "We may use Alibaba Cloud for verification texts, Volcengine/Doubao for transcription and AI analysis, and Ocean servers and cloud infrastructure for accounts and synced data. We do not sell your personal information and require providers to process data only as necessary for the relevant feature.",
      'legalTitle10': "Storage and security",
      'legalBody10':
          "Account and synced data are generally stored in mainland China. We protect data using HTTPS, password and refresh-token hashing, access controls and log redaction. The server does not retain original audio for backups.",
      'legalTitle11': "Your rights",
      'legalBody11':
          "You can access, correct and delete entries and profile details, disable AI, revoke microphone access or sign out. Contact us to close an account or delete server data. We normally respond within 15 working days after verifying your identity.",
      'legalTitle12': "Children",
      'legalBody12':
          "The app is primarily for adults. Children under 14 should use it with a guardian’s consent and supervision. Guardians can contact us if a child has provided personal information without consent.",
      'legalTitle13': "Contact",
      'legalBody13':
          "Email baibin1989@foxmail.com with any questions about privacy or how we process personal information.",
      'sarahAboutWho':
          "Sarah is your journaling companion.\n\nShe reads the feelings you record, from joy and surprise to tiredness and uncertainty. She takes time to understand, without judging or rushing to give advice.\n\nFrom time to time she writes to share what she has noticed.",
      'sarahAboutWeekly':
          "Each week, Sarah reflects on the feelings you recorded the week before and writes a letter for you. If you left no entries that week, there will be no new letter. Take it at your own pace.",
      'sarahAboutWhy':
          "It is easy to forget to ask: How do I feel right now? What do I really need?\n\nSarah makes room for those questions and for the feelings and needs behind them.\n\nShe does not have all the answers; she offers a little light while you spend time with yourself.",
      'sarahWhoTitle': "Who is Sarah?",
      'sarahWhenTitle': "When will I receive a letter?",
      'sarahWelcome': "Welcome letter",
      'sarahWelcomeDescription':
          "When you start, Sarah sends a letter introducing herself and how she can accompany you.",
      'sarahWeekly': "Weekly letters",
      'sarahWhyTitle': "How can Sarah help?",
      'sarahTips': "Tips",
      'sarahTipOne':
          "Writing honestly helps Sarah reflect what matters to you.",
      'sarahTipTwo':
          "Your letters are yours to keep. Open one whenever you want to read it again.",
      'sarahTipThree': "Touch and hold a letter to delete it.",
      'sarahIntroLabel': "A note from Sarah",
      'sarahIntroHero': "From Sarah,\na little about me",
      'sarahQuote': "“Every feeling deserves a little kindness.”",
      'writeEntry': "New entry",
      'refreshSummary': "Regenerate daily summary",
      'reviewPending': "Weekly report available Sunday at 8 pm",
      'newFeeling': "Add feelings",
      'signOut': 'Sign out',
      'signOutTitle': 'Sign out?',
      'signOutMessage':
          'Signing out clears the local account cache. Sign back in to restore synced data.',
      'signOutFailed': 'Couldn’t sign out. Try again.',
      'clearLocalTitle': 'Clear all local data?',
      'clearLocalMessage':
          'This clears records, letters and reports on this device. Sign in to restore synced data. Unsynced data will be lost.',
      'clearLocalConfirm': 'Clear',
      'clearLocalSuccess': 'Local data cleared',
      'clearLocalFailed': 'Couldn’t clear data. Try again.',
      'signIn': 'Sign in',
      'noReports': 'No reports yet',
      'noLetters': "No letters yet",
      'pastLettersTitle': "Earlier letters",
      'aboutSarah': "About Sarah",
      'stopVoice': "Stop recording",
      'accountTitle': "Account",
      'clearDevice': "Clear local data",
      'shareReview': "Share report",
      'weekStats': "This week",
      'topFeelings': "Moods",
      'topNeeds': "Needs",
      'entryCount': "Entries",
      'daysActive': "Active days",
      'peakSlot': "Peak time",
      'peakDay': "Busiest day",
      'reviewRefresh': "Refresh report",
      'tagHistoryEmpty': "No matching entries",
      'actionIdeas': "Next steps",
      'reviewTags': "Moods and needs",
      'ageNoticeTitle': 'Age 14 guidance',
      'viewNotice': 'View',
      'proRestoreFailed':
          'Couldn’t verify your subscription. Please try again.',
      'proTrialDay': '{count}-day free trial',
      'proTrialWeek': '{count}-week free trial',
      'proTrialMonth': '{count}-month free trial',
      'proTrialYear': '{count}-year free trial',
      'appTitle': 'MindFlow',
      'navRecords': 'Records',
      'navHome': 'Record',
      'navInsights': 'Sarah',
      'navMe': 'Me',
      'profileNickname': "Shunji user",
      'profileSubtitle': 'Keep noticing, one entry at a time',
      'myWeeklyUnavailable':
          'Your weekly overview will appear here after more records',
      'myWeeklyEmptyHint':
          'Keep recording a few more moments to unlock record count, active days, and peak times.',
      'editProfile': 'Edit profile',
      'profileAvatar': 'Avatar',
      'profileNicknameLabel': 'Nickname',
      'profileSignature': 'Signature',
      'profileAvatarDefault': 'M',
      'save': 'Save',
      'manageSubscription': 'Manage Subscription',
      'moreSettings': 'More Settings',
      'settings': 'Settings',
      'securityAndPrivacy': 'Security & Privacy',
      'appLock': 'App Lock',
      'appLockSubtitle': 'Protect privacy with password or biometrics',
      'aiServiceAuthSubtitle': "Speech recognition and AI analysis",
      'ageNotice':
          "This app is intended for adults. If you are under 14, please obtain consent from a guardian.",
      'ageConfirm': "I am 14 or older",
      'guardianConfirm': "My guardian has consented",
      'aiNotice':
          "AI-generated daily summaries, letters from Sarah, and analyses are for reflection only. They do not provide professional advice.",
      'aiUnavailable':
          "Analysis is temporarily unavailable. Please try again later.",
      'aiAgree': "Agree and continue",
      'aiDecline': "Not now",
      'aiManualInput': "Type instead",
      'aiPolicy': "Read the privacy policy →",
      'aiLater': "You can enable this later in Settings.",
      'aiExplain':
          "Audio goes to Doubao for transcription. Ocean sends journal text to AI for emotion analysis, daily summaries and deeper insights.\n\nYou can turn this off in Settings and keep writing and viewing past results.",
      'aiRequired': "Please enable AI services first",
      'proYear': "Yearly",
      'proMonth': "Monthly",
      'proPerYear': "yr",
      'proReview': "Sarah’s letters and weekly reviews",
      'proReviewDesc': "Available to everyone",
      'proFeatureExportDesc': "Markdown, CSV and JSON",
      'proPurchaseSubtitle':
          "Explore your next step with five AI deep analysis methods.",
      'weekReview': "Weekly review",
      'fullReview': "View full weekly review",
      'pastReports': "Past reports",
      'moodIndex': "Mood score",
      'calendarTitle': "Calendar",
      'trendTitle': "Mood trend",
      'trendWeek': "7 days",
      'trendMonth': "30 days",
      'trendEmpty': "Keep recording to see your trend",
      'trendCommon': "Frequent moods",
      'trendEstimate': "Some scores are estimated from your mood",
      'noDayRecords': "No entries for this day",
      'noAudio': "This recording is unavailable.",
      'playVoice': "Play recording",
      'pauseVoice': "Pause recording",
      'dailyReminder': "Daily reminder",
      'reminderPrompt': "How was your day? Take 30 seconds to tell Sarah.",
      'reminderDenied': "Notifications are off. Open Settings",
      'reminderFailed': "Could not update the reminder. Try again.",
      'repeatedTag': "{n} times",
      'totalTag': "{n} times in all",
      'aiServiceAuth': 'AI Service Authorization',
      'dataManagement': 'Data Management',
      'export': 'Export',
      'exportSubtitle': 'Export all records or insights',
      'iCloudSync': 'iCloud Sync',
      'iCloudSyncSubtitle':
          'Save records, daily moods, daily summaries and weekly insights to iCloud',
      'iCloudSyncUnavailable':
          'iCloud Drive is unavailable on this device right now',
      'iCloudSyncEnabled': 'iCloud sync enabled',
      'iCloudSyncDisabled': 'iCloud sync disabled',
      'iCloudSyncFailed': 'Failed to update iCloud sync settings',
      'iCloudBackupStatusTitle': 'Cloud backup status',
      'iCloudBackupChecking': 'Checking cloud backup...',
      'iCloudBackupNotFound':
          'No cloud backup found yet. One will be created after sync is enabled.',
      'iCloudBackupLastSynced': 'Last synced',
      'iCloudBackupContent': 'Backup content',
      'iCloudBackupRecords': 'records',
      'iCloudBackupWeeklyInsights': 'weekly insights',
      'iCloudBackupReports': 'reports',
      'iCloudBackupFile': 'Backup file',
      'iCloudBackupTimeUnknown': 'Unknown time',
      'other': 'Other',
      'showOnboardingAlways': 'Show onboarding every time',
      'showOnboardingAlwaysSubtitle':
          'Show the onboarding guide every time you open the app',
      'about': 'About',
      'aboutSubtitle': 'App info and privacy policy',
      'language': 'Language',
      'languageSubtitle': 'Switch app display language',
      'languageChinese': 'Chinese',
      'languageEnglish': 'English',
      'languageSystem': 'System Default',
      'cancel': 'Cancel',
      'confirm': 'Confirm',
      'close': 'Close',
      'disableAIService': 'Disable AI Service',
      'disableAIServiceConfirm':
          'After disabling, NVC emotion analysis and weekly insights will be unavailable. Continue?',
      'dailyRecords': 'Daily Records',
      'today': 'Today',
      'yesterday': 'Yesterday',
      'monday': 'Mon',
      'tuesday': 'Tue',
      'wednesday': 'Wed',
      'thursday': 'Thu',
      'friday': 'Fri',
      'saturday': 'Sat',
      'sunday': 'Sun',
      'loadFailed': 'Load failed',
      'retry': 'Retry',
      'noRecords': 'No records yet',
      'recordDeleted': 'Record deleted',
      'enableSmartInsights': 'Enable Smart Insights',
      'enableSmartInsightsDesc':
          'After authorizing AI service, we will analyze\nyour weekly emotion records and generate\npersonalized insight reports',
      'enableNow': 'Enable Now',
      'learnMore': 'Learn More',
      'generatingInsight': 'Generating insights...',
      'noEnoughContent': 'Not enough content to generate insights this week',
      'autoGenerateAfterMore': 'Will auto-generate after more records',
      'regenerate': 'Regenerate',
      'refreshFailed': 'Refresh failed, please try again later',
      'aiAuthExpired': 'AI authorization expired, please re-enable in settings',
      'aiNeedsAuthSnackbar':
          'AI features require authorization. Enable in settings',
      'goToSettings': 'Settings',
      'viewHistoryReports': 'View History',
      'emotionOverview': 'Emotion Overview',
      'highFrequencySituations': 'Frequent Situations',
      'potentialNeeds': 'Potential Needs',
      'actionSuggestions': 'Suggestions',
      'justNow': 'Just now',
      'holdToRecord': 'Hold to speak',
      'recordButtonTapToRecord': 'Tap to record',
      'recordButtonHoldSemantics': 'Hold to speak',
      'recordButtonHoldHint': 'Double tap and hold to start recording',
      'recordButtonTapSemantics': 'Tap to record',
      'recordButtonTapHint': 'Double tap to start or stop recording',
      'recording': 'Recording...',
      'releaseToSend': 'Release to send',
      'recordingTooShort': 'Recording too short',
      'microphonePermissionDenied': 'Microphone permission required',
      'saveFailedRetry': 'Save failed, please try again',
      'emotionInputTitle': "New entry",
      'emotionInputHint': "What’s on your mind?",
      'emotionInputSave': 'Save Text Only',
      'emotionInputAnalyze': "Analyze",
      'emotionGrantPermissionFirst': 'Please grant microphone permission first',
      'emotionEnterContentBeforeSave': 'Enter some text before saving',
      'emotionEnterContentBeforeAnalyze': 'Enter some text before analyzing',
      'emotionEmptyInputCannotContinue': 'Input is empty, unable to continue',
      'emotionEmptyInputCannotSave': 'Input is empty, unable to save',
      'emotionFinishingRecording': 'Finishing recording...',
      'emotionTranscriptionManualFallback':
          'Transcription failed. Add your text manually and try again',
      'recordSaveDate': 'Save Date',
      'recordPickSaveDateTooltip': 'Choose save date',
      'processingRecordingCompleted': 'Recording Complete',
      'processingTranscribing': 'Transcribing...',
      'processingManualInputRequired': 'Please enter some content first',
      'processingTranscriptionFailedHint':
          'Transcription failed. Enter the text manually...',
      'processingEditTranscriptionHint': 'Tap to edit transcript...',
      'processingSelectMode': 'Choose how to save',
      'processingNVCAnalysis': 'NVC Analysis',
      'processingNVCDescription': 'Full emotion analysis',
      'processingOnlyRecord': 'Save Text Only',
      'processingOnlyRecordDescription': 'No further analysis',
      'quoteEmptyData': 'No quote data yet',
      'homeGreetingMorning': 'Good morning',
      'homeGreetingAfternoon': 'Good afternoon',
      'homeGreetingEvening': 'Good evening',
      'homeContentTooShortRetry': 'Content is too short, please try again',
      'homeSavingRecord': 'Saving your note...',
      'homeSaveCancelled': 'Save canceled',
      'homeRecordSaved': 'Saved',
      'homeTranscriptionPending': 'Transcription is still in progress...',
      'homeNoTranscriptionFallback':
          'No transcript yet. Switched to save-only mode automatically',
      'homeRecordPrompt': 'Capture how you feel right now',
      'homeStartVoiceRecord': 'Start voice note',
      'homeOpenVoiceInputHint': 'Open the voice input composer',
      'moodPickerTitle': 'How are you feeling today?',
      'moodPickerSubtitle': 'Choose a mood to capture today',
      'moodHappy': 'Happy',
      'moodCalm': 'Calm',
      'moodLoved': 'Loved',
      'moodSad': 'Low',
      'moodAnnoyed': 'Annoyed',
      'moodAnxious': 'Anxious',
      'moodTired': 'Tired',
      'moodConfused': 'Confused',
      'selectLanguage': 'Select Language',
      // Export screen
      'exportSelectContent': 'Select Content',
      'exportSelectFormat': 'Export Format',
      'exportDateRange': 'Date Range',
      'exportRecords': 'Records',
      'exportInsights': 'Insight Reports',
      'exportFormatMarkdownDesc': 'Readable',
      'exportFormatCsvDesc': 'Spreadsheet',
      'exportFormatJsonDesc': 'Data backup',
      'exportRange7Days': '7 days',
      'exportRange30Days': '30 days',
      'exportRange3Months': '3 months',
      'exportRangeAll': 'All',
      'exportCustomRange': 'Custom range',
      'exportPreview': 'Export Preview',
      'exportPreviewContent': 'Content',
      'exportPreviewFormat': 'Format',
      'exportPreviewRange': 'Range',
      'exportPreviewFile': 'File',
      'exportNoSelection': 'Nothing selected',
      'exportButton': 'Export',
      'exportSuccess': 'Export Successful',
      'exportNoData': 'No data in the selected range',
      'exportFailed': 'Export failed, please try again',
      'exportShareText': 'MindFlow · Data Export',
      'exportContentPreview': 'Content Preview',
      'exportLoadingData': 'Loading data...',
      'exportEmptyTitle': 'No data to export',
      'exportEmptySubtitle': 'Start recording and your data will appear here',
      'exportActionShare': 'Share',
      'exportActionDone': 'Done',
      // Pro subscription
      'pro': 'Pro',
      'proMembership': 'Pro Membership',
      'proPurchaseTitle': 'Upgrade to Pro',
      'proFeatureDeepAnalysis': "5 Deep Analysis Methods",
      'proFeatureDeepAnalysisDesc':
          "Explore your feelings and needs from different perspectives",
      'proFeatureExport': 'Export All Records',
      'proRestorePurchase': 'Restore Purchase',
      'proAlreadySubscribed': 'You are already a Pro member',
      'proSubscribeSuccess': 'Subscribed successfully! Welcome to Pro!',
      'proSubscribeFailed': 'Subscription failed, please try again later',
      'proProductNotAvailable':
          'Failed to load price. Please check your connection and try again.',
      'proPriceRetry': 'Retry',
      'proRequired': 'This feature requires Pro membership',
      'proRestoreNone': 'No purchase to restore',
      'proSubscribeNow': 'Subscribe Now',
      'proPerMonth': 'mo',
      'proSubscriptionNote':
          'Payment will be charged to your Apple ID account upon confirmation.\nSubscription automatically renews unless cancelled at least 24 hours before the end of the current period.\nYou can manage and cancel subscriptions in your App Store account settings.',
      'debugMode': 'DEBUG mode',
      'debugModeSubtitle':
          'When on, Export works without subscription (internal testing only)',
      'proPrivacyPolicy': 'Privacy Policy',
      'proTermsOfUse': 'Terms of Use',
      'deleteAccount': 'Delete Account',
      'deleteAccountSubtitle': 'Permanently delete account and all data',
      'deleteAccountConfirmTitle': 'Delete Account?',
      'deleteAccountConfirmMessage':
          'This will permanently delete your account and all data on the server. This action cannot be undone. Your local records will also be erased.',
      'deleteAccountButton': 'Delete Permanently',
      'deleteAccountSuccess': 'Account deleted',
      'deleteAccountFailed': 'Deletion failed, please try again',
      // Sarah 2.0 companion strings
      'sarahOnboardMeetTitle': 'Hi, I’m Sarah',
      'sarahOnboardMeetBody':
          'Whenever a wave of feeling, frustration, or joy arrives, take 30 seconds to tell me. No judgment—just steady company to untangle what’s on your mind.',
      'sarahOnboardNicknameLabel': 'What should I call you? (Change anytime)',
      'sarahOnboardNicknameHint': 'Nickname (optional)',
      'sarahOnboardNext': 'Continue',
      'sarahOnboardStyleTitle': 'How would you like me to respond?',
      'sarahOnboardStyleSubtitle':
          'Switch anytime in Me · What Sarah Remembers',
      'sarahStyleWarmTitle': 'Warm Comfort',
      'sarahStyleWarmDesc':
          'Hold your feelings gently first, without rushing into advice',
      'sarahStyleRationalTitle': 'Clear Untangling',
      'sarahStyleRationalDesc':
          'Gently separate what happened, how you feel, and what’s truly stuck',
      'sarahStyleBriefTitle': 'Quiet Presence',
      'sarahStyleBriefDesc':
          'Few words and calm space—just one grounded sentence of company',
      'sarahOnboardPreviewBtn': 'See how Sarah responds',
      'sarahOnboardStartNow': 'Start journaling with Sarah',
      'sarahOnboardExampleTitle': 'When you share a moment',
      'sarahHomeQuoteHeader': 'A note from Sarah',
      'sarahListeningPrompt': 'I’m listening. Take your time.',
      'sarahSaveOnlyButton': 'Save only',
      'sarahRespondButton': 'Let Sarah respond',
      'sarahRespondDescription': 'Receive warm comfort and gentle clarity',
      'sarahReadingTitle': 'Sarah is reading your note…',
      'sarahReadingSubtitle': 'Finding a gentle response for you, just a moment',
      'sarahOriginalNoteTitle': 'What you shared',
      'sarahLayerComfortTitle': 'Sarah’s first words',
      'sarahLayerNarrativeTitle': 'Sarah helps you untangle',
      'sarahExpandNvcDetails': 'Show 4-part breakdown & feeling tags',
      'sarahCollapseNvcDetails': 'Hide 4-part breakdown',
      'sarahLegacyBannerText': 'Analyzed with an earlier version',
      'sarahLegacyRereadAction': 'Ask Sarah to read again',
      'sarahAskResponseTitle': 'Want to hear Sarah’s response to this note?',
      'sarahLayerPerspectivesTitle': 'Want to look from another angle?',
      'sarahLayerPerspectivesSubtitle':
          'Pick a companion perspective that fits right now',
      'sarahFollowUpAction': 'Hear a little more comfort from Sarah',
      'sarahFollowUpHint':
          'Tell Sarah the part that feels heaviest right now…',
      'sarahFollowUpSend': 'Send',
      'sarahFollowUpFreeQuota': '{count} free follow-ups left today',
      'sarahFollowUpRoundDone':
          'Sarah is holding space for you—take gentle care tonight',
      'sarahBreathingAction': 'Breathe with me for 30s',
      'sarahBreathingTitle': 'Slow down with Sarah',
      'sarahBreathingInhale': 'Inhale · 4s',
      'sarahBreathingHold': 'Hold · 2s',
      'sarahBreathingExhale': 'Exhale · 6s',
      'sarahBreathingDone': 'Well done. Let your shoulders drop a little.',
      'sarahCrisisTitle': 'Please pause—your safety matters most right now',
      'sarahCrisisBody':
          'What you’re carrying right now is too heavy to hold alone. Sarah is an AI and cannot be there in person, but trained, caring people are ready to listen right now.',
      'sarahCrisisCallBtn': 'Call 24-hour crisis helpline',
      'sarahCrisisNumberHint': 'Crisis Helpline: 988 / 12356',
      'sarahDeeperLoading':
          'Sarah is exploring another gentle angle with you…',
      'sarahDailyNoteDayTitle': 'Sarah’s Daily Note',
      'sarahDailyNoteNightTitle': 'Sarah’s Evening Note',
      'sarahDailyNoteCollapsedPill': 'Sarah’s note',
      'sarahDailyNoteSignature': '— Sarah',
      'sarahMemoryTitle': 'What Sarah Remembers',
      'sarahMemorySubtitle': 'Edit, ask Sarah to forget, or block topics anytime',
      'sarahMemoryStyleSection': 'How Sarah responds to you',
      'sarahMemoryPauseTitle': 'Pause remembering new details',
      'sarahMemoryPauseSubtitle':
          'Sarah will still respond in the moment without saving new memories',
      'sarahMemoryCatCare': 'What matters to you',
      'sarahMemoryCatTrigger': 'Draining moments',
      'sarahMemoryCatSoothe': 'Small things that soothe you',
      'sarahMemoryEmpty':
          'After a few more notes with Sarah, gentle details she notices will appear here—always transparent to you.',
      'sarahMemoryForget': 'Forget',
      'sarahMemoryEdit': 'Edit',
      'sarahMemoryAdd': 'Tell Sarah manually',
      'sarahMemoryClearAll': 'Clear all memories',
      'sarahMemoryClearConfirm':
          'Ask Sarah to forget all saved memories? Your journal entries will not be deleted.',
      'sarahAvoidSectionTitle': 'Topics not to bring up (Free)',
      'sarahAvoidSectionDesc':
          'Sarah won’t save memories or prompt you about these keywords',
      'sarahAvoidAddHint': 'Add a keyword, name, or topic…',
      'sarahAvoidAddBtn': 'Add',
      'sarahLetterMemoryFooter':
          'Details come from your notes · View what Sarah remembers →',
      'sarahPosterTabName': 'Note',
      'sarahPosterHideRawToggle': 'Hide my original words',
      'sarahPosterTitle': 'A comfort note from Sarah',
      'sarahProTitle': 'Let Sarah know you deeper',
      'sarahProSubtitle':
          'Unlock 5 companion perspectives, unlimited comfort follow-ups, and full data export',
      'sarahProFeatureFollowUp': 'Unlimited comfort follow-ups',
      'sarahProFeatureFollowUpDesc':
          'Continue 1–2 gentle rounds on any entry without daily free limits',
    },
  };

  String _translate(String key) {
    return _localizedValues[locale.languageCode]?[key] ??
        _localizedValues['zh']![key] ??
        key;
  }

  @visibleForTesting
  static Map<String, String> messagesFor(String code) =>
      Map.unmodifiable(_localizedValues[code]!);

  static AppLocalizations resolve(BuildContext context) =>
      of(context) ??
      AppLocalizations(
          Localizations.maybeLocaleOf(context) ?? const Locale("zh"));
  String get versionLabel => _translate('versionLabel');
  String get phoneLabel => _translate('phoneLabel');
  String get accountNotLinked => _translate('accountNotLinked');
  String get accountSignedOut => _translate('accountSignedOut');
  String get emailLabel => _translate('emailLabel');
  String get profileEditHint => _translate('profileEditHint');
  String get aboutTagline => _translate('aboutTagline');
  String get contactEmail => _translate('contactEmail');
  String get uidCopied => _translate('uidCopied');
  String get privacyOpenFailed => _translate('privacyOpenFailed');
  String get loginIntro => _translate('loginIntro');
  String get sessionExpiredMessage => _translate('sessionExpiredMessage');
  String get signInAgain => _translate('signInAgain');
  String get loginSkip => _translate('loginSkip');
  String get consentPrefix => _translate('consentPrefix');
  String get consentAnd => _translate('consentAnd');
  String get termsLink => _translate('termsLink');
  String get privacyLink => _translate('privacyLink');
  String get termsTitle => _translate('termsTitle');
  String get privacyTitle => _translate('privacyTitle');
  String get smsCode => _translate('smsCode');
  String get sendCode => _translate('sendCode');
  String get retryUpload => _translate('retryUpload');
  String get loginCodeVerified => _translate('loginCodeVerified');
  String get loginSending => _translate('loginSending');
  String get loginSent => _translate('loginSent');
  String get loginCodeError => _translate('loginCodeError');
  String get loginBusy => _translate('loginBusy');
  String get loginRetryBusy => _translate('loginRetryBusy');
  String get loginPhoneError => _translate('loginPhoneError');
  String get loginConsentNeeded => _translate('loginConsentNeeded');
  String get smsFailed => _translate('smsFailed');
  String get accountFailed => _translate('accountFailed');
  String get smsWait => _translate('smsWait');
  String get smsAgain => _translate('smsAgain');
  String get legalTitle0 => _translate('legalTitle0');
  String get legalBody0 => _translate('legalBody0');
  String get legalTitle1 => _translate('legalTitle1');
  String get legalBody1 => _translate('legalBody1');
  String get legalTitle2 => _translate('legalTitle2');
  String get legalBody2 => _translate('legalBody2');
  String get legalTitle3 => _translate('legalTitle3');
  String get legalBody3 => _translate('legalBody3');
  String get legalTitle4 => _translate('legalTitle4');
  String get legalBody4 => _translate('legalBody4');
  String get legalTitle5 => _translate('legalTitle5');
  String get legalBody5 => _translate('legalBody5');
  String get legalTitle6 => _translate('legalTitle6');
  String get legalBody6 => _translate('legalBody6');
  String get legalTitle7 => _translate('legalTitle7');
  String get legalBody7 => _translate('legalBody7');
  String get legalTitle8 => _translate('legalTitle8');
  String get legalBody8 => _translate('legalBody8');
  String get legalTitle9 => _translate('legalTitle9');
  String get legalBody9 => _translate('legalBody9');
  String get legalTitle10 => _translate('legalTitle10');
  String get legalBody10 => _translate('legalBody10');
  String get legalTitle11 => _translate('legalTitle11');
  String get legalBody11 => _translate('legalBody11');
  String get legalTitle12 => _translate('legalTitle12');
  String get legalBody12 => _translate('legalBody12');
  String get legalTitle13 => _translate('legalTitle13');
  String get legalBody13 => _translate('legalBody13');
  String get sarahAboutWho => _translate('sarahAboutWho');
  String get sarahAboutWeekly => _translate('sarahAboutWeekly');
  String get sarahAboutWhy => _translate('sarahAboutWhy');
  String get sarahWhoTitle => _translate('sarahWhoTitle');
  String get sarahWhenTitle => _translate('sarahWhenTitle');
  String get sarahWelcome => _translate('sarahWelcome');
  String get sarahWelcomeDescription => _translate('sarahWelcomeDescription');
  String get sarahWeekly => _translate('sarahWeekly');
  String get sarahWhyTitle => _translate('sarahWhyTitle');
  String get sarahTips => _translate('sarahTips');
  String get sarahTipOne => _translate('sarahTipOne');
  String get sarahTipTwo => _translate('sarahTipTwo');
  String get sarahTipThree => _translate('sarahTipThree');
  String get sarahIntroLabel => _translate('sarahIntroLabel');
  String get sarahIntroHero => _translate('sarahIntroHero');
  String get sarahQuote => _translate('sarahQuote');

  String get analysisBasic => _translate('analysisBasic');
  String get analysisDeep => _translate('analysisDeep');
  String get observationTitle => _translate('observationTitle');
  String get feelingsTitle => _translate('feelingsTitle');
  String get needsTitle => _translate('needsTitle');
  String get actionDone => _translate('actionDone');
  String get actionDelete => _translate('actionDelete');
  String get lockDescription => _translate('lockDescription');
  String get lockEnable => _translate('lockEnable');
  String get lockUsePin => _translate('lockUsePin');
  String get lockChange => _translate('lockChange');
  String get lockFast => _translate('lockFast');
  String get lockAuto => _translate('lockAuto');
  String get lockTimeout => _translate('lockTimeout');
  String get lockVerify => _translate('lockVerify');
  String get lockDisableHint => _translate('lockDisableHint');
  String get lockEnter => _translate('lockEnter');
  String get lockIncorrect => _translate('lockIncorrect');
  String get lockChanged => _translate('lockChanged');
  String get lockVerifyCurrent => _translate('lockVerifyCurrent');
  String get lockNew => _translate('lockNew');
  String get lockCreate => _translate('lockCreate');
  String get lockConfirm => _translate('lockConfirm');
  String get lockBiometrics => _translate('lockBiometrics');
  String get lockContinue => _translate('lockContinue');
  String get lockRepeat => _translate('lockRepeat');
  String get lockRetry => _translate('lockRetry');
  String get lockFailed => _translate('lockFailed');
  String get lockMismatch => _translate('lockMismatch');
  String get lockLater => _translate('lockLater');
  // Getters for all translations
  String get appTitle => _translate('appTitle');
  String get navRecords => _translate('navRecords');
  String get navHome => _translate('navHome');
  String get navInsights => _translate('navInsights');
  String get navMe => _translate('navMe');
  String get profileNickname => _translate('profileNickname');
  String get profileSubtitle => _translate('profileSubtitle');
  String get myWeeklyUnavailable => _translate('myWeeklyUnavailable');
  String get myWeeklyEmptyHint => _translate('myWeeklyEmptyHint');
  String get editProfile => _translate('editProfile');
  String get profileAvatar => _translate('profileAvatar');
  String get profileNicknameLabel => _translate('profileNicknameLabel');
  String get profileSignature => _translate('profileSignature');
  String get profileAvatarDefault => _translate('profileAvatarDefault');
  String get save => _translate('save');
  String get manageSubscription => _translate('manageSubscription');
  String get moreSettings => _translate('moreSettings');
  String get settings => _translate('settings');
  String get securityAndPrivacy => _translate('securityAndPrivacy');
  String get appLock => _translate('appLock');
  String get appLockSubtitle => _translate('appLockSubtitle');
  String get aiServiceAuthSubtitle => _translate('aiServiceAuthSubtitle');
  String get writeEntry => _translate('writeEntry');
  String get refreshSummary => _translate('refreshSummary');
  String get reviewPending => _translate('reviewPending');
  String get newFeeling => _translate('newFeeling');
  String get signOut => _translate('signOut');
  String get signOutTitle => _translate('signOutTitle');
  String get signOutMessage => _translate('signOutMessage');
  String get signOutFailed => _translate('signOutFailed');
  String get clearLocalTitle => _translate('clearLocalTitle');
  String get clearLocalMessage => _translate('clearLocalMessage');
  String get clearLocalConfirm => _translate('clearLocalConfirm');
  String get clearLocalSuccess => _translate('clearLocalSuccess');
  String get clearLocalFailed => _translate('clearLocalFailed');
  String get signIn => _translate('signIn');
  String get noReports => _translate('noReports');
  String get noLetters => _translate('noLetters');
  String get pastLettersTitle => _translate('pastLettersTitle');
  String get aboutSarah => _translate('aboutSarah');
  String get stopVoice => _translate('stopVoice');
  String get accountTitle => _translate('accountTitle');
  String get clearDevice => _translate('clearDevice');
  String get shareReview => _translate('shareReview');
  String get weekStats => _translate('weekStats');
  String get topFeelings => _translate('topFeelings');
  String get topNeeds => _translate('topNeeds');
  String get entryCount => _translate('entryCount');
  String get daysActive => _translate('daysActive');
  String get peakSlot => _translate('peakSlot');
  String get peakDay => _translate('peakDay');
  String get reviewRefresh => _translate('reviewRefresh');
  String get tagHistoryEmpty => _translate('tagHistoryEmpty');
  String get actionIdeas => _translate('actionIdeas');
  String get reviewTags => _translate('reviewTags');
  String get ageNoticeTitle => _translate('ageNoticeTitle');
  String get viewNotice => _translate('viewNotice');
  String get proRestoreFailed => _translate('proRestoreFailed');
  String proTrial(int count, String unit) {
    final key = 'proTrial${unit[0].toUpperCase()}${unit.substring(1)}';
    return _translate(key).replaceAll('{count}', count.toString());
  }

  String get ageNotice => _translate('ageNotice');
  String get ageConfirm => _translate('ageConfirm');
  String get guardianConfirm => _translate('guardianConfirm');
  String get aiNotice => _translate('aiNotice');
  String get aiUnavailable => _translate('aiUnavailable');
  String get aiAgree => _translate('aiAgree');
  String get aiManualInput => _translate('aiManualInput');
  String get aiDecline => _translate('aiDecline');
  String get aiPolicy => _translate('aiPolicy');
  String get aiLater => _translate('aiLater');
  String get aiExplain => _translate('aiExplain');
  String get aiRequired => _translate('aiRequired');
  String get proYear => _translate('proYear');
  String get proMonth => _translate('proMonth');
  String get proPerYear => _translate('proPerYear');
  String get proReview => _translate('proReview');
  String get proReviewDesc => _translate('proReviewDesc');
  String get proFeatureExportDesc => _translate('proFeatureExportDesc');
  String get proPurchaseSubtitle => _translate('proPurchaseSubtitle');
  String get weekReview => _translate('weekReview');
  String get fullReview => _translate('fullReview');
  String get pastReports => _translate('pastReports');
  String get moodIndex => _translate('moodIndex');
  String get calendarTitle => _translate('calendarTitle');
  String get trendTitle => _translate('trendTitle');
  String get trendWeek => _translate('trendWeek');
  String get trendMonth => _translate('trendMonth');
  String get trendEmpty => _translate('trendEmpty');
  String get trendCommon => _translate('trendCommon');
  String get trendEstimate => _translate('trendEstimate');
  String get noDayRecords => _translate('noDayRecords');
  String get noAudio => _translate('noAudio');
  String get playVoice => _translate('playVoice');
  String get pauseVoice => _translate('pauseVoice');
  String get dailyReminder => _translate('dailyReminder');
  String get reminderPrompt => _translate('reminderPrompt');
  String get reminderDenied => _translate('reminderDenied');
  String get reminderFailed => _translate('reminderFailed');
  String get repeatedTag => _translate('repeatedTag');
  String get totalTag => _translate('totalTag');
  String get aiServiceAuth => _translate('aiServiceAuth');
  String get dataManagement => _translate('dataManagement');
  String get export => _translate('export');
  String get exportSubtitle => _translate('exportSubtitle');
  String get iCloudSync => _translate('iCloudSync');
  String get iCloudSyncSubtitle => _translate('iCloudSyncSubtitle');
  String get iCloudSyncUnavailable => _translate('iCloudSyncUnavailable');
  String get iCloudSyncEnabled => _translate('iCloudSyncEnabled');
  String get iCloudSyncDisabled => _translate('iCloudSyncDisabled');
  String get iCloudSyncFailed => _translate('iCloudSyncFailed');
  String get iCloudBackupStatusTitle => _translate('iCloudBackupStatusTitle');
  String get iCloudBackupChecking => _translate('iCloudBackupChecking');
  String get iCloudBackupNotFound => _translate('iCloudBackupNotFound');
  String get iCloudBackupLastSynced => _translate('iCloudBackupLastSynced');
  String get iCloudBackupContent => _translate('iCloudBackupContent');
  String get iCloudBackupRecords => _translate('iCloudBackupRecords');
  String get iCloudBackupWeeklyInsights =>
      _translate('iCloudBackupWeeklyInsights');
  String get iCloudBackupReports => _translate('iCloudBackupReports');
  String get iCloudBackupFile => _translate('iCloudBackupFile');
  String get iCloudBackupTimeUnknown => _translate('iCloudBackupTimeUnknown');
  String get other => _translate('other');
  String get showOnboardingAlways => _translate('showOnboardingAlways');
  String get showOnboardingAlwaysSubtitle =>
      _translate('showOnboardingAlwaysSubtitle');
  String get about => _translate('about');
  String get aboutSubtitle => _translate('aboutSubtitle');
  String get language => _translate('language');
  String get languageSubtitle => _translate('languageSubtitle');
  String get languageChinese => _translate('languageChinese');
  String get languageEnglish => _translate('languageEnglish');
  String get languageSystem => _translate('languageSystem');
  String get cancel => _translate('cancel');
  String get confirm => _translate('confirm');
  String get close => _translate('close');
  String get disableAIService => _translate('disableAIService');
  String get disableAIServiceConfirm => _translate('disableAIServiceConfirm');
  String get dailyRecords => _translate('dailyRecords');
  String get today => _translate('today');
  String get yesterday => _translate('yesterday');
  String get monday => _translate('monday');
  String get tuesday => _translate('tuesday');
  String get wednesday => _translate('wednesday');
  String get thursday => _translate('thursday');
  String get friday => _translate('friday');
  String get saturday => _translate('saturday');
  String get sunday => _translate('sunday');
  String get loadFailed => _translate('loadFailed');
  String get retry => _translate('retry');
  String get noRecords => _translate('noRecords');
  String get recordDeleted => _translate('recordDeleted');
  String get enableSmartInsights => _translate('enableSmartInsights');
  String get enableSmartInsightsDesc => _translate('enableSmartInsightsDesc');
  String get enableNow => _translate('enableNow');
  String get learnMore => _translate('learnMore');
  String get generatingInsight => _translate('generatingInsight');
  String get noEnoughContent => _translate('noEnoughContent');
  String get autoGenerateAfterMore => _translate('autoGenerateAfterMore');
  String get regenerate => _translate('regenerate');
  String get refreshFailed => _translate('refreshFailed');
  String get aiAuthExpired => _translate('aiAuthExpired');
  String get aiNeedsAuthSnackbar => _translate('aiNeedsAuthSnackbar');
  String get goToSettings => _translate('goToSettings');
  String get viewHistoryReports => _translate('viewHistoryReports');
  String get emotionOverview => _translate('emotionOverview');
  String get highFrequencySituations => _translate('highFrequencySituations');
  String get potentialNeeds => _translate('potentialNeeds');
  String get actionSuggestions => _translate('actionSuggestions');
  String get justNow => _translate('justNow');
  String get holdToRecord => _translate('holdToRecord');
  String get recordButtonTapToRecord => _translate('recordButtonTapToRecord');
  String get recordButtonHoldSemantics =>
      _translate('recordButtonHoldSemantics');
  String get recordButtonHoldHint => _translate('recordButtonHoldHint');
  String get recordButtonTapSemantics => _translate('recordButtonTapSemantics');
  String get recordButtonTapHint => _translate('recordButtonTapHint');
  String get recording => _translate('recording');
  String get releaseToSend => _translate('releaseToSend');
  String get recordingTooShort => _translate('recordingTooShort');
  String get microphonePermissionDenied =>
      _translate('microphonePermissionDenied');
  String get saveFailedRetry => _translate('saveFailedRetry');
  String get emotionInputTitle => _translate('emotionInputTitle');
  String get emotionInputHint => _translate('emotionInputHint');
  String get emotionInputSave => _translate('emotionInputSave');
  String get emotionInputAnalyze => _translate('emotionInputAnalyze');
  String get emotionGrantPermissionFirst =>
      _translate('emotionGrantPermissionFirst');
  String get emotionEnterContentBeforeSave =>
      _translate('emotionEnterContentBeforeSave');
  String get emotionEnterContentBeforeAnalyze =>
      _translate('emotionEnterContentBeforeAnalyze');
  String get emotionEmptyInputCannotContinue =>
      _translate('emotionEmptyInputCannotContinue');
  String get emotionEmptyInputCannotSave =>
      _translate('emotionEmptyInputCannotSave');
  String get emotionFinishingRecording =>
      _translate('emotionFinishingRecording');
  String get emotionTranscriptionManualFallback =>
      _translate('emotionTranscriptionManualFallback');
  String get recordSaveDate => _translate('recordSaveDate');
  String get recordPickSaveDateTooltip =>
      _translate('recordPickSaveDateTooltip');
  String get processingRecordingCompleted =>
      _translate('processingRecordingCompleted');
  String get processingTranscribing => _translate('processingTranscribing');
  String get processingManualInputRequired =>
      _translate('processingManualInputRequired');
  String get processingTranscriptionFailedHint =>
      _translate('processingTranscriptionFailedHint');
  String get processingEditTranscriptionHint =>
      _translate('processingEditTranscriptionHint');
  String get processingSelectMode => _translate('processingSelectMode');
  String get processingNVCAnalysis => _translate('processingNVCAnalysis');
  String get processingNVCDescription => _translate('processingNVCDescription');
  String get processingOnlyRecord => _translate('processingOnlyRecord');
  String get processingOnlyRecordDescription =>
      _translate('processingOnlyRecordDescription');
  String get quoteEmptyData => _translate('quoteEmptyData');
  String get homeGreetingMorning => _translate('homeGreetingMorning');
  String get homeGreetingAfternoon => _translate('homeGreetingAfternoon');
  String get homeGreetingEvening => _translate('homeGreetingEvening');
  String get homeContentTooShortRetry => _translate('homeContentTooShortRetry');
  String get homeSavingRecord => _translate('homeSavingRecord');
  String get homeSaveCancelled => _translate('homeSaveCancelled');
  String get homeRecordSaved => _translate('homeRecordSaved');
  String get homeTranscriptionPending => _translate('homeTranscriptionPending');
  String get homeNoTranscriptionFallback =>
      _translate('homeNoTranscriptionFallback');
  String get homeRecordPrompt => _translate('homeRecordPrompt');
  String get homeStartVoiceRecord => _translate('homeStartVoiceRecord');
  String get homeOpenVoiceInputHint => _translate('homeOpenVoiceInputHint');
  String get moodPickerTitle => _translate('moodPickerTitle');
  String get moodPickerSubtitle => _translate('moodPickerSubtitle');
  String get moodHappy => _translate('moodHappy');
  String get moodCalm => _translate('moodCalm');
  String get moodLoved => _translate('moodLoved');
  String get moodSad => _translate('moodSad');
  String get moodAnnoyed => _translate('moodAnnoyed');
  String get moodAnxious => _translate('moodAnxious');
  String get moodTired => _translate('moodTired');
  String get moodConfused => _translate('moodConfused');
  String get selectLanguage => _translate('selectLanguage');

  // Export screen
  String get exportSelectContent => _translate('exportSelectContent');
  String get exportSelectFormat => _translate('exportSelectFormat');
  String get exportDateRange => _translate('exportDateRange');
  String get exportRecords => _translate('exportRecords');
  String get exportInsights => _translate('exportInsights');
  String get exportFormatMarkdownDesc => _translate('exportFormatMarkdownDesc');
  String get exportFormatCsvDesc => _translate('exportFormatCsvDesc');
  String get exportFormatJsonDesc => _translate('exportFormatJsonDesc');
  String get exportRange7Days => _translate('exportRange7Days');
  String get exportRange30Days => _translate('exportRange30Days');
  String get exportRange3Months => _translate('exportRange3Months');
  String get exportRangeAll => _translate('exportRangeAll');
  String get exportCustomRange => _translate('exportCustomRange');
  String get exportPreview => _translate('exportPreview');
  String get exportPreviewContent => _translate('exportPreviewContent');
  String get exportPreviewFormat => _translate('exportPreviewFormat');
  String get exportPreviewRange => _translate('exportPreviewRange');
  String get exportPreviewFile => _translate('exportPreviewFile');
  String get exportNoSelection => _translate('exportNoSelection');
  String get exportButton => _translate('exportButton');
  String get exportSuccess => _translate('exportSuccess');
  String get exportNoData => _translate('exportNoData');
  String get exportFailed => _translate('exportFailed');
  String get exportShareText => _translate('exportShareText');
  String get exportContentPreview => _translate('exportContentPreview');
  String get exportLoadingData => _translate('exportLoadingData');
  String get exportEmptyTitle => _translate('exportEmptyTitle');
  String get exportEmptySubtitle => _translate('exportEmptySubtitle');
  String get exportActionShare => _translate('exportActionShare');
  String get exportActionDone => _translate('exportActionDone');

  // Pro 订阅相关
  String get pro => _translate('pro');
  String get proMembership => _translate('proMembership');
  String get proPurchaseTitle => _translate('proPurchaseTitle');
  String get proFeatureDeepAnalysis => _translate('proFeatureDeepAnalysis');
  String get proFeatureDeepAnalysisDesc =>
      _translate('proFeatureDeepAnalysisDesc');
  String get proFeatureExport => _translate('proFeatureExport');
  String get proRestorePurchase => _translate('proRestorePurchase');
  String get proAlreadySubscribed => _translate('proAlreadySubscribed');
  String get proSubscribeSuccess => _translate('proSubscribeSuccess');
  String get proSubscribeFailed => _translate('proSubscribeFailed');
  String get proProductNotAvailable => _translate('proProductNotAvailable');
  String get proPriceRetry => _translate('proPriceRetry');
  String get proRequired => _translate('proRequired');
  String get proRestoreNone => _translate('proRestoreNone');
  String get proSubscribeNow => _translate('proSubscribeNow');
  String get proPerMonth => _translate('proPerMonth');
  String get proSubscriptionNote => _translate('proSubscriptionNote');
  String get debugMode => _translate('debugMode');
  String get debugModeSubtitle => _translate('debugModeSubtitle');
  String get proPrivacyPolicy => _translate('proPrivacyPolicy');
  String get proTermsOfUse => _translate('proTermsOfUse');
  String get deleteAccount => _translate('deleteAccount');
  String get deleteAccountSubtitle => _translate('deleteAccountSubtitle');
  String get deleteAccountConfirmTitle =>
      _translate('deleteAccountConfirmTitle');
  String get deleteAccountConfirmMessage =>
      _translate('deleteAccountConfirmMessage');
  String get deleteAccountButton => _translate('deleteAccountButton');
  String get deleteAccountSuccess => _translate('deleteAccountSuccess');
  String get deleteAccountFailed => _translate('deleteAccountFailed');

  // Sarah 2.0 companion getters
  String get sarahOnboardMeetTitle => _translate('sarahOnboardMeetTitle');
  String get sarahOnboardMeetBody => _translate('sarahOnboardMeetBody');
  String get sarahOnboardNicknameLabel =>
      _translate('sarahOnboardNicknameLabel');
  String get sarahOnboardNicknameHint => _translate('sarahOnboardNicknameHint');
  String get sarahOnboardNext => _translate('sarahOnboardNext');
  String get sarahOnboardStyleTitle => _translate('sarahOnboardStyleTitle');
  String get sarahOnboardStyleSubtitle =>
      _translate('sarahOnboardStyleSubtitle');
  String get sarahStyleWarmTitle => _translate('sarahStyleWarmTitle');
  String get sarahStyleWarmDesc => _translate('sarahStyleWarmDesc');
  String get sarahStyleRationalTitle => _translate('sarahStyleRationalTitle');
  String get sarahStyleRationalDesc => _translate('sarahStyleRationalDesc');
  String get sarahStyleBriefTitle => _translate('sarahStyleBriefTitle');
  String get sarahStyleBriefDesc => _translate('sarahStyleBriefDesc');
  String get sarahOnboardPreviewBtn => _translate('sarahOnboardPreviewBtn');
  String get sarahOnboardStartNow => _translate('sarahOnboardStartNow');
  String get sarahOnboardExampleTitle => _translate('sarahOnboardExampleTitle');
  String get sarahHomeQuoteHeader => _translate('sarahHomeQuoteHeader');
  String get sarahListeningPrompt => _translate('sarahListeningPrompt');
  String get sarahSaveOnlyButton => _translate('sarahSaveOnlyButton');
  String get sarahRespondButton => _translate('sarahRespondButton');
  String get sarahRespondDescription => _translate('sarahRespondDescription');
  String get sarahReadingTitle => _translate('sarahReadingTitle');
  String get sarahReadingSubtitle => _translate('sarahReadingSubtitle');
  String get sarahOriginalNoteTitle => _translate('sarahOriginalNoteTitle');
  String get sarahLayerComfortTitle => _translate('sarahLayerComfortTitle');
  String get sarahLayerNarrativeTitle => _translate('sarahLayerNarrativeTitle');
  String get sarahExpandNvcDetails => _translate('sarahExpandNvcDetails');
  String get sarahCollapseNvcDetails => _translate('sarahCollapseNvcDetails');
  String get sarahLegacyBannerText => _translate('sarahLegacyBannerText');
  String get sarahLegacyRereadAction => _translate('sarahLegacyRereadAction');
  String get sarahAskResponseTitle => _translate('sarahAskResponseTitle');
  String get sarahLayerPerspectivesTitle =>
      _translate('sarahLayerPerspectivesTitle');
  String get sarahLayerPerspectivesSubtitle =>
      _translate('sarahLayerPerspectivesSubtitle');
  String get sarahFollowUpAction => _translate('sarahFollowUpAction');
  String get sarahFollowUpHint => _translate('sarahFollowUpHint');
  String get sarahFollowUpSend => _translate('sarahFollowUpSend');
  String sarahFollowUpFreeQuota(int count) =>
      _translate('sarahFollowUpFreeQuota')
          .replaceAll('{count}', count.toString());
  String get sarahFollowUpRoundDone => _translate('sarahFollowUpRoundDone');
  String get sarahBreathingAction => _translate('sarahBreathingAction');
  String get sarahBreathingTitle => _translate('sarahBreathingTitle');
  String get sarahBreathingInhale => _translate('sarahBreathingInhale');
  String get sarahBreathingHold => _translate('sarahBreathingHold');
  String get sarahBreathingExhale => _translate('sarahBreathingExhale');
  String get sarahBreathingDone => _translate('sarahBreathingDone');
  String get sarahCrisisTitle => _translate('sarahCrisisTitle');
  String get sarahCrisisBody => _translate('sarahCrisisBody');
  String get sarahCrisisCallBtn => _translate('sarahCrisisCallBtn');
  String get sarahCrisisNumberHint => _translate('sarahCrisisNumberHint');
  String get sarahDeeperLoading => _translate('sarahDeeperLoading');
  String get sarahDailyNoteDayTitle => _translate('sarahDailyNoteDayTitle');
  String get sarahDailyNoteNightTitle => _translate('sarahDailyNoteNightTitle');
  String get sarahDailyNoteCollapsedPill =>
      _translate('sarahDailyNoteCollapsedPill');
  String get sarahDailyNoteSignature => _translate('sarahDailyNoteSignature');
  String get sarahMemoryTitle => _translate('sarahMemoryTitle');
  String get sarahMemorySubtitle => _translate('sarahMemorySubtitle');
  String get sarahMemoryStyleSection => _translate('sarahMemoryStyleSection');
  String get sarahMemoryPauseTitle => _translate('sarahMemoryPauseTitle');
  String get sarahMemoryPauseSubtitle => _translate('sarahMemoryPauseSubtitle');
  String get sarahMemoryCatCare => _translate('sarahMemoryCatCare');
  String get sarahMemoryCatTrigger => _translate('sarahMemoryCatTrigger');
  String get sarahMemoryCatSoothe => _translate('sarahMemoryCatSoothe');
  String get sarahMemoryEmpty => _translate('sarahMemoryEmpty');
  String get sarahMemoryForget => _translate('sarahMemoryForget');
  String get sarahMemoryEdit => _translate('sarahMemoryEdit');
  String get sarahMemoryAdd => _translate('sarahMemoryAdd');
  String get sarahMemoryClearAll => _translate('sarahMemoryClearAll');
  String get sarahMemoryClearConfirm => _translate('sarahMemoryClearConfirm');
  String get sarahAvoidSectionTitle => _translate('sarahAvoidSectionTitle');
  String get sarahAvoidSectionDesc => _translate('sarahAvoidSectionDesc');
  String get sarahAvoidAddHint => _translate('sarahAvoidAddHint');
  String get sarahAvoidAddBtn => _translate('sarahAvoidAddBtn');
  String get sarahLetterMemoryFooter => _translate('sarahLetterMemoryFooter');
  String get sarahPosterTabName => _translate('sarahPosterTabName');
  String get sarahPosterHideRawToggle => _translate('sarahPosterHideRawToggle');
  String get sarahPosterTitle => _translate('sarahPosterTitle');
  String get sarahProTitle => _translate('sarahProTitle');
  String get sarahProSubtitle => _translate('sarahProSubtitle');
  String get sarahProFeatureFollowUp => _translate('sarahProFeatureFollowUp');
  String get sarahProFeatureFollowUpDesc =>
      _translate('sarahProFeatureFollowUpDesc');

  // Methods with parameters

  String exportRecordsCount(int count) {
    if (locale.languageCode == 'ja') return '記録 $count件';
    if (locale.languageCode == 'ko') return '기록 $count개';
    if (locale.languageCode == 'en') return '$count records';
    return '共 $count 条记录';
  }

  String exportInsightsCount(int count) {
    if (locale.languageCode == 'ja') return 'レポート $count件';
    if (locale.languageCode == 'ko') return '보고서 $count개';
    if (locale.languageCode == 'en') return '$count reports';
    return '共 $count 份报告';
  }

  String exportPreviewRecords(int count) {
    if (locale.languageCode == 'ja') return '記録 $count件';
    if (locale.languageCode == 'ko') return '기록 $count개';
    if (locale.languageCode == 'en') return '$count records';
    return '$count 条记录';
  }

  String exportPreviewInsights(int count) {
    if (locale.languageCode == 'ja') return 'インサイト $count件';
    if (locale.languageCode == 'ko') return '인사이트 $count개';
    if (locale.languageCode == 'en') return '$count insights';
    return '$count 份洞察';
  }

  String exportDone(int records, int insights) {
    if (locale.languageCode == 'ja' || locale.languageCode == 'ko') {
      final items = [
        if (records > 0) exportPreviewRecords(records),
        if (insights > 0) exportPreviewInsights(insights)
      ].join(' · ');
      return locale.languageCode == 'ja' ? '$items を書き出しました' : '$items 내보내기 완료';
    }
    if (locale.languageCode == 'en') {
      final parts = <String>[];
      if (records > 0) parts.add('$records records');
      if (insights > 0) parts.add('$insights insights');
      return 'Exported ${parts.join(' and ')}';
    }
    final parts = <String>[];
    if (records > 0) parts.add('$records 条记录');
    if (insights > 0) parts.add('$insights 份洞察');
    return '已导出 ${parts.join(' + ')}';
  }

  String exportExporting(int percent) {
    if (locale.languageCode == 'ja') return '書き出し中… $percent%';
    if (locale.languageCode == 'ko') return '내보내는 중… $percent%';
    if (locale.languageCode == 'en') return 'Exporting... $percent%';
    return '导出中... $percent%';
  }

  String exportSavedLocal(String path) {
    if (locale.languageCode == 'ja') return '保存先：$path';
    if (locale.languageCode == 'ko') return '저장 위치: $path';
    if (locale.languageCode == 'en') return 'Saved to: $path';
    return '已保存到本地：$path';
  }

  String recordsCount(int count) {
    if (locale.languageCode == 'ja') return '記録 $count件 · タップして気分を変更';
    if (locale.languageCode == 'ko') return '기록 $count개 · 눌러서 기분 변경';
    if (locale.languageCode == 'en') {
      return '$count records · Tap to change mood';
    }
    return '共 $count 条记录 · 点击修改心情';
  }

  String minutesAgo(int count) {
    if (locale.languageCode == 'ja') return '$count分前';
    if (locale.languageCode == 'ko') return '$count분 전';
    if (locale.languageCode == 'en') {
      return '$count min ago';
    }
    return '$count分钟前';
  }

  String hoursAgo(int count) {
    if (locale.languageCode == 'ja') return '$count時間前';
    if (locale.languageCode == 'ko') return '$count시간 전';
    if (locale.languageCode == 'en') {
      return '$count hours ago';
    }
    return '$count小时前';
  }

  // 获取星期几的名称
  String getWeekday(int weekday) {
    final weekdays = [
      monday,
      tuesday,
      wednesday,
      thursday,
      friday,
      saturday,
      sunday,
    ];
    return weekdays[weekday - 1];
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return appLanguageNames.containsKey(locale.languageCode);
  }

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
