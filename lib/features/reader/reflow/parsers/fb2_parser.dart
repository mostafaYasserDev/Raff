import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:raff/features/reader/reflow/models/reflow_document.dart';
import 'package:xml/xml.dart';

/// Pure-Dart FictionBook 2 (`.fb2` and `.fb2.zip`) parser using `archive` + `xml`.
class Fb2Parser {
  const Fb2Parser._();

  static ImportedBookMeta extractMetadata(
    Uint8List bytes, {
    bool isZip = false,
  }) {
    try {
      final doc = parse(bytes, isZip: isZip, includeBody: false);
      return ImportedBookMeta(
        title: doc.title.trim().isEmpty ? null : doc.title.trim(),
        author: doc.author?.trim().isEmpty == true ? null : doc.author?.trim(),
        pageCount: doc.chapters.isEmpty ? 1 : doc.chapters.length,
        coverBytes: doc.coverBytes,
        isRtl: doc.isRtl,
      );
    } catch (_) {
      return const ImportedBookMeta();
    }
  }

  static ReflowDocument parse(
    Uint8List bytes, {
    String fallbackTitle = 'FictionBook',
    bool isZip = false,
    bool includeBody = true,
  }) {
    Uint8List xmlBytes = bytes;
    if (isZip || (bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B)) {
      final archive = ZipDecoder().decodeBytes(bytes);
      final fb2File = archive.files.firstWhere(
        (f) => f.isFile && f.name.toLowerCase().endsWith('.fb2'),
        orElse: () => throw const FormatException('Invalid FB2 ZIP archive'),
      );
      xmlBytes = Uint8List.fromList(fb2File.readBytes() ?? const []);
    }

    final doc = XmlDocument.parse(utf8.decode(xmlBytes, allowMalformed: true));

    // Title & Author
    final titleInfo = doc.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'title-info')
        .firstOrNull;
    final title = _firstText(titleInfo, 'book-title') ?? fallbackTitle;
    String? author;
    final authorEl = titleInfo?.childElements
        .where((e) => e.name.local == 'author')
        .firstOrNull;
    if (authorEl != null) {
      final parts = [
        _firstText(authorEl, 'first-name'),
        _firstText(authorEl, 'last-name'),
      ].whereType<String>().where((e) => e.isNotEmpty).toList();
      if (parts.isNotEmpty) author = parts.join(' ');
    }
    final lang = _firstText(titleInfo, 'lang')?.toLowerCase();

    // Binaries (covers & inline images)
    final binaries = <String, Uint8List>{};
    for (final bin in doc.descendants.whereType<XmlElement>()) {
      if (bin.name.local != 'binary') continue;
      final id = bin.getAttribute('id');
      if (id == null) continue;
      try {
        final cleaned = bin.innerText.replaceAll(RegExp(r'\s+'), '');
        binaries[id] = base64Decode(cleaned);
      } catch (_) {}
    }

    Uint8List? coverBytes;
    final coverImg = titleInfo?.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'image')
        .firstOrNull;
    final coverHref =
        coverImg?.getAttribute('l:href') ??
        coverImg?.getAttribute('xlink:href');
    if (coverHref != null && coverHref.startsWith('#')) {
      coverBytes = binaries[coverHref.substring(1)];
    }

    final isRtl =
        (lang?.startsWith('ar') ?? false) ||
        (lang?.startsWith('fa') ?? false) ||
        detectTextIsRtl(title);

    if (!includeBody) {
      final sectionCount = doc.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == 'section')
          .length;
      return ReflowDocument(
        format: BookFormat.fb2,
        title: title,
        author: author,
        language: lang,
        isRtl: isRtl,
        coverBytes: coverBytes,
        chapters: List.generate(
          sectionCount == 0 ? 1 : sectionCount,
          (i) => ReflowChapter(index: i, title: '${i + 1}', blocks: const []),
        ),
      );
    }

    final body = doc.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'body')
        .firstOrNull;

    final chapters = <ReflowChapter>[];
    final toc = <ReflowTocEntry>[];
    if (body != null) {
      final sections = body.childElements
          .where((e) => e.name.local == 'section')
          .toList();
      if (sections.isEmpty) {
        final blocks = _parseSectionBlocks(body, binaries);
        if (blocks.isNotEmpty) {
          chapters.add(ReflowChapter(index: 0, title: title, blocks: blocks));
          toc.add(ReflowTocEntry(title: title, chapterIndex: 0));
        }
      } else {
        for (final sec in sections) {
          final blocks = _parseSectionBlocks(sec, binaries);
          if (blocks.isEmpty) continue;
          final secTitle = _firstText(sec, 'title') ?? '${chapters.length + 1}';
          final idx = chapters.length;
          chapters.add(
            ReflowChapter(index: idx, title: secTitle, blocks: blocks),
          );
          toc.add(ReflowTocEntry(title: secTitle, chapterIndex: idx));
        }
      }
    }

    return ReflowDocument(
      format: BookFormat.fb2,
      title: title,
      author: author,
      language: lang,
      isRtl: isRtl,
      coverBytes: coverBytes,
      chapters: chapters,
      toc: toc,
    );
  }

  static List<ReflowBlock> _parseSectionBlocks(
    XmlElement parent,
    Map<String, Uint8List> binaries,
  ) {
    final out = <ReflowBlock>[];
    for (final child in parent.childElements) {
      final name = child.name.local;
      if (name == 'title') {
        final t = _clean(child.innerText);
        if (t.isNotEmpty) out.add(HeadingBlock(text: t, level: 2));
      } else if (name == 'subtitle') {
        final t = _clean(child.innerText);
        if (t.isNotEmpty) out.add(HeadingBlock(text: t, level: 3));
      } else if (name == 'p') {
        final t = _clean(child.innerText);
        if (t.isNotEmpty) out.add(ParagraphBlock(spans: [ReflowTextSpan(t)]));
      } else if (name == 'cite' || name == 'epigraph') {
        final t = _clean(child.innerText);
        if (t.isNotEmpty) out.add(QuoteBlock(text: t));
      } else if (name == 'empty-line') {
        out.add(const DividerBlock());
      } else if (name == 'image') {
        final href =
            child.getAttribute('l:href') ?? child.getAttribute('xlink:href');
        if (href != null && href.startsWith('#')) {
          final bytes = binaries[href.substring(1)];
          if (bytes != null && bytes.isNotEmpty) {
            out.add(ImageBlock(bytes: bytes));
          }
        }
      } else if (name == 'section' || name == 'poem' || name == 'stanza') {
        out.addAll(_parseSectionBlocks(child, binaries));
      }
    }
    return out;
  }

  static String? _firstText(XmlElement? parent, String local) {
    if (parent == null) return null;
    for (final el in parent.childElements) {
      if (el.name.local == local) {
        final t = _clean(el.innerText);
        if (t.isNotEmpty) return t;
      }
    }
    return null;
  }

  static String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
}
