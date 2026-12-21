import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/services/ocean_account_service.dart';
import '../../l10n/app_localizations.dart';

/// 属于主导航页面，登录页、应用锁以及其他页面不会继承这条提示。
class SessionExpiryPrompt extends StatelessWidget {
  const SessionExpiryPrompt(
      {super.key, required this.account, required this.onSignIn});
  final OceanAccountDataRefreshService account;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: account.expiryNotice,
        builder: (_, state, __) => state == SessionExpiryNotice.pending
            ? _Notice(
                onDismiss: account.dismissExpiryNotice, onSignIn: onSignIn)
            : const SizedBox.shrink(),
      );
}

class _Notice extends StatefulWidget {
  const _Notice({required this.onDismiss, required this.onSignIn});
  final VoidCallback onDismiss;
  final VoidCallback onSignIn;

  @override
  State<_Notice> createState() => _NoticeState();
}

class _NoticeState extends State<_Notice> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 5), widget.onDismiss);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bar = theme.snackBarTheme;
    final strings = AppLocalizations.resolve(context);
    return SafeArea(
        top: false,
        bottom: false,
        child: Padding(
            padding: bar.insetPadding ?? const EdgeInsets.all(16),
            child: Material(
              color: bar.backgroundColor ?? theme.colorScheme.inverseSurface,
              elevation: bar.elevation ?? 3,
              shape: bar.shape,
              child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
                  child: Row(children: [
                    Expanded(
                        child: Semantics(
                            liveRegion: true,
                            child: Text(strings.sessionExpiredMessage,
                                style: bar.contentTextStyle ??
                                    TextStyle(
                                        color: theme
                                            .colorScheme.onInverseSurface)))),
                    TextButton(
                        onPressed: () {
                          widget.onDismiss();
                          widget.onSignIn();
                        },
                        style: TextButton.styleFrom(
                            foregroundColor: bar.actionTextColor ??
                                theme.colorScheme.inversePrimary),
                        child: Text(strings.signInAgain)),
                  ])),
            )));
  }
}
