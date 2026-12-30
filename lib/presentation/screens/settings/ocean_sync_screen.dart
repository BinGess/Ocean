import 'package:mindflow/l10n/journal_copy.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/di/injection.dart';
import '../../../core/network/ocean_api_client.dart';
import '../../../core/services/ocean_account_input_validator.dart';
import '../../../core/services/ocean_account_service.dart';
import '../../../core/services/ocean_sync_service.dart';
import '../../../core/theme/app_typography.dart';

class OceanSyncScreen extends StatefulWidget {
  const OceanSyncScreen({super.key});

  @override
  State<OceanSyncScreen> createState() => _OceanSyncScreenState();
}

class _OceanSyncScreenState extends State<OceanSyncScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nicknameController = TextEditingController();

  late final OceanAccountService _accountService;
  late final OceanSyncService _syncService;
  late final OceanAccountDataRefreshService _refreshService;

  bool _loading = false;
  bool _signedIn = false;
  String? _email;
  String? _status;

  @override
  void initState() {
    super.initState();
    _accountService = getIt<OceanAccountService>();
    _syncService = getIt<OceanSyncService>();
    _refreshService = getIt<OceanAccountDataRefreshService>();
    _loadAccount();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _loadAccount() async {
    final signedIn = await _accountService.isSignedIn;
    final email = await _accountService.currentEmail;
    if (!mounted) return;
    setState(() {
      _signedIn = signedIn;
      _email = email;
      if (email != null) _emailController.text = email;
    });
  }

  Future<void> _run(String loadingText, Future<String> Function() task) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _status = loadingText;
    });
    try {
      final message = await task();
      await _loadAccount();
      if (!mounted) return;
      setState(() => _status = message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _status =
          JournalCopy.of(context).text("操作失败：{0}", [_formatError(error)]));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _register() async {
    final copy = JournalCopy.of(context);
    final validation = _validateCredentials();
    if (validation != null) {
      setState(() => _status = validation);
      return;
    }
    await _run(copy.text("正在注册、迁移本地数据并恢复服务端数据..."), () async {
      await _accountService.register(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        nickname: _nicknameController.text.trim(),
      );
      return copy.text("注册成功，本地数据已迁移到服务端。");
    });
  }

  Future<void> _login() async {
    final copy = JournalCopy.of(context);
    final validation = _validateCredentials();
    if (validation != null) {
      setState(() => _status = validation);
      return;
    }
    await _run(copy.text("正在登录、迁移本地数据并恢复服务端数据..."), () async {
      await _accountService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      return copy.text("登录成功，本地数据已迁移到服务端。");
    });
  }

  Future<void> _pushAllLocalData() async {
    final copy = JournalCopy.of(context);
    await _run(copy.text("正在上传本地数据..."), () async {
      final result = await _syncService.pushAllLocalData();
      return copy
          .text("上传完成：接受 {0} 项，忽略 {1} 项。", [result.accepted, result.ignored]);
    });
  }

  Future<void> _restoreSnapshot() async {
    final copy = JournalCopy.of(context);
    await _run(copy.text("正在从服务端恢复数据..."), () async {
      final result = await _syncService.restoreSnapshot();
      _refreshService.notifyChanged();
      return copy.text("恢复完成：写入 {0} 项，其中记录 {1} 条，日总结 {2} 条，报告 {3} 份。", [
        result.totalChanged,
        result.recordsChanged,
        result.dailySummariesChanged,
        result.insightReportsChanged
      ]);
    });
  }

  Future<void> _pullChanges() async {
    final copy = JournalCopy.of(context);
    await _run(copy.text("正在拉取增量变更..."), () async {
      final result = await _syncService.pullChanges();
      _refreshService.notifyChanged();
      return copy.text("拉取完成：更新 {0} 项，其中记录 {1} 条，日总结 {2} 条，报告 {3} 份。", [
        result.totalChanged,
        result.recordsChanged,
        result.dailySummariesChanged,
        result.insightReportsChanged
      ]);
    });
  }

  Future<void> _logout() async {
    final copy = JournalCopy.of(context);
    await _run(copy.text("正在退出登录..."), () async {
      await _accountService.logout();
      return copy.text("已退出登录。");
    });
  }

  String? _validateCredentials() {
    return OceanAccountInputValidator.validateEmailAndPassword(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  String _formatError(Object error) {
    if (error is OceanApiException) {
      return JournalCopy.of(context).text(error.displayMessage);
    }
    if (error is OceanAuthException) {
      return JournalCopy.of(context).text(error.message);
    }
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Text(JournalCopy.of(context).text("账号同步")),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageHorizontal,
          AppSpacing.pageTop,
          AppSpacing.pageHorizontal,
          AppSpacing.xxxl,
        ),
        children: [
          _buildAccountCard(),
          const SizedBox(height: 16),
          if (_signedIn) _buildSyncCard(),
          if (_status != null) ...[
            const SizedBox(height: 16),
            _buildStatusCard(_status!),
          ],
        ],
      ),
    );
  }

  Widget _buildAccountCard() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _signedIn
                ? JournalCopy.of(context).text("已登录：{0}",
                    [_email ?? JournalCopy.of(context).text('Ocean 账号')])
                : JournalCopy.of(context).text("登录 Ocean 账号"),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _Input(
            controller: _emailController,
            label: JournalCopy.of(context).text("邮箱"),
            keyboardType: TextInputType.emailAddress,
            enabled: !_loading,
          ),
          const SizedBox(height: 12),
          _Input(
            controller: _passwordController,
            label: JournalCopy.of(context).text("密码（至少 8 位）"),
            obscureText: true,
            enabled: !_loading,
          ),
          if (!_signedIn) ...[
            const SizedBox(height: 12),
            _Input(
              controller: _nicknameController,
              label: JournalCopy.of(context).text("昵称（注册时可选）"),
              enabled: !_loading,
            ),
          ],
          const SizedBox(height: 16),
          if (_signedIn)
            _PrimaryButton(
              label: JournalCopy.of(context).text("退出登录"),
              icon: Icons.logout,
              loading: _loading,
              onPressed: _logout,
            )
          else
            Row(
              children: [
                Expanded(
                  child: _PrimaryButton(
                    label: JournalCopy.of(context).text("登录"),
                    icon: Icons.login,
                    loading: _loading,
                    onPressed: _login,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SecondaryButton(
                    label: JournalCopy.of(context).text("注册"),
                    loading: _loading,
                    onPressed: _register,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSyncCard() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            JournalCopy.of(context).text("数据同步"),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _PrimaryButton(
            label: JournalCopy.of(context).text("上传本地数据"),
            icon: Icons.cloud_upload_outlined,
            loading: _loading,
            onPressed: _pushAllLocalData,
          ),
          const SizedBox(height: 10),
          _SecondaryButton(
            label: JournalCopy.of(context).text("从服务端恢复完整快照"),
            loading: _loading,
            onPressed: _restoreSnapshot,
          ),
          const SizedBox(height: 10),
          _SecondaryButton(
            label: JournalCopy.of(context).text("拉取增量变更"),
            loading: _loading,
            onPressed: _pullChanges,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(String status) {
    return _Card(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_loading)
            const CupertinoActivityIndicator()
          else
            const Icon(Icons.info_outline, color: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              status,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
        border: Border.all(color: AppColors.borderLight, width: 0.6),
      ),
      child: child,
    );
  }
}

class _Input extends StatelessWidget {
  const _Input({
    required this.controller,
    required this.label,
    this.obscureText = false,
    this.enabled = true,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final bool obscureText;
  final bool enabled;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      enabled: enabled,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.bgInput,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ElevatedButton.icon(
        onPressed: loading ? null : onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: loading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.borderLight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
