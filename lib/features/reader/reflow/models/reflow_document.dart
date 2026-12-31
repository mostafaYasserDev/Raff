import 'dart:typed_data';

/// Supported book and document formats in Raff.
enum BookFormat {
  pdf('pdf', 'PDF', isOfficialBook: true),
  epub('epub', 'EPUB', isOfficialBook: true),
  fb2('fb2', 'FB2', isOfficialBook: true),
  cbz('cbz', 'CBZ', isOfficialBook: true),
  docx('docx', 'DOCX', isOfficialBook: false),
  txt('txt', 'TXT', isOfficialBook: false),
  md('md', 'Markdown', isOfficialBook: false);

  const BookFormat(this.key, this.label, {required this.isOfficialBook});

  final String key;
  final String label;

  /// True for dedicated e-book/comic formats; false for general document/text formats.
  final bool isOfficialBook;

  /// Default enabled formats for new installs (`pdf` and `epub`).
  static const Set<String> defaultEnabledKeys = {'pdf', 'epub'};

  static BookFormat fromKey(String? key) {
    final normalized = key?.trim().toLowerCase() ?? 'pdf';
    if (normalized == 'fb2.zip') return BookFormat.fb2;
    if (normalized == 'markdown') return BookFormat.md;
    for (final f in values) {
      if (f.key == normalized) return f;
    }
    return BookFormat.pdf;
  }

  static BookFormat? fromFilePath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.fb2.zip') || lower.endsWith('.fb2')) {
      return BookFormat.fb2;
    }
    if (lower.endsWith('.pdf')) return BookFormat.pdf;
    if (lower.endsWith('.epub')) return BookFormat.epub;
    if (lower.endsWith('.docx')) return BookFormat.docx;
    if (lower.endsWith('.txt')) return BookFormat.txt;
    if (lower.endsWith('.md') || lower.endsWith('.markdown')) {
      return BookFormat.md;
    }
    if (lower.endsWith('.cbz')) return BookFormat.cbz;
    return null;
  }

  bool get isReflowable =>
      this == epub || this == docx || this == txt || this == md || this == fb2;
}

/// Extracted metadata & optional cover image returned during book import.
class ImportedBookMeta {
  const ImportedBookMeta({
    this.title,
    this.author,
    this.pageCount = 0,
    this.coverBytes,
    this.isRtl = true,
  });

  final String? title;
  final String? author;

  /// Page count for PDF/CBZ, or chapter/section count for reflowable formats.
  final int pageCount;
  final Uint8List? coverBytes;
  final bool isRtl;
}

/// Inline styled text span inside a paragraph/heading/quote block.
class ReflowTextSpan {
  const ReflowTextSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.code = false,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool code;
}

/// Unified content block produced by all reflowable parsers
/// (EPUB, DOCX, TXT, Markdown, FB2).
sealed class ReflowBlock {
  const ReflowBlock();
}

class HeadingBlock extends ReflowBlock {
  const HeadingBlock({required this.text, this.level = 2, this.isRtl});
  final String text;
  final int level; // 1..6
  final bool? isRtl;
}

class ParagraphBlock extends ReflowBlock {
  const ParagraphBlock({required this.spans, this.isRtl});
  final List<ReflowTextSpan> spans;
  final bool? isRtl;

  String get plainText => spans.map((s) => s.text).join();
}

class QuoteBlock extends ReflowBlock {
  const QuoteBlock({required this.text, this.isRtl});
  final String text;
  final bool? isRtl;
}

class ListItemBlock extends ReflowBlock {
  const ListItemBlock({required this.text, this.marker = '•', this.isRtl});
  final String text;
  final String marker;
  final bool? isRtl;
}

class CodeBlock extends ReflowBlock {
  const CodeBlock({required this.code});
  final String code;
}

class ImageBlock extends ReflowBlock {
  const ImageBlock({required this.bytes, this.caption});
  final Uint8List bytes;
  final String? caption;
}

class TableBlock extends ReflowBlock {
  const TableBlock({required this.rows});
  final List<List<String>> rows;
}

class DividerBlock extends ReflowBlock {
  const DividerBlock();
}

class ReflowChapter {
  const ReflowChapter({
    required this.index,
    required this.title,
    required this.blocks,
    this.id,
  });

  final int index;
  final String title;
  final List<ReflowBlock> blocks;
  final String? id;

  String get plainText {
    final buf = StringBuffer();
    for (final b in blocks) {
      switch (b) {
        case HeadingBlock():
          buf.writeln(b.text);
        case ParagraphBlock():
          buf.writeln(b.plainText);
        case QuoteBlock():
          buf.writeln(b.text);
        case ListItemBlock():
          buf.writeln('${b.marker} ${b.text}');
        case CodeBlock():
          buf.writeln(b.code);
        case TableBlock():
          for (final row in b.rows) {
            buf.writeln(row.join(' | '));
          }
        case ImageBlock():
        case DividerBlock():
          break;
      }
    }
    return buf.toString();
  }
}

class ReflowTocEntry {
  const ReflowTocEntry({required this.title, required this.chapterIndex});
  final String title;
  final int chapterIndex;
}

class ReflowDocument {
  const ReflowDocument({
    required this.format,
    required this.title,
    required this.chapters,
    this.author,
    this.language,
    this.isRtl = true,
    this.coverBytes,
    this.toc = const [],
  });

  final BookFormat format;
  final String title;
  final String? author;
  final String? language;
  final bool isRtl;
  final Uint8List? coverBytes;
  final List<ReflowChapter> chapters;
  final List<ReflowTocEntry> toc;
}

/// Simple Arabic/RTL heuristic used when a file lacks explicit direction tags.
bool detectTextIsRtl(String sample) {
  int rtl = 0;
  int ltr = 0;
  final limit = sample.length > 1500 ? 1500 : sample.length;
  for (int i = 0; i < limit; i++) {
    final code = sample.codeUnitAt(i);
    if ((code >= 0x0600 && code <= 0x06FF) ||
        (code >= 0x0750 && code <= 0x077F) ||
        (code >= 0x08A0 && code <= 0x08FF) ||
        (code >= 0xFB50 && code <= 0xFDFF) ||
        (code >= 0xFE70 && code <= 0xFEFF) ||
        (code >= 0x0590 && code <= 0x05FF)) {
      rtl++;
    } else if ((code >= 0x41 && code <= 0x5A) ||
        (code >= 0x61 && code <= 0x7A)) {
      ltr++;
    }
  }
  return rtl >= ltr && rtl > 0;
}
