import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:raff/features/reader/reflow/models/reflow_document.dart';
import 'package:raff/features/reader/reflow/parsers/cbz_reader_service.dart';
import 'package:raff/features/reader/reflow/parsers/docx_parser.dart';
import 'package:raff/features/reader/reflow/parsers/epub_parser.dart';
import 'package:raff/features/reader/reflow/parsers/fb2_parser.dart';
import 'package:raff/features/reader/reflow/parsers/markdown_parser.dart';
import 'package:raff/features/reader/reflow/parsers/txt_parser.dart';

/// Unified registry for detecting, validating, and parsing all supported
/// non-PDF book & document formats.
class BookFormatRegistry {
  const BookFormatRegistry._();

  static bool isPathAllowed(String filePath, Set<String> enabledFormatKeys) {
    final fmt = BookFormat.fromFilePath(filePath);
    if (fmt == null) return false;
    return enabledFormatKeys.contains(fmt.key);
  }

  static List<String> allowedExtensionsFor(Set<String> enabledFormatKeys) {
    final exts = <String>[];
    for (final f in BookFormat.values) {
      if (!enabledFormatKeys.contains(f.key)) continue;
      if (f == BookFormat.fb2) {
        exts.addAll(const ['fb2', 'zip']);
      } else if (f == BookFormat.md) {
        exts.addAll(const ['md', 'markdown']);
      } else {
        exts.add(f.key);
      }
    }
    return exts.isEmpty ? const ['pdf', 'epub'] : exts;
  }

  static Future<ImportedBookMeta> extractMetadataFromFile(
    String filePath,
    BookFormat format,
  ) async {
    final bytes = await File(filePath).readAsBytes();
    final lower = filePath.toLowerCase();
    return switch (format) {
      BookFormat.epub => EpubParser.extractMetadata(bytes),
      BookFormat.docx => DocxParser.extractMetadata(bytes),
      BookFormat.fb2 => Fb2Parser.extractMetadata(
        bytes,
        isZip: lower.endsWith('.zip'),
      ),
      BookFormat.cbz => CbzReaderService.extractMetadata(bytes),
      BookFormat.txt => ImportedBookMeta(
        pageCount: TxtParser.parse(
          bytes,
          fallbackTitle: p.basenameWithoutExtension(filePath),
        ).chapters.length,
        isRtl: detectTextIsRtl(TxtParser.decodeSmart(bytes)),
      ),
      BookFormat.md => ImportedBookMeta(
        pageCount: MarkdownParser.parse(
          bytes,
          fallbackTitle: p.basenameWithoutExtension(filePath),
        ).chapters.length,
        isRtl: detectTextIsRtl(TxtParser.decodeSmart(bytes)),
      ),
      BookFormat.pdf => const ImportedBookMeta(),
    };
  }

  static Future<ReflowDocument> loadReflowDocument(
    String filePath,
    BookFormat format, {
    String? fallbackTitle,
  }) async {
    final bytes = await File(filePath).readAsBytes();
    final title = fallbackTitle ?? p.basenameWithoutExtension(filePath);
    final lower = filePath.toLowerCase();
    return switch (format) {
      BookFormat.epub => EpubParser.parse(bytes, fallbackTitle: title),
      BookFormat.docx => DocxParser.parse(bytes, fallbackTitle: title),
      BookFormat.txt => TxtParser.parse(bytes, fallbackTitle: title),
      BookFormat.md => MarkdownParser.parse(bytes, fallbackTitle: title),
      BookFormat.fb2 => Fb2Parser.parse(
        bytes,
        fallbackTitle: title,
        isZip: lower.endsWith('.zip'),
      ),
      BookFormat.pdf || BookFormat.cbz => throw UnsupportedError(
        '$format is not a reflowable document format',
      ),
    };
  }
}
