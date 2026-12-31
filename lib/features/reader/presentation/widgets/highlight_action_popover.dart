import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/features/quotes/presentation/quote_card_studio_screen.dart';
import 'package:raff/features/reader/presentation/widgets/color_wheel_dialog.dart';
import 'package:raff/features/reader/services/highlight_eraser.dart';

class _HighlightPopoverResult {
  const _HighlightPopoverResult({
    required this.action,
    required this.colorHex,
    required this.note,
  });

  final String action;
  final String colorHex;
  final String note;
}

/// Anchored popover for editing color/note, opening Quote Studio, or deleting
/// a tapped highlight with 3-second undo.
Future<void> showHighlightActionPopover({
  required BuildContext context,
  required WidgetRef ref,
  required Highlight highlight,
  required Offset tapGlobalPos,
  required Book book,
}) async {
  final s = AppStrings.of(context);
  final repo = ref.read(libraryRepositoryProvider);
  final box = context.findRenderObject() as RenderBox?;
  final size = box?.size ?? MediaQuery.sizeOf(context);
  final anchorRect = Rect.fromCenter(
    center: tapGlobalPos,
    width: 24,
    height: 24,
  );

  final result = await showAnchoredPopover<_HighlightPopoverResult>(
    context: context,
    anchorRect: anchorRect,
    minWidth: 268,
    maxWidth: size.width > 360 ? 316 : size.width - 24,
    builder: (ctx) => _HighlightActionPopoverBody(
      highlight: highlight,
      repo: repo,
      rootContext: context,
    ),
  );

  if (!context.mounted || result == null) return;

  if (result.action == 'save_note') {
    await repo.updateHighlightMeta(
      id: highlight.id,
      colorHex: result.colorHex,
      note: result.note,
      updateNote: true,
    );
    if (!context.mounted) return;
    appSnack(context, s.highlightSaved, duration: const Duration(seconds: 2));
  } else if (result.action == 'quote') {
    final normRects = HighlightEraser.decodeNormalizedRects(
      highlight.rectsJson,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => QuoteCardStudioScreen(
          quoteText: highlight.selectedText,
          bookTitle: book.title,
          author: book.author,
          pageNumber: highlight.pageNumber,
          filePath: book.filePath,
          coverPath: book.coverPath,
          normRects: normRects,
          highlightColorHex: result.colorHex,
        ),
      ),
    );
  } else if (result.action == 'delete') {
    final snapshot = highlight.copyWith(colorHex: result.colorHex);
    await repo.deleteHighlight(highlight.id);
    if (!context.mounted) return;
    appSnack(
      context,
      s.highlightRemoved,
      duration: const Duration(seconds: 3),
      actionLabel: s.undo,
      onAction: () {
        unawaited(repo.restoreHighlight(snapshot));
      },
    );
  }
}

class _HighlightActionPopoverBody extends StatefulWidget {
  const _HighlightActionPopoverBody({
    required this.highlight,
    required this.repo,
    required this.rootContext,
  });

  final Highlight highlight;
  final LibraryRepository repo;
  final BuildContext rootContext;

  @override
  State<_HighlightActionPopoverBody> createState() =>
      _HighlightActionPopoverBodyState();
}

class _HighlightActionPopoverBodyState
    extends State<_HighlightActionPopoverBody> {
  late final TextEditingController _noteController;
  late String _selectedColorHex;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.highlight.note ?? '');
    _selectedColorHex = widget.highlight.colorHex;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _popAction(String action) {
    Navigator.pop(
      context,
      _HighlightPopoverResult(
        action: action,
        colorHex: _selectedColorHex,
        note: _noteController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final previewColor = AppColors.fromHex(_selectedColorHex);

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: previewColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.editHighlight,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: s.close,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final swatch in AppColors.highlightColors)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    setState(() => _selectedColorHex = swatch.hex);
                    unawaited(
                      widget.repo.updateHighlightMeta(
                        id: widget.highlight.id,
                        colorHex: swatch.hex,
                      ),
                    );
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: swatch.color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            _selectedColorHex.toUpperCase() ==
                                swatch.hex.toUpperCase()
                            ? theme.colorScheme.onSurface
                            : Colors.black.withValues(alpha: 0.14),
                        width:
                            _selectedColorHex.toUpperCase() ==
                                swatch.hex.toUpperCase()
                            ? 2.2
                            : 1,
                      ),
                    ),
                  ),
                ),
              Builder(
                builder: (wheelCtx) => InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final picked = await ColorWheelDialog.show(
                      widget.rootContext,
                      previewColor,
                      anchorContext: wheelCtx,
                    );
                    if (picked != null && mounted) {
                      final hex = colorToHex(picked);
                      setState(() => _selectedColorHex = hex);
                      await widget.repo.updateHighlightMeta(
                        id: widget.highlight.id,
                        colorHex: hex,
                      );
                    }
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [
                          Color(0xFFFF595E),
                          Color(0xFFFFCA3A),
                          Color(0xFF8AC926),
                          Color(0xFF1982C4),
                          Color(0xFF6A4C93),
                          Color(0xFFFF595E),
                        ],
                      ),
                    ),
                    child: const Icon(
                      Icons.colorize_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _noteController,
            maxLines: 2,
            decoration: InputDecoration(hintText: s.noteHint, isDense: true),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SoftActionButton(
                  label: s.save,
                  filled: true,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  onPressed: () => _popAction('save_note'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: s.quoteCard,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.format_quote_rounded, size: 19),
                onPressed: () => _popAction('quote'),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: s.delete,
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 19),
                onPressed: () => _popAction('delete'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
