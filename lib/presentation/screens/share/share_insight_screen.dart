/// 分享洞察海报页面
/// 支持三种风格切换和分享功能
library;

import 'package:mindflow/l10n/journal_copy.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/theme/app_colors.dart';
import 'package:share_plus/share_plus.dart';
import 'package:screenshot/screenshot.dart';
import '../../../domain/entities/insight_report.dart';
import '../../widgets/share_poster/insight_poster.dart';
import '../../widgets/share_poster/insight_aura_poster.dart';
import '../../widgets/share_poster/insight_editorial_poster.dart';
import '../../widgets/share_poster/insight_swiss_poster.dart';
import '../../widgets/share_poster/insight_glass_poster.dart';

/// 洞察海报风格
enum InsightPosterStyle {
  /// 光晕渐变风格
  aura,

  /// 杂志风格
  editorial,

  /// 卡片风格（原始）
  card,

  /// 瑞士极简风格
  swiss,

  /// 玻璃拟态风格
  glass,
}

class ShareInsightScreen extends StatefulWidget {
  final InsightReport report;

  const ShareInsightScreen({
    super.key,
    required this.report,
  });

  /// 静态方法：打开分享洞察页面
  static Future<void> show({
    required BuildContext context,
    required InsightReport report,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ShareInsightScreen(report: report),
      ),
    );
  }

  @override
  State<ShareInsightScreen> createState() => _ShareInsightScreenState();
}

class _ShareInsightScreenState extends State<ShareInsightScreen> {
  final ScreenshotController _screenshotController = ScreenshotController();

  InsightPosterStyle _currentStyle = InsightPosterStyle.aura;
  bool _isDarkMode = false;
  bool _isSharing = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          _isDarkMode ? const Color(0xFF0A0A0A) : AppColors.bgPrimary,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.close,
            color: _isDarkMode ? Colors.white70 : AppColors.primaryDark,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          JournalCopy.of(context).text("分享洞察"),
          style: TextStyle(
            color: _isDarkMode ? Colors.white : AppColors.warmInk,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              _isDarkMode ? Icons.light_mode : Icons.dark_mode,
              color: _isDarkMode ? Colors.white70 : AppColors.textTertiary,
            ),
            onPressed: () {
              setState(() {
                _isDarkMode = !_isDarkMode;
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 海报预览区域
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Screenshot(
                      controller: _screenshotController,
                      child:
                          MediaQuery.withNoTextScaling(child: _buildPoster()),
                    )),
              ),
            ),
          ),

          // 底部控制区域
          _buildBottomControls(),
        ],
      ),
    );
  }

  Widget _buildPoster() {
    switch (_currentStyle) {
      case InsightPosterStyle.aura:
        return InsightAuraPoster(
          report: widget.report,
          isDarkMode: _isDarkMode,
        );
      case InsightPosterStyle.editorial:
        return InsightEditorialPoster(
          report: widget.report,
          isDarkMode: _isDarkMode,
        );
      case InsightPosterStyle.card:
        return InsightPoster(
          report: widget.report,
          isDarkMode: _isDarkMode,
        );
      case InsightPosterStyle.swiss:
        return InsightSwissPoster(
          report: widget.report,
          isDarkMode: _isDarkMode,
        );
      case InsightPosterStyle.glass:
        return InsightGlassPoster(
          report: widget.report,
          isDarkMode: _isDarkMode,
        );
    }
  }

  Widget _buildBottomControls() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1A1A1A) : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 风格选择器
            _buildStyleSelector(),

            const SizedBox(height: 20),

            LayoutBuilder(builder: (context, box) {
              final save = _buildActionButton(
                  icon: Icons.save_alt,
                  label: JournalCopy.of(context).text("保存图片"),
                  onTap: _saveToGallery,
                  isPrimary: false);
              final share = _buildActionButton(
                  icon: Icons.share,
                  label: JournalCopy.of(context).text("分享"),
                  onTap: _shareImage,
                  isPrimary: true);
              if (box.maxWidth <
                  MediaQuery.textScalerOf(context).scale(15) * 17) {
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [save, const SizedBox(height: 8), share]);
              }
              return Row(children: [
                Expanded(child: save),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: share)
              ]);
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildStyleSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildStyleOption(
            style: InsightPosterStyle.aura,
            label: JournalCopy.of(context).text("光晕"),
            icon: Icons.blur_on,
          ),
          const SizedBox(width: 16),
          _buildStyleOption(
            style: InsightPosterStyle.editorial,
            label: JournalCopy.of(context).text("杂志"),
            icon: Icons.article,
          ),
          const SizedBox(width: 16),
          _buildStyleOption(
            style: InsightPosterStyle.card,
            label: JournalCopy.of(context).text("卡片"),
            icon: Icons.dashboard,
          ),
          const SizedBox(width: 16),
          _buildStyleOption(
            style: InsightPosterStyle.swiss,
            label: JournalCopy.of(context).text("瑞士"),
            icon: Icons.grid_on,
          ),
          const SizedBox(width: 16),
          _buildStyleOption(
            style: InsightPosterStyle.glass,
            label: JournalCopy.of(context).text("玻璃"),
            icon: Icons.blur_circular,
          ),
        ],
      ),
    );
  }

  Widget _buildStyleOption({
    required InsightPosterStyle style,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _currentStyle == style;
    final primaryColor = _isDarkMode ? Colors.white : const Color(0xFF48697A);
    final secondaryColor =
        _isDarkMode ? Colors.white70 : const Color(0xFF626A70);

    return GestureDetector(
      onTap: () {
        setState(() {
          _currentStyle = style;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? (_isDarkMode ? Colors.white12 : const Color(0xFFE6EEF2))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? primaryColor : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected ? primaryColor : secondaryColor,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? primaryColor : secondaryColor,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isPrimary,
  }) {
    const primaryColor = Color(0xFF48697A);

    return GestureDetector(
      onTap: _isSharing ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isPrimary
              ? primaryColor
              : (_isDarkMode ? Colors.white12 : const Color(0xFFF5F5F5)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_isSharing && isPrimary)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            else
              Icon(
                icon,
                size: 18,
                color: isPrimary
                    ? Colors.white
                    : (_isDarkMode ? Colors.white70 : primaryColor),
              ),
            const SizedBox(width: 8),
            Text(
              _isSharing && isPrimary
                  ? JournalCopy.of(context).text("处理中...")
                  : label,
              style: TextStyle(
                fontSize: 15,
                color: isPrimary
                    ? Colors.white
                    : (_isDarkMode ? Colors.white70 : primaryColor),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveToGallery() async {
    final copy = JournalCopy.of(context);
    setState(() {
      _isSharing = true;
    });

    try {
      final Uint8List? imageBytes = await _screenshotController.capture(
        pixelRatio: 3.0,
      );

      if (imageBytes == null) {
        _showError(copy.text("生成图片失败"));
        return;
      }

      final directory = await getApplicationDocumentsDirectory();
      final fileName =
          copy.text("瞬记洞察_{0}.png", [DateTime.now().millisecondsSinceEpoch]);
      final filePath = '${directory.path}/$fileName';
      final file = File(filePath);
      await file.writeAsBytes(imageBytes);

      // 获取分享位置（iOS需要）
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final sharePosition =
          box != null ? box.localToGlobal(Offset.zero) & box.size : null;

      await Share.shareXFiles(
        [XFile(filePath)],
        text: copy.text("保存到相册"),
        sharePositionOrigin: sharePosition,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(copy.text("图片已准备好")),
              ],
            ),
            backgroundColor: AppColors.textSecondary,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      _showError(copy.text("保存失败: {0}", [e]));
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  Future<void> _shareImage() async {
    final copy = JournalCopy.of(context);
    setState(() {
      _isSharing = true;
    });

    try {
      final Uint8List? imageBytes = await _screenshotController.capture(
        pixelRatio: 3.0,
      );

      if (imageBytes == null) {
        _showError(copy.text("生成图片失败"));
        return;
      }

      final directory = await getTemporaryDirectory();
      final fileName =
          copy.text("瞬记洞察_{0}.png", [DateTime.now().millisecondsSinceEpoch]);
      final filePath = '${directory.path}/$fileName';
      final file = File(filePath);
      await file.writeAsBytes(imageBytes);

      // 获取分享位置（iOS需要）
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final sharePosition =
          box != null ? box.localToGlobal(Offset.zero) & box.size : null;

      await Share.shareXFiles(
        [XFile(filePath)],
        subject: copy.text("瞬记周洞察 - 看见情绪的纹理"),
        sharePositionOrigin: sharePosition,
      );
    } catch (e) {
      _showError(copy.text("分享失败: {0}", [e]));
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Flexible(child: Text(message)),
            ],
          ),
          backgroundColor: const Color(0xFFEF4444),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
}
