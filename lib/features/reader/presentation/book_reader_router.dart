import 'package:flutter/material.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/features/reader/presentation/comic_reader_screen.dart';
import 'package:raff/features/reader/presentation/reader_screen.dart';
import 'package:raff/features/reader/presentation/reflow_reader_screen.dart';
import 'package:raff/features/reader/reflow/models/reflow_document.dart';

/// Unified router that opens any imported book using the optimal reader engine:
/// - `pdf` -> [ReaderScreen] (PDFium + smart/freehand highlighting + eraser)
/// - `epub` / `docx` / `txt` / `md` / `fb2` -> [ReflowReaderScreen] (pure-Dart)
/// - `cbz` -> [ComicReaderScreen] (lazy ZIP image reader)
Future<void> openBookReader(
  BuildContext context,
  Book book, {
  int? initialPageOverride,
}) async {
  final lower = book.filePath.toLowerCase();
  if (lower.endsWith('.doc') && !lower.endsWith('.docx')) {
    appSnack(
      context,
      Localizations.localeOf(context).languageCode == 'ar'
          ? 'صيغة .doc القديمة غير مدعومة حاليًا — حوّلها إلى .docx أو PDF لقراءتها.'
          : 'Legacy binary .doc is not supported yet — convert to .docx or PDF.',
      isError: true,
    );
    return;
  }

  final format = BookFormat.fromKey(book.format);
  final Widget page;
  if (format == BookFormat.cbz) {
    page = ComicReaderScreen(
      bookId: book.id,
      initialPageOverride: initialPageOverride,
    );
  } else if (format.isReflowable) {
    page = ReflowReaderScreen(
      bookId: book.id,
      initialPageOverride: initialPageOverride,
    );
  } else {
    page = ReaderScreen(
      bookId: book.id,
      initialPageOverride: initialPageOverride,
    );
  }

  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}
