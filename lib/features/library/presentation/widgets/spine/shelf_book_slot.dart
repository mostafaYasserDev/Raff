import 'dart:io';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/book_cover_image.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/library/presentation/widgets/spine/spine_painters.dart';
import 'package:raff/features/library/presentation/widgets/spine/spine_shelf_layout.dart';
import 'package:raff/features/library/services/cover_color_extractor.dart';

class ShelfBookSlot extends ConsumerStatefulWidget {
  const ShelfBookSlot({
    super.key,
    required this.book,
    required this.spineStyle,
    required this.isFaceOut,
    required this.showCovers,
    required this.selectionMode,
    required this.isSelected,
    this.isPinned = false,
    required this.leanAngle,
    required this.onTap,
    required this.onMorePressed,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
  });

  final Book book;
  final SpineStyle spineStyle;
  final bool isFaceOut;
  final bool showCovers;
  final bool selectionMode;
  final bool isSelected;
  final bool isPinned;
  final double leanAngle;
  final VoidCallback onTap;
  final ValueChanged<BuildContext> onMorePressed;
  final ValueChanged<Offset>? onDragStart;
  final ValueChanged<Offset>? onDragUpdate;
  final VoidCallback? onDragEnd;

  @override
  ConsumerState<ShelfBookSlot> createState() => _ShelfBookSlotState();
}

class _ShelfBookSlotState extends ConsumerState<ShelfBookSlot> {
  bool _hovered = false;
  bool _pressed = false;
  bool _dragActive = false;
  Offset _longPressOrigin = Offset.zero;
  Color? _extractedColor;
  String? _extractedForPath;

  @override
  void initState() {
    super.initState();
    _maybeExtractCoverColor();
  }

  @override
  void didUpdateWidget(covariant ShelfBookSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.book.coverPath != widget.book.coverPath ||
        oldWidget.spineStyle != widget.spineStyle ||
        oldWidget.showCovers != widget.showCovers) {
      _maybeExtractCoverColor();
    }
  }

  void _maybeExtractCoverColor() {
    final path = widget.book.coverPath;
    if (!widget.showCovers || path == null || path.isEmpty) {
      return;
    }
    if (_extractedForPath == path && _extractedColor != null) return;

    final extractor = ref.read(coverColorExtractorProvider);
    final cached = extractor.getCached(path);
    if (cached != null) {
      _extractedForPath = path;
      _extractedColor = cached;
      return;
    }
    _extractedForPath = path;
    extractor.extract(path).then((color) {
      if (mounted && color != null && _extractedForPath == path) {
        setState(() => _extractedColor = color);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final book = widget.book;
    final basePalette = SpinePalette.forBook(book, isDark: isDark);
    final coverHue = _extractedColor ?? basePalette.bg;
    final progress = bookProgressRatio(book);

    final targetW = widget.isFaceOut
        ? SpineShelfLayout.faceOutWidth
        : SpineShelfLayout.spineWidthFor(book);
    final targetH = widget.isFaceOut
        ? SpineShelfLayout.faceOutHeight
        : SpineShelfLayout.spineHeightFor(book);

    final liftY = disableAnim
        ? 0.0
        : (_pressed ? -8.0 : (_hovered ? -5.0 : 0.0));
    final lean = disableAnim || widget.isFaceOut ? 0.0 : widget.leanAngle;

    final hasCoverFile =
        widget.showCovers &&
        book.coverPath != null &&
        book.coverPath!.isNotEmpty;

    return Tooltip(
      message: book.title,
      waitDuration: const Duration(milliseconds: 600),
      child: Transform(
        alignment: isRtl ? Alignment.bottomLeft : Alignment.bottomRight,
        transform: Matrix4.rotationZ(lean),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: AnimatedContainer(
            duration: disableAnim ? Duration.zero : AppDesignTokens.normal,
            curve: AppDesignTokens.springOut,
            transform: Matrix4.translationValues(0, liftY, 0),
            width: targetW,
            height: targetH,
            decoration: BoxDecoration(
              color: coverHue,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(widget.isFaceOut ? 8 : 5),
                bottom: const Radius.circular(2),
              ),
              border: widget.isSelected
                  ? Border.all(color: Colors.white, width: 2.2)
                  : Border.all(
                      color: Colors.black.withValues(
                        alpha: widget.isFaceOut ? 0.16 : 0.10,
                      ),
                      width: 0.7,
                    ),
              boxShadow: widget.isFaceOut || _hovered || _pressed
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.44 : 0.20,
                        ),
                        blurRadius: widget.isFaceOut ? 14 : 9,
                        offset: Offset(0, widget.isFaceOut ? 5 : 3),
                      ),
                    ]
                  : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: widget.isFaceOut
                ? _buildFaceOut(context, book, progress)
                : _buildStyledSpine(
                    context: context,
                    book: book,
                    basePalette: basePalette,
                    coverHue: coverHue,
                    width: targetW,
                    progress: progress,
                    hasCoverFile: hasCoverFile,
                    isDark: isDark,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildFaceOut(BuildContext context, Book book, double progress) {
    final percent = (progress * 100).round();
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            HapticFeedback.lightImpact();
            widget.onTap();
          },
          onLongPress: () {
            HapticFeedback.lightImpact();
            widget.onMorePressed(context);
          },
          child: BookCoverImage(
            title: book.title,
            coverPath: book.coverPath,
            borderRadius: 0,
            showSpine: true,
          ),
        ),
        PositionedDirectional(
          top: 6,
          end: 6,
          child: Builder(
            builder: (btnCtx) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.lightImpact();
                widget.onMorePressed(btnCtx);
              },
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.56),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.30),
                    width: 0.75,
                  ),
                ),
                child: const Icon(
                  Icons.more_horiz_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
        if (percent >= 2)
          PositionedDirectional(
            bottom: 6,
            start: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.64),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$percent%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStyledSpine({
    required BuildContext context,
    required Book book,
    required SpinePalette basePalette,
    required Color coverHue,
    required double width,
    required double progress,
    required bool hasCoverFile,
    required bool isDark,
  }) {
    final style = widget.spineStyle;
    final linenBg = isDark ? const Color(0xFF2B2926) : const Color(0xFFEFE8DA);
    final linenFg = isDark ? const Color(0xFFEDE7DC) : const Color(0xFF26221C);

    final Widget content = switch (style) {
      SpineStyle.coverColor => _buildCoverColorOrFrosted(
        bg: coverHue,
        fg: const Color(0xFFFAF6EE),
        stripe: const Color(0xFFE6D4B8),
        book: book,
        width: width,
        progress: progress,
        frosted: false,
      ),
      SpineStyle.frostedWash => _buildCoverColorOrFrosted(
        bg: coverHue,
        fg: const Color(0xFFFAF6EE),
        stripe: const Color(0xFFE6D4B8),
        book: book,
        width: width,
        progress: progress,
        frosted: hasCoverFile,
      ),
      SpineStyle.linenSeries => _buildLinenSeries(
        book: book,
        bg: linenBg,
        fg: linenFg,
        accent: coverHue,
        width: width,
        progress: progress,
      ),
      SpineStyle.classicLeather => _buildClassicLeather(
        book: book,
        coverHue: hasCoverFile ? coverHue : basePalette.bg,
        hasCoverFile: hasCoverFile,
        width: width,
        progress: progress,
      ),
      SpineStyle.sewnArchive => _buildSewnArchive(
        book: book,
        bg: linenBg,
        fg: linenFg,
        width: width,
        progress: progress,
      ),
      SpineStyle.halfCloth => _buildHalfCloth(
        book: book,
        topColor: coverHue,
        bottomBg: linenBg,
        fg: linenFg,
        width: width,
        progress: progress,
      ),
    };

    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(),
              (instance) {
                instance.onTapDown = (_) {
                  if (mounted) setState(() => _pressed = true);
                };
                instance.onTapUp = (_) {
                  if (mounted) setState(() => _pressed = false);
                };
                instance.onTapCancel = () {
                  if (mounted) setState(() => _pressed = false);
                };
                instance.onTap = widget.onTap;
              },
            ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: const Duration(milliseconds: 240),
              ),
              (instance) {
                instance
                  ..onLongPressStart = (details) {
                    _longPressOrigin = details.globalPosition;
                    _dragActive = false;
                    HapticFeedback.selectionClick();
                  }
                  ..onLongPressMoveUpdate = (details) {
                    if (widget.selectionMode || widget.onDragStart == null) {
                      return;
                    }
                    if (!_dragActive) {
                      final delta =
                          (details.globalPosition - _longPressOrigin).distance;
                      if (delta > 8.0) {
                        _dragActive = true;
                        widget.onDragStart!(details.globalPosition);
                      }
                    }
                  }
                  ..onLongPressEnd = (_) {
                    if (mounted) setState(() => _pressed = false);
                    if (!_dragActive) {
                      HapticFeedback.lightImpact();
                      widget.onMorePressed(context);
                    }
                    _dragActive = false;
                  }
                  ..onLongPressCancel = () {
                    _dragActive = false;
                    if (mounted) setState(() => _pressed = false);
                  };
              },
            ),
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
          // Soft universal cloth sheen (classic leather draws its own
          // cylindrical lighting + French groove hinges for realism).
          if (style != SpineStyle.classicLeather)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.12),
                      Colors.white.withValues(alpha: 0.02),
                      Colors.black.withValues(alpha: 0.10),
                    ],
                    stops: const [0.0, 0.35, 1.0],
                  ),
                ),
              ),
            ),
          // Minimalist favorite notch
          if (book.isFavorite && !widget.selectionMode)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 9,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFD1A9),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          // Subtle warm brass pin dot for pinned books
          if (widget.isPinned && !widget.selectionMode)
            Positioned(
              top: 5,
              right: 4,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8C273),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.45),
                    width: 0.7,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 2,
                      offset: const Offset(0, 0.8),
                    ),
                  ],
                ),
              ),
            ),
          if (widget.selectionMode)
            Positioned(
              top: 7,
              left: 0,
              right: 0,
              child: Center(
                child: CircularCheckToggle(
                  selected: widget.isSelected,
                  overlayStyle: true,
                  size: 20,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _verticalTitle(
    Book book,
    Color color,
    double width, {
    int? maxLinesOverride,
    double? fontSizeOverride,
    List<Shadow>? shadows,
  }) {
    return RotatedBox(
      quarterTurns: 3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Text(
          book.title,
          maxLines: maxLinesOverride ?? (width >= 48 ? 2 : 1),
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: color,
            fontSize: fontSizeOverride ?? (width >= 48 ? 10.6 : 9.9),
            fontWeight: FontWeight.w700,
            height: 1.15,
            shadows: shadows,
          ),
        ),
      ),
    );
  }

  Widget _progressBar(double progress, Color track, Color fill) {
    if (progress < 0.02) return const SizedBox.shrink();
    return Positioned(
      left: 4,
      right: 4,
      bottom: 5,
      child: Container(
        height: 2.8,
        decoration: BoxDecoration(
          color: track,
          borderRadius: BorderRadius.circular(3),
        ),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: progress.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverColorOrFrosted({
    required Color bg,
    required Color fg,
    required Color stripe,
    required Book book,
    required double width,
    required double progress,
    required bool frosted,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: bg),
        if (frosted && book.coverPath != null) ...[
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 5.5, sigmaY: 5.5),
            child: Image.file(
              File(book.coverPath!),
              fit: BoxFit.cover,
              cacheWidth: 100,
              filterQuality: FilterQuality.low,
              errorBuilder: (_, _, _) => ColoredBox(color: bg),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.40),
                  Colors.black.withValues(alpha: 0.64),
                ],
              ),
            ),
          ),
        ],
        if (!widget.selectionMode)
          Positioned(
            top: 12,
            left: 5,
            right: 5,
            child: Container(
              height: 1.2,
              color: stripe.withValues(alpha: 0.56),
            ),
          ),
        Positioned(
          bottom: 16,
          left: 5,
          right: 5,
          child: Container(height: 1.2, color: stripe.withValues(alpha: 0.52)),
        ),
        Positioned.fill(
          top: widget.selectionMode ? 32 : 20,
          bottom: 22,
          child: Center(child: _verticalTitle(book, fg, width)),
        ),
        _progressBar(progress, fg.withValues(alpha: 0.24), stripe),
      ],
    );
  }

  Widget _buildLinenSeries({
    required Book book,
    required Color bg,
    required Color fg,
    required Color accent,
    required double width,
    required double progress,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: bg),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 13,
          child: ColoredBox(color: accent),
        ),
        Positioned(
          bottom: 10,
          left: 5,
          right: 5,
          height: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Positioned.fill(
          top: widget.selectionMode ? 32 : 20,
          bottom: 20,
          child: Center(child: _verticalTitle(book, fg, width)),
        ),
        _progressBar(progress, fg.withValues(alpha: 0.14), accent),
      ],
    );
  }

  Widget _buildClassicLeather({
    required Book book,
    required Color coverHue,
    required bool hasCoverFile,
    required double width,
    required double progress,
  }) {
    const gold = Color(0xFFE2C17A);
    const brightGold = Color(0xFFF6E3B4);
    final leatherBase = CoverColorExtractor.leatherToneFrom(coverHue);
    final leatherDark = Color.lerp(leatherBase, Colors.black, 0.34)!;
    final leatherHighlight = Color.lerp(leatherBase, Colors.white, 0.14)!;
    final plateColor = CoverColorExtractor.titlePlateColorFor(leatherBase);

    Widget raisedCord({double? top, double? bottom}) => Positioned(
      top: top,
      bottom: bottom,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: SizedBox(
          height: 10,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Flanking gold fillet above cord
              Positioned(
                top: 0,
                left: 5,
                right: 5,
                child: Container(
                  height: 0.75,
                  color: gold.withValues(alpha: 0.44),
                ),
              ),
              // Sculpted raised leather cord
              Container(
                height: 5.5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.24),
                      Colors.white.withValues(alpha: 0.06),
                      Colors.black.withValues(alpha: 0.22),
                      Colors.black.withValues(alpha: 0.56),
                    ],
                    stops: const [0.0, 0.28, 0.65, 1.0],
                  ),
                  border: Border(
                    top: BorderSide(
                      color: gold.withValues(alpha: 0.58),
                      width: 0.75,
                    ),
                    bottom: BorderSide(
                      color: Colors.black.withValues(alpha: 0.45),
                      width: 0.7,
                    ),
                  ),
                ),
              ),
              // Flanking gold fillet below cord
              Positioned(
                bottom: 0,
                left: 5,
                right: 5,
                child: Container(
                  height: 0.75,
                  color: gold.withValues(alpha: 0.34),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final topCordOffset = widget.selectionMode ? 24.0 : 12.0;
    final bottomCordOffset = book.pageCount > 0 ? 18.0 : 11.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Rich dyed leather base gradient derived from the real cover hue
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [leatherHighlight, leatherBase, leatherDark],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
        ),

        // 2. Cover-infused subtle pressed imprint beneath the leather grain
        if (hasCoverFile && book.coverPath != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.26,
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix(<double>[
                    0.54,
                    0.36,
                    0.12,
                    0,
                    6,
                    0.42,
                    0.38,
                    0.12,
                    0,
                    2,
                    0.26,
                    0.24,
                    0.16,
                    0,
                    -4,
                    0,
                    0,
                    0,
                    1,
                    0,
                  ]),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 0.7, sigmaY: 0.7),
                    child: Image.file(
                      File(book.coverPath!),
                      fit: BoxFit.cover,
                      cacheWidth: 100,
                      filterQuality: FilterQuality.low,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // 3. Deterministic pebbled leather grain (zero heavy image assets)
        IgnorePointer(
          child: CustomPaint(painter: LeatherGrainPainter(seed: book.id)),
        ),

        // 4. Rounded spine cylindrical lighting + French groove hinges
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.black.withValues(alpha: 0.46),
                  Colors.white.withValues(alpha: 0.11),
                  Colors.white.withValues(alpha: 0.18),
                  Colors.white.withValues(alpha: 0.03),
                  Colors.black.withValues(alpha: 0.16),
                  Colors.black.withValues(alpha: 0.46),
                ],
                stops: const [0.0, 0.14, 0.26, 0.48, 0.76, 1.0],
              ),
            ),
          ),
        ),
        IgnorePointer(child: CustomPaint(painter: FrenchGroovePainter())),

        // 5. Woven silk headband at top crown
        Positioned(
          top: 0,
          left: 5,
          right: 5,
          height: 4,
          child: IgnorePointer(
            child: CustomPaint(
              painter: HeadbandPainter(
                threadA: brightGold,
                threadB: Color.lerp(
                  leatherBase,
                  const Color(0xFF7B2E26),
                  0.55,
                )!,
              ),
            ),
          ),
        ),

        // 6. Sculpted raised cords framing a spacious central title bay
        if (!widget.selectionMode) raisedCord(top: topCordOffset),
        raisedCord(bottom: bottomCordOffset),

        // 7. Spacious double-gilt Morocco title plate so full names read cleanly
        Positioned.fill(
          top: widget.selectionMode ? 30 : topCordOffset + 13,
          bottom: bottomCordOffset + 13,
          left: 5,
          right: 5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color.lerp(plateColor, Colors.black, 0.28)!,
                  Color.lerp(plateColor, Colors.white, 0.08)!,
                  Color.lerp(plateColor, Colors.black, 0.26)!,
                ],
                stops: const [0.0, 0.34, 1.0],
              ),
              borderRadius: BorderRadius.circular(2.5),
              border: Border.all(
                color: gold.withValues(alpha: 0.80),
                width: 0.9,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.40),
                  blurRadius: 2.5,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(1.5),
                border: Border.all(
                  color: gold.withValues(alpha: 0.34),
                  width: 0.6,
                ),
              ),
              child: Center(
                child: _verticalTitle(
                  book,
                  brightGold,
                  width,
                  maxLinesOverride: width >= 43 ? 2 : 1,
                  fontSizeOverride: width >= 48
                      ? 10.2
                      : (width >= 42 ? 9.5 : 8.9),
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.78),
                      offset: const Offset(0, 0.9),
                      blurRadius: 1.2,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // 8. Quiet gilt catalog page count in foot bay
        if (book.pageCount > 0)
          Positioned(
            bottom: progress >= 0.02 ? 8 : 5,
            left: 2,
            right: 2,
            child: Text(
              '${book.pageCount}',
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 8.2,
                fontWeight: FontWeight.w700,
                color: brightGold.withValues(alpha: 0.76),
              ),
            ),
          ),
        _progressBar(progress, brightGold.withValues(alpha: 0.20), gold),
      ],
    );
  }

  Widget _buildSewnArchive({
    required Book book,
    required Color bg,
    required Color fg,
    required double width,
    required double progress,
  }) {
    final stitchColor = const Color(0xFF7B4F32).withValues(alpha: 0.45);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: bg),
        if (!widget.selectionMode) ...[
          Positioned(
            top: 16,
            left: 5,
            right: 5,
            child: DashedRule(color: stitchColor),
          ),
          Positioned(
            top: 22,
            left: 5,
            right: 5,
            child: DashedRule(color: stitchColor),
          ),
        ],
        Positioned(
          bottom: 26,
          left: 5,
          right: 5,
          child: DashedRule(color: stitchColor),
        ),
        Positioned.fill(
          top: widget.selectionMode ? 32 : 28,
          bottom: 32,
          child: Center(child: _verticalTitle(book, fg, width)),
        ),
        if (book.pageCount > 0)
          Positioned(
            bottom: 9,
            left: 2,
            right: 2,
            child: Text(
              '${book.pageCount}',
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: fg.withValues(alpha: 0.62),
              ),
            ),
          ),
        _progressBar(progress, fg.withValues(alpha: 0.14), stitchColor),
      ],
    );
  }

  Widget _buildHalfCloth({
    required Book book,
    required Color topColor,
    required Color bottomBg,
    required Color fg,
    required double width,
    required double progress,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            Expanded(flex: 34, child: ColoredBox(color: topColor)),
            Container(height: 2, color: const Color(0xFFC8A26D)),
            Expanded(flex: 66, child: ColoredBox(color: bottomBg)),
          ],
        ),
        Positioned.fill(
          top: 62,
          bottom: 16,
          child: Center(child: _verticalTitle(book, fg, width)),
        ),
        _progressBar(progress, fg.withValues(alpha: 0.14), topColor),
      ],
    );
  }
}
