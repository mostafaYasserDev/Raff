import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:raff/features/reader/reflow/models/reflow_document.dart';
import 'package:xml/xml.dart';

/// Pure-Dart EPUB 2 & 3 parser inspired by `epub_rtl`:
/// - Reads `META-INF/container.xml` and OPF manifest/spine
/// - Extracts title, author, language, cover image, and TOC (`nav.xhtml` or `toc.ncx`)
/// - Detects RTL from `page-progression-direction="rtl"` or book language
/// - Converts XHTML chapters into clean unified [ReflowBlock] lists with embedded images
class EpubParser {
  const EpubParser._();

  static ImportedBookMeta extractMetadata(Uint8List bytes) {
    try {
      final doc = parse(bytes, includeChapters: false);
      return ImportedBookMeta(
        title: doc.title.trim().isEmpty ? null : doc.title.trim(),
        author: doc.author?.trim().isEmpty == true ? null : doc.author?.trim(),
        pageCount: doc.toc.isNotEmpty ? doc.toc.length : doc.chapters.length,
        coverBytes: doc.coverBytes,
        isRtl: doc.isRtl,
      );
    } catch (_) {
      return const ImportedBookMeta();
    }
  }

  static ReflowDocument parse(
    Uint8List bytes, {
    String fallbackTitle = 'EPUB',
    bool includeChapters = true,
  }) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final fileMap = <String, ArchiveFile>{};
    for (final f in archive.files) {
      if (f.isFile) {
        fileMap[_normalizeZipPath(f.name)] = f;
      }
    }

    // 1. Locate OPF package path from META-INF/container.xml
    String? opfPath;
    final containerFile = _lookupFile(fileMap, 'META-INF/container.xml');
    if (containerFile != null) {
      final xmlText = _decodeBytesUtf8(containerFile.readBytes());
      final doc = XmlDocument.parse(xmlText);
      final rootfile = doc.findAllElements('rootfile').firstOrNull;
      opfPath = rootfile?.getAttribute('full-path');
    }
    opfPath ??= fileMap.keys.firstWhere(
      (k) => k.toLowerCase().endsWith('.opf'),
      orElse: () => throw const FormatException('Invalid EPUB: OPF not found'),
    );

    final opfFile = _lookupFile(fileMap, opfPath);
    if (opfFile == null) {
      throw FormatException('Invalid EPUB: missing $opfPath');
    }
    final opfDir = p.posix.dirname(_normalizeZipPath(opfPath));
    final opfDoc = XmlDocument.parse(_decodeBytesUtf8(opfFile.readBytes()));

    // 2. Metadata
    final title = _firstElementText(opfDoc, 'title') ?? fallbackTitle;
    final author = _firstElementText(opfDoc, 'creator');
    final language = _firstElementText(opfDoc, 'language')?.toLowerCase();

    final spineEl = _findByLocalName(opfDoc, 'spine').firstOrNull;
    final ppd = spineEl?.getAttribute('page-progression-direction');
    final isRtl =
        ppd == 'rtl' ||
        (ppd == null &&
            ((language?.startsWith('ar') ?? false) ||
                (language?.startsWith('fa') ?? false) ||
                (language?.startsWith('ur') ?? false) ||
                (language?.startsWith('he') ?? false) ||
                detectTextIsRtl(title)));

    // 3. Manifest
    final manifestById =
        <String, ({String href, String? mediaType, String? properties})>{};
    String? coverId;
    for (final meta in _findByLocalName(opfDoc, 'meta')) {
      if (meta.getAttribute('name') == 'cover') {
        coverId = meta.getAttribute('content');
      }
    }
    for (final item in _findByLocalName(opfDoc, 'item')) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id == null || href == null) continue;
      final props = item.getAttribute('properties');
      final mediaType = item.getAttribute('media-type');
      manifestById[id] = (href: href, mediaType: mediaType, properties: props);
      if (coverId == null && (props?.contains('cover-image') ?? false)) {
        coverId = id;
      }
    }

    // 4. Cover bytes
    Uint8List? coverBytes;
    if (coverId != null && manifestById.containsKey(coverId)) {
      final coverHref = manifestById[coverId]!.href;
      final fullCoverPath = _resolveZipPath(opfDir, coverHref);
      final cf = _lookupFile(fileMap, fullCoverPath);
      if (cf != null) {
        final raw = cf.readBytes();
        if (raw != null && raw.isNotEmpty) {
          coverBytes = Uint8List.fromList(raw);
        }
      }
    }

    // 5. Spine items
    final spineHrefs = <({String href, String fullPath})>[];
    for (final itemref in _findByLocalName(opfDoc, 'itemref')) {
      final idref = itemref.getAttribute('idref');
      if (idref == null) continue;
      final entry = manifestById[idref];
      if (entry == null) continue;
      spineHrefs.add((
        href: entry.href,
        fullPath: _resolveZipPath(opfDir, entry.href),
      ));
    }

    // 6. Navigation / TOC titles (EPUB 3 nav.xhtml -> fallback EPUB 2 toc.ncx)
    final tocTitleByPath = <String, String>{};
    final navEntry = manifestById.values
        .where((e) => e.properties?.contains('nav') ?? false)
        .firstOrNull;
    if (navEntry != null) {
      final navPath = _resolveZipPath(opfDir, navEntry.href);
      final navFile = _lookupFile(fileMap, navPath);
      if (navFile != null) {
        _parseNavXhtml(
          _decodeBytesUtf8(navFile.readBytes()),
          p.posix.dirname(navPath),
          tocTitleByPath,
        );
      }
    }
    if (tocTitleByPath.isEmpty) {
      final ncxId = spineEl?.getAttribute('toc');
      final ncxEntry = ncxId != null
          ? manifestById[ncxId]
          : manifestById.values
                .where((e) => e.mediaType == 'application/x-dtbncx+xml')
                .firstOrNull;
      if (ncxEntry != null) {
        final ncxPath = _resolveZipPath(opfDir, ncxEntry.href);
        final ncxFile = _lookupFile(fileMap, ncxPath);
        if (ncxFile != null) {
          _parseNcx(
            _decodeBytesUtf8(ncxFile.readBytes()),
            p.posix.dirname(ncxPath),
            tocTitleByPath,
          );
        }
      }
    }

    if (!includeChapters) {
      final stubChapters = List<ReflowChapter>.generate(
        spineHrefs.length,
        (i) => ReflowChapter(
          index: i,
          title: tocTitleByPath[spineHrefs[i].fullPath] ?? '${i + 1}',
          blocks: const [],
        ),
      );
      return ReflowDocument(
        format: BookFormat.epub,
        title: title,
        author: author,
        language: language,
        isRtl: isRtl,
        coverBytes: coverBytes,
        chapters: stubChapters,
        toc: [
          for (int i = 0; i < stubChapters.length; i++)
            ReflowTocEntry(title: stubChapters[i].title, chapterIndex: i),
        ],
      );
    }

    // 7. Parse chapters into ReflowBlocks
    final chapters = <ReflowChapter>[];
    final toc = <ReflowTocEntry>[];
    for (int i = 0; i < spineHrefs.length; i++) {
      final item = spineHrefs[i];
      final file = _lookupFile(fileMap, item.fullPath);
      if (file == null) continue;
      final xhtml = _decodeBytesUtf8(file.readBytes());
      final chapDir = p.posix.dirname(item.fullPath);
      final blocks = _parseXhtmlToBlocks(xhtml, chapDir, fileMap);
      if (blocks.isEmpty) continue;

      String chapTitle = tocTitleByPath[item.fullPath] ?? '';
      if (chapTitle.isEmpty) {
        final firstHeading = blocks.whereType<HeadingBlock>().firstOrNull;
        chapTitle = firstHeading?.text.trim() ?? '${chapters.length + 1}';
      }

      final idx = chapters.length;
      chapters.add(
        ReflowChapter(
          index: idx,
          title: chapTitle,
          blocks: blocks,
          id: item.fullPath,
        ),
      );
      toc.add(ReflowTocEntry(title: chapTitle, chapterIndex: idx));
    }

    return ReflowDocument(
      format: BookFormat.epub,
      title: title,
      author: author,
      language: language,
      isRtl: isRtl,
      coverBytes: coverBytes,
      chapters: chapters,
      toc: toc,
    );
  }

  static void _parseNavXhtml(
    String xhtml,
    String baseDir,
    Map<String, String> out,
  ) {
    try {
      final doc = XmlDocument.parse(xhtml);
      for (final a in _findByLocalName(doc, 'a')) {
        final href = a.getAttribute('href');
        final text = _cleanWhitespace(a.innerText);
        if (href == null || text.isEmpty) continue;
        final bareHref = href.split('#').first;
        if (bareHref.isEmpty) continue;
        final full = _resolveZipPath(baseDir, bareHref);
        out.putIfAbsent(full, () => text);
      }
    } catch (_) {}
  }

  static void _parseNcx(
    String xmlText,
    String baseDir,
    Map<String, String> out,
  ) {
    try {
      final doc = XmlDocument.parse(xmlText);
      for (final np in _findByLocalName(doc, 'navPoint')) {
        final label = _findByLocalName(np, 'text').firstOrNull?.innerText ?? '';
        final src = _findByLocalName(
          np,
          'content',
        ).firstOrNull?.getAttribute('src');
        if (src == null) continue;
        final text = _cleanWhitespace(label);
        if (text.isEmpty) continue;
        final bareSrc = src.split('#').first;
        final full = _resolveZipPath(baseDir, bareSrc);
        out.putIfAbsent(full, () => text);
      }
    } catch (_) {}
  }

  static List<ReflowBlock> _parseXhtmlToBlocks(
    String xhtml,
    String chapterDir,
    Map<String, ArchiveFile> fileMap,
  ) {
    XmlDocument doc;
    try {
      doc = XmlDocument.parse(xhtml);
    } catch (_) {
      // Lenient fallback: strip XML tags for malformed HTML-only chapters
      final plain = _cleanWhitespace(
        xhtml
            .replaceAll(
              RegExp(r'<script[\s\S]*?</script>', caseSensitive: false),
              '',
            )
            .replaceAll(
              RegExp(r'<style[\s\S]*?</style>', caseSensitive: false),
              '',
            )
            .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
            .replaceAll(
              RegExp(r'</(p|div|h[1-6]|li)>', caseSensitive: false),
              '\n\n',
            )
            .replaceAll(RegExp(r'<[^>]+>'), ''),
      );
      if (plain.isEmpty) return const [];
      return plain
          .split('\n\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .map((e) => ParagraphBlock(spans: [ReflowTextSpan(e)]))
          .toList();
    }

    final body = _findByLocalName(doc, 'body').firstOrNull ?? doc.rootElement;
    final out = <ReflowBlock>[];
    _walkElement(body, chapterDir, fileMap, out);
    return out;
  }

  static void _walkElement(
    XmlElement el,
    String chapterDir,
    Map<String, ArchiveFile> fileMap,
    List<ReflowBlock> out,
  ) {
    final name = el.name.local.toLowerCase();
    if (name == 'script' || name == 'style' || name == 'head') return;

    if (RegExp(r'^h[1-6]$').hasMatch(name)) {
      final text = _cleanWhitespace(el.innerText);
      if (text.isNotEmpty) {
        out.add(HeadingBlock(text: text, level: int.parse(name[1])));
      }
      return;
    }

    if (name == 'blockquote') {
      final text = _cleanWhitespace(el.innerText);
      if (text.isNotEmpty) out.add(QuoteBlock(text: text));
      return;
    }

    if (name == 'hr') {
      out.add(const DividerBlock());
      return;
    }

    if (name == 'img' || name == 'image') {
      final src =
          el.getAttribute('src') ??
          el.getAttribute('xlink:href') ??
          el.getAttribute('href');
      if (src != null && src.isNotEmpty) {
        final full = _resolveZipPath(chapterDir, src);
        final imgFile = _lookupFile(fileMap, full);
        if (imgFile != null) {
          final raw = imgFile.readBytes();
          if (raw != null && raw.isNotEmpty) {
            out.add(ImageBlock(bytes: Uint8List.fromList(raw)));
          }
        }
      }
      return;
    }

    if (name == 'li') {
      final text = _cleanWhitespace(el.innerText);
      if (text.isNotEmpty) out.add(ListItemBlock(text: text));
      return;
    }

    if (name == 'pre') {
      final code = el.innerText.trimRight();
      if (code.trim().isNotEmpty) out.add(CodeBlock(code: code));
      return;
    }

    if (name == 'table') {
      final rows = <List<String>>[];
      for (final tr in _findByLocalName(el, 'tr')) {
        final cells = <String>[];
        for (final cell in tr.childElements) {
          final cn = cell.name.local.toLowerCase();
          if (cn == 'td' || cn == 'th') {
            cells.add(_cleanWhitespace(cell.innerText));
          }
        }
        if (cells.isNotEmpty) rows.add(cells);
      }
      if (rows.isNotEmpty) out.add(TableBlock(rows: rows));
      return;
    }

    if (name == 'p') {
      final spans = <ReflowTextSpan>[];
      _collectSpans(el, spans, chapterDir, fileMap, out);
      final combined = spans.map((s) => s.text).join().trim();
      if (combined.isNotEmpty) {
        out.add(ParagraphBlock(spans: spans));
      }
      return;
    }

    for (final child in el.childElements) {
      _walkElement(child, chapterDir, fileMap, out);
    }
  }

  static void _collectSpans(
    XmlNode node,
    List<ReflowTextSpan> spans,
    String chapterDir,
    Map<String, ArchiveFile> fileMap,
    List<ReflowBlock> out, {
    bool bold = false,
    bool italic = false,
    bool underline = false,
    bool code = false,
  }) {
    if (node is XmlText) {
      final t = node.value.replaceAll(RegExp(r'\s+'), ' ');
      if (t.isNotEmpty) {
        spans.add(
          ReflowTextSpan(
            t,
            bold: bold,
            italic: italic,
            underline: underline,
            code: code,
          ),
        );
      }
      return;
    }
    if (node is XmlElement) {
      final n = node.name.local.toLowerCase();
      if (n == 'br') {
        spans.add(const ReflowTextSpan('\n'));
        return;
      }
      if (n == 'img') {
        final src = node.getAttribute('src');
        if (src != null) {
          final imgFile = _lookupFile(
            fileMap,
            _resolveZipPath(chapterDir, src),
          );
          final raw = imgFile?.readBytes();
          if (raw != null && raw.isNotEmpty) {
            out.add(ImageBlock(bytes: Uint8List.fromList(raw)));
          }
        }
        return;
      }
      final nextBold = bold || n == 'b' || n == 'strong';
      final nextItalic = italic || n == 'i' || n == 'em';
      final nextUnderline = underline || n == 'u';
      final nextCode = code || n == 'code';
      for (final child in node.children) {
        _collectSpans(
          child,
          spans,
          chapterDir,
          fileMap,
          out,
          bold: nextBold,
          italic: nextItalic,
          underline: nextUnderline,
          code: nextCode,
        );
      }
    }
  }

  static String? _firstElementText(XmlDocument doc, String localName) {
    for (final el in _findByLocalName(doc, localName)) {
      final t = _cleanWhitespace(el.innerText);
      if (t.isNotEmpty) return t;
    }
    return null;
  }

  static Iterable<XmlElement> _findByLocalName(XmlNode node, String local) {
    return node.descendants.whereType<XmlElement>().where(
      (e) => e.name.local.toLowerCase() == local.toLowerCase(),
    );
  }

  static String _normalizeZipPath(String raw) {
    final decoded = Uri.decodeFull(raw.replaceAll('\\', '/'));
    return p.posix.normalize(decoded).replaceFirst(RegExp(r'^/+'), '');
  }

  static String _resolveZipPath(String baseDir, String relative) {
    if (relative.startsWith('/')) return _normalizeZipPath(relative);
    final dir = baseDir == '.' ? '' : baseDir;
    return _normalizeZipPath(p.posix.join(dir, relative));
  }

  static ArchiveFile? _lookupFile(
    Map<String, ArchiveFile> map,
    String targetPath,
  ) {
    final norm = _normalizeZipPath(targetPath);
    if (map.containsKey(norm)) return map[norm];
    final lower = norm.toLowerCase();
    for (final e in map.entries) {
      if (e.key.toLowerCase() == lower) return e.value;
    }
    return null;
  }

  static String _decodeBytesUtf8(List<int>? bytes) {
    if (bytes == null || bytes.isEmpty) return '';
    return utf8.decode(bytes, allowMalformed: true);
  }

  static String _cleanWhitespace(String input) {
    return input.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
