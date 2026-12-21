import '../../data/datasources/local/hive_database.dart';
import '../../domain/repositories/audio_repository.dart';

/// 麦克风权限状态。
///
/// record 插件的 `hasPermission()` 在 iOS 上会调用
/// `AVCaptureDevice.requestAccess`，未确认时每次调用都会弹系统权限框。
/// 这里把「已授权」持久化，确认过一次后不再触达原生权限 API，
/// 只有权限被系统撤销、录音启动失败时才重新询问。
class MicrophonePermissionService {
  MicrophonePermissionService({
    required HiveDatabase database,
    required AudioRepository repository,
  })  : _database = database,
        _repository = repository;

  static const storageKey = 'microphone_permission_granted';

  final HiveDatabase _database;
  final AudioRepository _repository;

  bool? _granted;

  bool get isGranted =>
      _granted ??= _database.settingsBox.get(storageKey) == true;

  /// 已授权时直接返回，不触发系统弹窗。
  Future<bool> ensureGranted() async {
    if (isGranted) return true;
    bool granted;
    try {
      granted = await _repository.checkPermission();
    } catch (_) {
      return false;
    }
    if (granted) await markGranted();
    return granted;
  }

  Future<void> markGranted() async {
    _granted = true;
    await _database.settingsBox.put(storageKey, true);
  }

  /// 录音启动失败时调用：下次录音需要重新确认权限。
  Future<void> forget() async {
    _granted = false;
    await _database.settingsBox.delete(storageKey);
  }
}
