import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:hive/hive.dart';

class ReviewPromptService {
  ReviewPromptService(this.settings,
      {DateTime Function()? now,
      Future<bool> Function()? available,
      Future<void> Function()? request,
      this.delay = const Duration(milliseconds: 800)})
      : now = now ?? DateTime.now,
        available = available ?? InAppReview.instance.isAvailable,
        request = request ?? InAppReview.instance.requestReview;
  final Box settings;
  final DateTime Function() now;
  final Future<bool> Function() available;
  final Future<void> Function() request;
  final Duration delay;
  bool Function()? canPrompt;
  int paywalls = 0;
  int analyses = 0;
  bool _requesting = false;
  static const promptThreshold = 3;
  static const _nvc = 'review_nvc_completed_count',
      _nvcPrompted = 'review_nvc_prompted',
      _weekly = 'review_first_weekly_letter_read',
      _last = 'review_prompt_last_shown_at',
      _count = 'review_prompt_shown_count';
  int _number(String key) => settings.get(key, defaultValue: 0) as int;
  bool get _safe =>
      paywalls == 0 && analyses == 0 && (canPrompt?.call() ?? false);
  bool get _nvcPromptedAlready => settings.get(_nvcPrompted) == true;

  Future<void> savedNvc() async {
    final count = _number(_nvc) + 1;
    await settings.put(_nvc, count);
    if (count >= promptThreshold && !_nvcPromptedAlready) {
      await _attempt(markNvcPrompted: true);
    }
  }

  Future<void> readWeekly() async {
    if (settings.get(_weekly) == true) return;
    await settings.put(_weekly, true);
    await _attempt();
  }

  Future<void> _attempt({bool markNvcPrompted = false}) async {
    if (_requesting || !_safe || _number(_count) >= 3) return;
    if (markNvcPrompted && _nvcPromptedAlready) return;
    final last = DateTime.tryParse(settings.get(_last) as String? ?? '');
    if (!markNvcPrompted &&
        last != null &&
        now().difference(last) < const Duration(days: 90)) {
      return;
    }
    _requesting = true;
    try {
      await Future<void>.delayed(delay);
      if (!_safe || !await available() || !_safe) return;
      await request();
      await settings.putAll({
        _last: now().toUtc().toIso8601String(),
        _count: _number(_count) + 1,
        if (markNvcPrompted) _nvcPrompted: true,
      });
    } catch (_) {
      debugPrint('System review unavailable');
    } finally {
      _requesting = false;
    }
  }
}
