import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    super.application(application, didFinishLaunchingWithOptions: launchOptions)

    // ── 推送通知权限 ────────────────────────────────────────────────────────
    UNUserNotificationCenter.current().delegate = self
    PushNotificationChannel.registerIfAuthorized()

    // 冷启动（App 未运行时点击通知）
    if let notification = launchOptions?[.remoteNotification] as? [String: Any] {
      PushNotificationChannel.sendNotificationTap(notification)
    }

    return true
  }

  // APNs 成功注册后回调：将 Token 发送给 Flutter
  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
    PushNotificationChannel.sendToken(tokenString)
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    print("APNs registration failed: \(error)")
  }

  // UNUserNotificationCenterDelegate：前台收到通知时显示横幅
  // .banner 是 iOS 14+；iOS 13 及以下用 .alert（效果相同，名称不同）
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions)
      -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .badge, .sound])
    } else {
      completionHandler([.alert, .badge, .sound])
    }
  }

  // UNUserNotificationCenterDelegate：用户点击通知（前台/后台均会回调）
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let userInfo = response.notification.request.content.userInfo
    if let payload = userInfo as? [String: Any] {
      PushNotificationChannel.sendNotificationTap(payload)
    }
    completionHandler()
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}

@objc class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    if let response = connectionOptions.notificationResponse,
       let payload = response.notification.request.content.userInfo as? [String: Any] {
      PushNotificationChannel.sendNotificationTap(payload)
    }
    handle(connectionOptions.urlContexts)

    if let controller = window?.rootViewController as? FlutterViewController {
      ICloudSyncChannel.configure(messenger: controller.binaryMessenger)
      PushNotificationChannel.configure(messenger: controller.binaryMessenger)
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    if !handle(URLContexts) { super.scene(scene, openURLContexts: URLContexts) }
  }

  @discardableResult
  private func handle(_ urls: Set<UIOpenURLContext>) -> Bool {
    guard urls.contains(where: { $0.url.absoluteString == "shunji://record/voice" }) else {
      return false
    }
    PushNotificationChannel.sendNotificationTap(["type": "voice_widget"])
    return true
  }
}

// MARK: - ICloud Sync Channel

private enum ICloudSyncChannel {
  private static let channelName = "mindflow/icloud_sync"
  private static let containerIdentifier = "iCloud.com.mindflow.app.mindflow"

  static func configure(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "getICloudContainerPath":
        result(resolveICloudContainerPath())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func resolveICloudContainerPath() -> String? {
    guard
      let containerURL = FileManager.default.url(
        forUbiquityContainerIdentifier: containerIdentifier
      )
    else {
      return nil
    }

    let documentsURL = containerURL.appendingPathComponent("Documents", isDirectory: true)
    do {
      try FileManager.default.createDirectory(
        at: documentsURL,
        withIntermediateDirectories: true
      )
      return documentsURL.path
    } catch {
      return nil
    }
  }
}

// MARK: - Push Notification Channel

/// 原生 ↔ Flutter 推送通知桥
///
/// - Flutter → 原生：`getDeviceToken` → 返回当前已持有的 APNs Token（可为 nil）
/// - 原生 → Flutter：`onDeviceToken(token)`   — APNs Token 更新
///                    `onNotificationTap(payload)` — 用户点击通知
enum PushNotificationChannel {
  private static let channelName = "mindflow/push_notifications"

  /// 最近一次收到的 APNs Token（十六进制字符串）
  private static var latestToken: String?
  /// Flutter 引擎就绪前收到的点击事件，在配置时补发
  private static var pendingTapPayload: [String: Any]?
  private static var channel: FlutterMethodChannel?
  private static var ready = false
  private static let reminderID = "daily_record_reminder"

  static func registerIfAuthorized() {
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      if settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional {
        DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
      }
    }
  }

  private static func schedule(_ args: [String: Any], result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    guard args["enabled"] as? Bool == true else {
      center.removePendingNotificationRequests(withIdentifiers: [reminderID])
      result(true)
      return
    }
    guard let hour = args["hour"] as? Int, let minute = args["minute"] as? Int,
          (0...23).contains(hour), (0...59).contains(minute),
          let body = args["body"] as? String else { result(false); return }
    let content = UNMutableNotificationContent()
    content.title = "Sarah"
    content.body = body
    content.sound = .default
    content.userInfo = ["type": reminderID]
    let trigger = UNCalendarNotificationTrigger(
      dateMatching: DateComponents(hour: hour, minute: minute), repeats: true)
    center.add(UNNotificationRequest(identifier: reminderID, content: content, trigger: trigger)) { error in
      DispatchQueue.main.async { result(error == nil) }
    }
  }

  static func configure(messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel = ch

    ch.setMethodCallHandler { call, result in
      switch call.method {
      case "ready":
        ready = true
        result(pendingTapPayload)
        pendingTapPayload = nil
      case "getDeviceToken", "notificationsEnabled":
        UNUserNotificationCenter.current().getNotificationSettings { settings in
          let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
          DispatchQueue.main.async {
            if call.method == "notificationsEnabled" { result(allowed) }
            else { result(allowed ? latestToken : nil) }
          }
        }
      case "authorize":
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
          DispatchQueue.main.async {
            if granted { UIApplication.shared.registerForRemoteNotifications() }
            result(granted)
          }
        }
      case "schedule":
        schedule(call.arguments as? [String: Any] ?? [:], result: result)
      case "clearBadge":
        DispatchQueue.main.async {
          UIApplication.shared.applicationIconBadgeNumber = 0
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }


  }

  /// APNs 注册成功后调用，将 Token 同步给 Flutter
  static func sendToken(_ token: String) {
    latestToken = token
    channel?.invokeMethod("onDeviceToken", arguments: token)
  }

  /// 用户点击通知后调用，将 payload 同步给 Flutter
  static func sendNotificationTap(_ payload: [String: Any]) {
    guard ready, let ch = channel else {
      // Flutter 引擎尚未就绪（冷启动场景），暂存到 Dart 主动拉取
      pendingTapPayload = payload
      return
    }
    ch.invokeMethod("onNotificationTap", arguments: payload)
  }
}
