import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:flutter/material.dart';
import 'package:mindflow/l10n/journal_copy.dart';
import '../../domain/entities/record.dart';
import '../../core/theme/app_typography.dart';
import '../../l10n/app_localizations.dart';
import 'record_date_time_picker.dart';

/// 处理选择的结果，包含模式和用户可能编辑过的转写文本
class ProcessingResult {
  final ProcessingMode mode;
  final String transcription;
  final DateTime selectedDateTime;

  const ProcessingResult({
    required this.mode,
    required this.transcription,
    required this.selectedDateTime,
  });
}

class ProcessingChoiceModal extends StatefulWidget {
  final String transcription;
  final String? transcriptionErrorMessage;
  final Function(ProcessingResult) onSelect;
  final VoidCallback? onCancel;
  final VoidCallback? onNVCInsight;

  /// 录音结束时刻（由调用方捕获）。不传则退化为 Modal 打开时的 DateTime.now()。
  final DateTime? initialDateTime;

  const ProcessingChoiceModal({
    super.key,
    required this.transcription,
    this.transcriptionErrorMessage,
    required this.onSelect,
    this.onCancel,
    this.onNVCInsight,
    this.initialDateTime,
  });

  @override
  State<ProcessingChoiceModal> createState() => _ProcessingChoiceModalState();
}

class _ProcessingChoiceModalState extends State<ProcessingChoiceModal> {
  static const _transcribingPlaceholder = '正在转写中...';

  late TextEditingController _textController;
  late DateTime _selectedDateTime;
  // 标记用户是否手动编辑过文本
  bool _userEdited = false;

  @override
  void initState() {
    super.initState();
    final isPlaceholder = widget.transcription.isEmpty ||
        widget.transcription == _transcribingPlaceholder;
    _textController = TextEditingController(
      text: isPlaceholder ? '' : widget.transcription,
    );
    // 优先使用调用方传入的录音结束时刻；不传则退化为当前时间
    _selectedDateTime = widget.initialDateTime ?? DateTime.now();
  }

  @override
  void didUpdateWidget(ProcessingChoiceModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 如果用户还没有手动编辑，且外部传入了新的转写文本，则更新
    if (!_userEdited && widget.transcription != oldWidget.transcription) {
      final isPlaceholder = widget.transcription.isEmpty ||
          widget.transcription == _transcribingPlaceholder;
      if (!isPlaceholder) {
        _textController.text = widget.transcription;
      }
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _selectMode(ProcessingMode mode) {
    final editedText = _textController.text.trim();
    final fallbackText = widget.transcription.trim();
    final hasFallbackText =
        fallbackText.isNotEmpty && fallbackText != _transcribingPlaceholder;
    final l10n = AppLocalizations.of(context) ??
        AppLocalizations(Localizations.localeOf(context));
    if (editedText.isEmpty && !hasFallbackText) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            JournalCopy.of(context).text(widget.transcriptionErrorMessage ??
                l10n.processingManualInputRequired),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    widget.onSelect(ProcessingResult(
      mode: mode,
      transcription: editedText.isNotEmpty ? editedText : fallbackText,
      selectedDateTime: _selectedDateTime,
    ));
  }

  Future<void> _pickRecordDateTime() async {
    final pickedDateTime = await showRecordDateTimePicker(
      context: context,
      initialDateTime: _selectedDateTime,
    );

    if (pickedDateTime == null || !mounted) {
      return;
    }

    setState(() {
      _selectedDateTime = pickedDateTime;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        AppLocalizations(Localizations.localeOf(context));
    final hasTranscriptionError =
        widget.transcriptionErrorMessage?.trim().isNotEmpty == true;
    final isPlaceholder = !hasTranscriptionError &&
        (widget.transcription.isEmpty ||
            widget.transcription == _transcribingPlaceholder);

    return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
            child: Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 标题栏
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.processingRecordingCompleted,
                            style: AppTypography.modalTitle,
                          ),
                          IconButton(
                              onPressed: widget.onCancel,
                              tooltip: MaterialLocalizations.of(context)
                                  .closeButtonTooltip,
                              icon: const Icon(Icons.close_rounded,
                                  color: AppColors.primary)),
                        ],
                      ),

                      const SizedBox(height: 20),

                      if (hasTranscriptionError) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.dangerSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.dangerBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: AppColors.danger,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  JournalCopy.of(context)
                                      .text(widget.transcriptionErrorMessage!),
                                  style: AppTypography.modalCaption.copyWith(
                                    color: AppColors.dangerDeep,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // 转写文本 - 可编辑
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.bgCardSecondary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        constraints:
                            const BoxConstraints(minHeight: 60, maxHeight: 120),
                        child: isPlaceholder && !_userEdited
                            ? Center(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                          AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      l10n.processingTranscribing,
                                      style: AppTypography.modalBody.copyWith(
                                        color: AppColors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : TextField(
                                controller: _textController,
                                maxLines: null,
                                style: AppTypography.modalBody.copyWith(
                                  color: AppColors.textSecondary,
                                  height: 1.5,
                                ),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  hintText: hasTranscriptionError
                                      ? l10n.processingTranscriptionFailedHint
                                      : l10n.processingEditTranscriptionHint,
                                  hintStyle: AppTypography.modalBody,
                                ),
                                onChanged: (_) {
                                  if (!_userEdited) {
                                    setState(() => _userEdited = true);
                                  }
                                },
                              ),
                      ),

                      const SizedBox(height: 16),

                      GestureDetector(
                        onTap: _pickRecordDateTime,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.bgCardSecondary,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.borderLight,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: AppColors.accentWarm,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.calendar_month_rounded,
                                  size: 17,
                                  color: AppColors.accent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.recordSaveDate,
                                      style: AppTypography.modalCaption,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      formatRecordDateTime(
                                        _selectedDateTime,
                                        languageCode:
                                            Localizations.localeOf(context)
                                                .languageCode,
                                      ),
                                      style: AppTypography.modalBody.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.expand_more_rounded,
                                size: 20,
                                color: AppColors.textTertiary,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      RecordActions(
                          onSave: () => _selectMode(ProcessingMode.onlyRecord),
                          onAnalyze: widget.onNVCInsight ??
                              () => _selectMode(ProcessingMode.withNVC)),
                      const SizedBox(height: 12),
                    ]))));
  }
}
