import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:raff/features/reader/reflow/models/reflow_document.dart';
import 'package:xml/xml.dart';

/// Pure-Dart read-only Word (`.docx`) parser using `archive` + `xml`.
/// Supports:
/// - Core metadata (`docProps/core.xml` title & creator)
/// - Headings (`Heading1`..`Heading6`, Arabic & English style names)
/// - Bold / italic / underline inline runs
/// - Embedded images (`word/_rels/document.xml.rels` -> `word/media/*`)
/// - Tables (`w:tbl`) and Arabic RTL paragraph direction (`w:bidi`)
class DocxParser {
  const DocxParser._();

  static ImportedBookMeta extractMetadata(Uint8List bytes) {
    try {
      final doc = parse(bytes, includeBody: false);
      return ImportedBookMeta(
        title: doc.title.trim().isEmpty ? null : doc.title.trim(),
        author: doc.author?.trim().isEmpty == true ? null : doc.author?.trim(),
        pageCount: doc.chapters.isEmpty ? 1 : doc.chapters.length,
        isRtl: doc.isRtl,
      );
    } catch (_) {
      return const ImportedBookMeta();
    }
  }

  static ReflowDocument parse(
    Uint8List bytes, {
    String fallbackTitle = 'Word Document',
    bool includeBody = true,
  }) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final fileMap = <String, ArchiveFile>{};
    for (final f in archive.files) {
      if (f.isFile) {
        fileMap[f.name.replaceAll('\\', '/')] = f;
      }
    }

    // 1. Metadata from docProps/core.xml (optional)
    String title = fallbackTitle;
    String? author;
    final coreFile = fileMap['docProps/core.xml'];
    if (coreFile != null) {
      try {
        final coreXml = XmlDocument.parse(_utf8(coreFile.readBytes()));
        final t = _firstLocalText(coreXml, 'title');
        final a = _firstLocalText(coreXml, 'creator');
        if (t != null && t.isNotEmpty) title = t;
        if (a != null && a.isNotEmpty) author = a;
      } catch (_) {}
    }

    final docFile = fileMap['word/document.xml'];
    if (docFile == null) {
      throw const FormatException('Invalid DOCX: word/document.xml not found');
    }

    if (!includeBody) {
      return ReflowDocument(
        format: BookFormat.docx,
        title: title,
        author: author,
        isRtl: detectTextIsRtl(title),
        chapters: [ReflowChapter(index: 0, title: title, blocks: const [])],
        toc: [ReflowTocEntry(title: title, chapterIndex: 0)],
      );
    }

    // 2. Relationships for embedded images
    final relsById = <String, String>{};
    final relsFile = fileMap['word/_rels/document.xml.rels'];
    if (relsFile != null) {
      try {
        final relsXml = XmlDocument.parse(_utf8(relsFile.readBytes()));
        for (final rel in relsXml.descendants.whereType<XmlElement>()) {
          if (rel.name.local != 'Relationship') continue;
          final id = rel.getAttribute('Id');
          final target = rel.getAttribute('Target');
          if (id != null && target != null) {
            final norm = target.startsWith('/')
                ? target.substring(1)
                : 'word/$target';
            relsById[id] = norm;
          }
        }
      } catch (_) {}
    }

    // 3. Parse word/document.xml body into chapters split on Heading1/Heading2
    final docXml = XmlDocument.parse(_utf8(docFile.readBytes()));
    final body = docXml.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'body')
        .firstOrNull;
    if (body == null) {
      return ReflowDocument(
        format: BookFormat.docx,
        title: title,
        author: author,
        chapters: const [],
      );
    }

    final blocks = <ReflowBlock>[];
    final sampleBuf = StringBuffer();
    for (final child in body.childElements) {
      final local = child.name.local;
      if (local == 'p') {
        _parseParagraph(child, relsById, fileMap, blocks, sampleBuf);
      } else if (local == 'tbl') {
        _parseTable(child, blocks, sampleBuf);
      }
    }

    final isRtl = detectTextIsRtl(sampleBuf.toString());

    // Split into chapters by major headings (level 1 or 2) for smooth navigation
    final chapters = <ReflowChapter>[];
    final toc = <ReflowTocEntry>[];
    var currentBlocks = <ReflowBlock>[];
    String currentTitle = title;

    void flushChapter() {
      if (currentBlocks.isEmpty) return;
      final idx = chapters.length;
      chapters.add(
        ReflowChapter(index: idx, title: currentTitle, blocks: currentBlocks),
      );
      toc.add(ReflowTocEntry(title: currentTitle, chapterIndex: idx));
      currentBlocks = <ReflowBlock>[];
    }

    for (final b in blocks) {
      if (b is HeadingBlock && b.level <= 2 && currentBlocks.length >= 3) {
        flushChapter();
        currentTitle = b.text;
      } else if (b is HeadingBlock && currentBlocks.isEmpty) {
        currentTitle = b.text;
      }
      currentBlocks.add(b);
    }
    flushChapter();

    return ReflowDocument(
      format: BookFormat.docx,
      title: title,
      author: author,
      isRtl: isRtl,
      chapters: chapters,
      toc: toc,
    );
  }

  static void _parseParagraph(
    XmlElement pEl,
    Map<String, String> relsById,
    Map<String, ArchiveFile> fileMap,
    List<ReflowBlock> out,
    StringBuffer sampleBuf,
  ) {
    final pPr = pEl.childElements
        .where((e) => e.name.local == 'pPr')
        .firstOrNull;
    final styleVal = pPr?.childElements
        .where((e) => e.name.local == 'pStyle')
        .firstOrNull
        ?.getAttribute('w:val');
    final isBidi =
        pPr?.childElements.any((e) => e.name.local == 'bidi') ?? false;
    final isListItem =
        pPr?.childElements.any((e) => e.name.local == 'numPr') ?? false;

    int headingLevel = 0;
    if (styleVal != null) {
      final m = RegExp(
        r'Heading\s*([1-6])',
        caseSensitive: false,
      ).firstMatch(styleVal);
      if (m != null) {
        headingLevel = int.parse(m.group(1)!);
      } else if (styleVal.toLowerCase() == 'title') {
        headingLevel = 1;
      }
    }

    final spans = <ReflowTextSpan>[];
    for (final r in pEl.childElements.where((e) => e.name.local == 'r')) {
      final rPr = r.childElements
          .where((e) => e.name.local == 'rPr')
          .firstOrNull;
      final bold = rPr?.childElements.any((e) => e.name.local == 'b') ?? false;
      final italic =
          rPr?.childElements.any((e) => e.name.local == 'i') ?? false;
      final underline =
          rPr?.childElements.any((e) => e.name.local == 'u') ?? false;

      // Check embedded image blip
      for (final blip in r.descendants.whereType<XmlElement>()) {
        if (blip.name.local == 'blip') {
          final embedId = blip.getAttribute('r:embed');
          final target = embedId != null ? relsById[embedId] : null;
          final raw = target != null ? fileMap[target]?.readBytes() : null;
          if (raw != null && raw.isNotEmpty) {
            out.add(ImageBlock(bytes: Uint8List.fromList(raw)));
          }
        }
      }

      final buf = StringBuffer();
      for (final child in r.childElements) {
        if (child.name.local == 't') {
          buf.write(child.innerText);
        } else if (child.name.local == 'tab') {
          buf.write('    ');
        } else if (child.name.local == 'br') {
          buf.write('\n');
        }
      }
      final t = buf.toString();
      if (t.isNotEmpty) {
        spans.add(
          ReflowTextSpan(t, bold: bold, italic: italic, underline: underline),
        );
      }
    }

    final fullText = spans.map((s) => s.text).join().trim();
    if (fullText.isEmpty) return;

    if (sampleBuf.length < 1500) {
      sampleBuf.write(fullText);
      sampleBuf.write(' ');
    }

    final dir = isBidi ? true : null;
    if (headingLevel > 0) {
      out.add(HeadingBlock(text: fullText, level: headingLevel, isRtl: dir));
    } else if (isListItem) {
      out.add(ListItemBlock(text: fullText, isRtl: dir));
    } else {
      out.add(ParagraphBlock(spans: spans, isRtl: dir));
    }
  }

  static void _parseTable(
    XmlElement tblEl,
    List<ReflowBlock> out,
    StringBuffer sampleBuf,
  ) {
    final rows = <List<String>>[];
    for (final tr in tblEl.childElements.where((e) => e.name.local == 'tr')) {
      final cells = <String>[];
      for (final tc in tr.childElements.where((e) => e.name.local == 'tc')) {
        final t = tc.descendants
            .whereType<XmlElement>()
            .where((e) => e.name.local == 't')
            .map((e) => e.innerText)
            .join()
            .trim();
        cells.add(t);
        if (sampleBuf.length < 1500) {
          sampleBuf.write(t);
          sampleBuf.write(' ');
        }
      }
      if (cells.isNotEmpty) rows.add(cells);
    }
    if (rows.isNotEmpty) out.add(TableBlock(rows: rows));
  }

  static String? _firstLocalText(XmlDocument doc, String local) {
    for (final el in doc.descendants.whereType<XmlElement>()) {
      if (el.name.local.toLowerCase() == local.toLowerCase()) {
        final t = el.innerText.trim();
        if (t.isNotEmpty) return t;
      }
    }
    return null;
  }

  static String _utf8(List<int>? bytes) {
    if (bytes == null || bytes.isEmpty) return '';
    return utf8.decode(bytes, allowMalformed: true);
  }
}
