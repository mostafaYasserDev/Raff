import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/features/library/services/cover_color_extractor.dart';
import 'package:raff/features/ocr/presentation/widgets/ocr_download_card.dart';
import 'package:raff/features/ocr/services/waraqa_model_manager.dart';
import 'package:raff/features/ocr/services/waraqa_ocr_service.dart';
import 'package:raff/features/quotes/models/quote_card_theme.dart';
import 'package:raff/features/quotes/presentation/widgets/quote_card_widget.dart';
import 'package:raff/features/quotes/services/quote_clip_service.dart';
import 'package:share_plus/share_plus.dart';

/// Interactive studio for crafting and exporting PNG Quote Cards (3x DPI)
/// for both Text/OCR quotes and scanned non-OCR PDF Paper Clips.
/// Defaults to `QuoteCardMode.clip` whenever page coordinates exist.
class QuoteCardStudioScreen extends ConsumerStatefulWidget {
  const QuoteCardStudioScreen({
    super.key,
    required this.quoteText,
    required this.bookTitle,
    this.author,
    this.pageNumber,
    this.filePath,
    this.coverPath,
    this.normRects = const [],
    this.highlightColorHex = '#F2D06B',
  });

  final String quoteText;
  final String bookTitle;
  final String? author;
  final int? pageNumber;
  final String? filePath;
  final String? coverPath;
  final List<Rect> normRects;
  final String highlightColorHex;

  @override
  ConsumerState<QuoteCardStudioScreen> createState() =>
      _QuoteCardStudioScreenState();
}

class _QuoteCardStudioScreenState extends ConsumerState<QuoteCardStudioScreen> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  late QuoteCardMode _mode;
  QuoteCardThemeId _themeId = QuoteCardThemeId.paper;
  QuoteCardAspect _aspect = QuoteCardAspect.auto;
  bool _useSwash = true;
  bool _showPageNumber = true;
  bool _showHighlight = true;
  bool _blurOutside = false;

  late String _quoteText;
  late String _bookTitle;
  late String _author;

  Uint8List? _clipBytes;
  List<Rect> _clipRelativeRects = const [];
  bool _loadingClip = false;
  bool _runningOcr = false;
  bool _showOptionsTray = false;
  bool _exporting = false;
  Color? _coverHue;

  bool get _canClip =>
      widget.filePath != null &&
      widget.pageNumber != null &&
      widget.normRects.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _quoteText = widget.quoteText;
    _bookTitle = widget.bookTitle;
    _author = widget.author ?? '';
    // Default to Paper Clip whenever page coordinates are available!
    _mode = _canClip ? QuoteCardMode.clip : QuoteCardMode.text;
    if (_canClip) _loadClip();
    _loadCoverHue();
  }

  Future<void> _loadClip() async {
    setState(() => _loadingClip = true);
    final union = QuoteClipService.computeUnionClipRect(widget.normRects);
    final relativeRects = union == null
        ? const <Rect>[]
        : QuoteClipService.mapRectsToClipSpace(widget.normRects, union);
    final png = await QuoteClipService.renderQuoteClipPng(
      filePath: widget.filePath!,
      pageNumber: widget.pageNumber!,
      normRects: widget.normRects,
    );
    if (!mounted) return;
    setState(() {
      _clipBytes = png;
      _clipRelativeRects = relativeRects;
      _loadingClip = false;
      if (png == null && _quoteText.trim().isNotEmpty) {
        _mode = QuoteCardMode.text;
      }
    });
  }

  Future<void> _loadCoverHue() async {
    final path = widget.coverPath;
    if (path == null || path.isEmpty) return;
    final extractor = ref.read(coverColorExtractorProvider);
    final cached = extractor.getCached(path);
    if (cached != null) {
      if (mounted) setState(() => _coverHue = cached);
      return;
    }
    final color = await extractor.extract(path);
    if (mounted && color != null) setState(() => _coverHue = color);
  }

  Future<Uint8List?> _captureCardPng() async {
    final boundary =
        _cardBoundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  Future<void> _shareCard() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _captureCardPng();
      if (bytes == null) return;
      final tmp = await getTemporaryDirectory();
      final outPath = p.join(
        tmp.path,
        'raff_quote_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await File(outPath).writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(outPath, mimeType: 'image/png')],
          text: _bookTitle,
        ),
      );
    } catch (e) {
      if (mounted) appSnack(context, '$e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _saveCard() async {
    if (_exporting) return;
    final s = AppStrings.of(context);
    setState(() => _exporting = true);
    try {
      final bytes = await _captureCardPng();
      if (bytes == null) return;
      final saved = await FilePicker.saveFile(
        dialogTitle: s.isArabic ? 'حفظ بطاقة الاقتباس' : 'Save quote card',
        fileName: 'raff_quote_${DateTime.now().millisecondsSinceEpoch}.png',
        bytes: bytes,
      );
      if (saved != null && mounted) {
        appSnack(
          context,
          s.isArabic ? 'تم حفظ بطاقة الاقتباس بنجاح' : 'Quote card saved',
        );
      }
    } catch (e) {
      if (mounted) appSnack(context, '$e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _runOfflineOcr({bool highlightedOnly = true}) async {
    if (_runningOcr || _clipBytes == null) return;
    final s = AppStrings.of(context);
    // Await disk check so an already-downloaded model NEVER shows the download
    // sheet on the first tap!
    final resolvedPath = await ref
        .read(ocrModelManagerProvider.notifier)
        .ensureInstalledPath();
    if (!mounted) return;

    if (resolvedPath == null) {
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetCtx) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.isArabic
                    ? 'تنزيل محرّك القراءة العربية (ورقة)'
                    : 'Download Arabic OCR engine (Waraqa)',
                style: Theme.of(sheetCtx).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              OcrDownloadCard(
                onReady: () {
                  if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                  _runOfflineOcr(highlightedOnly: highlightedOnly);
                },
              ),
            ],
          ),
        ),
      );
      return;
    }

    setState(() => _runningOcr = true);
    try {
      final result = await ref
          .read(waraqaOcrServiceProvider)
          .recognizeClipPng(
            pngBytes: _clipBytes!,
            modelPath: resolvedPath,
            highlightRects: highlightedOnly ? _clipRelativeRects : null,
          );
      if (!mounted) return;
      if (result.text.trim().isEmpty) {
        appSnack(
          context,
          s.isArabic
              ? 'تعذّر قراءة النص من هذه القصاصة'
              : 'Could not read text from this clip',
          isError: true,
        );
        return;
      }

      final ctrl = TextEditingController(text: result.text);
      final confPct = (result.confidence * 100).round();
      final sec = (result.durationMs / 1000).toStringAsFixed(1);
      final dialogResult = await showDialog<String>(
        context: context,
        builder: (dctx) => AlertDialog(
          title: Text(
            s.isArabic ? 'النص المستخرج (قابل للتعديل)' : 'Extracted text',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.isArabic
                    ? 'الدقّة التقريبية: $confPct% • الزمن: $sec ث'
                    : 'Confidence: $confPct% • ${sec}s',
                style: Theme.of(dctx).textTheme.labelSmall?.copyWith(
                  color: Theme.of(dctx).colorScheme.onSurfaceVariant,
                ),
              ),
              if (highlightedOnly && _clipRelativeRects.isNotEmpty) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(dctx, 'full'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.crop_free_rounded, size: 15),
                    label: Text(
                      s.isArabic ? 'قراءة القصاصة كاملة' : 'Read full clip',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                maxLines: 6,
                textDirection: TextDirection.rtl,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dctx, 'cancel'),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dctx, 'accept'),
              child: Text(
                s.isArabic ? 'تحويل إلى بطاقة نصّية' : 'Use as text card',
              ),
            ),
          ],
        ),
      );
      final acceptedText = ctrl.text.trim();
      ctrl.dispose();
      if (dialogResult == 'full' && mounted) {
        setState(() => _runningOcr = false);
        await _runOfflineOcr(highlightedOnly: false);
        return;
      }
      if (dialogResult == 'accept' && mounted) {
        setState(() {
          _quoteText = acceptedText;
          _mode = QuoteCardMode.text;
        });
      }
    } catch (e) {
      if (mounted) appSnack(context, '$e', isError: true);
    } finally {
      if (mounted) setState(() => _runningOcr = false);
    }
  }

  Future<void> _editMeta() async {
    final s = AppStrings.of(context);
    final quoteCtrl = TextEditingController(text: _quoteText);
    final authorCtrl = TextEditingController(text: _author);
    final titleCtrl = TextEditingController(text: _bookTitle);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.isArabic ? 'تعديل بيانات البطاقة' : 'Edit card details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: quoteCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: s.isArabic ? 'نص الاقتباس' : 'Quote text',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: s.isArabic ? 'اسم الكتاب' : 'Book title',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: authorCtrl,
                decoration: InputDecoration(
                  labelText: s.isArabic ? 'المؤلف' : 'Author',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.save),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() {
        _quoteText = quoteCtrl.text;
        _bookTitle = titleCtrl.text.trim().isEmpty
            ? widget.bookTitle
            : titleCtrl.text.trim();
        _author = authorCtrl.text.trim();
      });
    }
    quoteCtrl.dispose();
    authorCtrl.dispose();
    titleCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final spec = QuoteCardThemeSpec.resolve(_themeId, coverHue: _coverHue);
    // Warm OCR model state immediately when studio opens.
    ref.watch(ocrModelManagerProvider);

    final themeLabels = [
      (QuoteCardThemeId.paper, s.modeLight, const Color(0xFFF6F1E7)),
      (QuoteCardThemeId.sepia, s.modeSepia, const Color(0xFFECDDC0)),
      (QuoteCardThemeId.inkNight, s.accentInk, const Color(0xFF192C42)),
      (QuoteCardThemeId.charcoal, s.modeDark, const Color(0xFF1B1917)),
      (
        QuoteCardThemeId.coverWash,
        s.isArabic ? 'الغلاف' : 'Cover',
        _coverHue ?? const Color(0xFF4A6378),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.isArabic ? 'بطاقة اقتباس' : 'Quote card',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: AppTheme.swashFeatures,
          ),
        ),
        actions: [
          IconButton(
            tooltip: s.isArabic ? 'تعديل' : 'Edit',
            onPressed: _editMeta,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          // Live high-res preview canvas
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  child: Container(
                    key: ValueKey('preview-${_mode.name}-${_aspect.name}'),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: spec.isDark ? 0.36 : 0.10,
                          ),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: RepaintBoundary(
                        key: _cardBoundaryKey,
                        child: QuoteCardWidget(
                          mode: _mode,
                          themeSpec: spec,
                          aspect: _aspect,
                          quoteText: _quoteText,
                          bookTitle: _bookTitle,
                          author: _author,
                          pageNumber: widget.pageNumber,
                          clipBytes: _clipBytes,
                          isLoadingClip: _loadingClip,
                          useSwash: _useSwash,
                          showPageNumber: _showPageNumber,
                          showHighlight: _showHighlight,
                          blurOutsideHighlight: _blurOutside,
                          highlightColor: AppColors.fromHex(
                            widget.highlightColorHex,
                          ),
                          clipRelativeRects: _clipRelativeRects,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Serene compact controls dock
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Mode toggle: Paper Clip (default) vs Text
                  if (_canClip) ...[
                    Row(
                      children: [
                        Expanded(
                          child: SelectablePill(
                            label: s.isArabic ? 'قصاصة ورقية' : 'Paper clip',
                            icon: Icons.crop_original_rounded,
                            selected: _mode == QuoteCardMode.clip,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _mode = QuoteCardMode.clip);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SelectablePill(
                            label: s.isArabic ? 'نص' : 'Text',
                            icon: Icons.text_fields_rounded,
                            selected: _mode == QuoteCardMode.text,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _mode = QuoteCardMode.text);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 5 curated theme swatches with subtle scale spring
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final (id, label, swatch) in themeLabels)
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _themeId = id);
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedScale(
                                duration: const Duration(milliseconds: 180),
                                scale: _themeId == id ? 1.12 : 1.0,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: swatch,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _themeId == id
                                          ? theme.colorScheme.primary
                                          : Colors.grey.withValues(alpha: 0.30),
                                      width: _themeId == id ? 2.6 : 1.0,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: _themeId == id
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Zero-clipping balanced control row (progressive disclosure!)
                  Row(
                    children: [
                      // Single cycling aspect button (Auto -> 1:1 -> 9:16)
                      Expanded(
                        child: SelectablePill(
                          label: switch (_aspect) {
                            QuoteCardAspect.auto =>
                              s.isArabic ? 'تلقائي' : 'Auto',
                            QuoteCardAspect.square => '1:1',
                            QuoteCardAspect.story => '9:16',
                          },
                          icon: Icons.aspect_ratio_rounded,
                          selected: _aspect != QuoteCardAspect.auto,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _aspect = switch (_aspect) {
                                QuoteCardAspect.auto => QuoteCardAspect.square,
                                QuoteCardAspect.square => QuoteCardAspect.story,
                                QuoteCardAspect.story => QuoteCardAspect.auto,
                              };
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_mode == QuoteCardMode.clip &&
                          _clipRelativeRects.isNotEmpty)
                        Expanded(
                          flex: 2,
                          child: SelectablePill(
                            label: _runningOcr
                                ? (s.isArabic ? 'جاري التفريغ…' : 'Reading…')
                                : (s.isArabic
                                      ? 'استخراج النص'
                                      : 'Extract text'),
                            icon: Icons.document_scanner_outlined,
                            selected: _runningOcr,
                            onTap: _runningOcr ? () {} : _runOfflineOcr,
                          ),
                        )
                      else
                        Expanded(
                          flex: 2,
                          child: SelectablePill(
                            label: s.isArabic ? 'سواش' : 'Swash',
                            icon: Icons.auto_awesome_outlined,
                            selected: _useSwash,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _useSwash = !_useSwash);
                            },
                          ),
                        ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectablePill(
                          label: s.isArabic ? 'خيارات' : 'Options',
                          icon: Icons.tune_rounded,
                          selected: _showOptionsTray,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(
                              () => _showOptionsTray = !_showOptionsTray,
                            );
                          },
                        ),
                      ),
                    ],
                  ),

                  // Expandable secondary options tray (zero clipping!)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _showOptionsTray
                        ? Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                SelectablePill(
                                  label: s.isArabic ? 'رقم الصفحة' : 'Page #',
                                  selected: _showPageNumber,
                                  onTap: () => setState(
                                    () => _showPageNumber = !_showPageNumber,
                                  ),
                                ),
                                if (_mode == QuoteCardMode.clip &&
                                    _clipRelativeRects.isNotEmpty) ...[
                                  SelectablePill(
                                    label: s.isArabic ? 'التظليل' : 'Highlight',
                                    icon: Icons.border_color_rounded,
                                    selected: _showHighlight,
                                    onTap: () => setState(
                                      () => _showHighlight = !_showHighlight,
                                    ),
                                  ),
                                  SelectablePill(
                                    label: s.isArabic ? 'ضبابي' : 'Blur',
                                    icon: Icons.blur_on_rounded,
                                    selected: _blurOutside,
                                    onTap: () => setState(
                                      () => _blurOutside = !_blurOutside,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 14),

                  // Primary Export / Share actions
                  Row(
                    children: [
                      Expanded(
                        child: SoftActionButton(
                          label: s.isArabic ? 'حفظ' : 'Save',
                          icon: Icons.download_rounded,
                          tone: SoftButtonTone.secondary,
                          onPressed: _exporting ? null : _saveCard,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SoftActionButton(
                          label: _exporting
                              ? (s.isArabic
                                    ? 'جاري التجهيز...'
                                    : 'Preparing...')
                              : (s.isArabic ? 'مشاركة كصورة' : 'Share PNG'),
                          icon: Icons.share_rounded,
                          filled: true,
                          onPressed: _exporting ? null : _shareCard,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
