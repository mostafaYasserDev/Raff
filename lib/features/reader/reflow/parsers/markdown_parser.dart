import 'dart:typed_data';

import 'package:raff/features/reader/reflow/models/reflow_document.dart';
import 'package:raff/features/reader/reflow/parsers/txt_parser.dart';

/// Lightweight pure-Dart Markdown parser outputting unified [ReflowBlock]s.
/// Supports headings (`#..######`), blockquotes, lists, fenced code blocks,
/// horizontal rules, and inline `**bold**`, `*italic*`, `` `code` ``.
class MarkdownParser {
  const MarkdownParser._();

  static ReflowDocument parse(
    Uint8List bytes, {
    required String fallbackTitle,
  }) {
    final raw = TxtParser.decodeSmart(bytes)
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final isRtl = detectTextIsRtl(raw);
    final lines = raw.split('\n');

    final chapters = <ReflowChapter>[];
    final toc = <ReflowTocEntry>[];
    var currentBlocks = <ReflowBlock>[];
    var currentTitle = fallbackTitle;
    var docTitle = fallbackTitle;
    var inCode = false;
    final codeBuf = StringBuffer();
    final paraBuf = <String>[];

    void flushParagraph() {
      if (paraBuf.isEmpty) return;
      final joined = paraBuf.join(' ').trim();
      paraBuf.clear();
      if (joined.isNotEmpty) {
        currentBlocks.add(ParagraphBlock(spans: _parseInlineSpans(joined)));
      }
    }

    void flushChapter() {
      flushParagraph();
      if (currentBlocks.isEmpty) return;
      final idx = chapters.length;
      chapters.add(
        ReflowChapter(index: idx, title: currentTitle, blocks: currentBlocks),
      );
      toc.add(ReflowTocEntry(title: currentTitle, chapterIndex: idx));
      currentBlocks = [];
    }

    for (final line in lines) {
      if (line.trimLeft().startsWith('```')) {
        flushParagraph();
        if (inCode) {
          currentBlocks.add(CodeBlock(code: codeBuf.toString().trimRight()));
          codeBuf.clear();
          inCode = false;
        } else {
          inCode = true;
        }
        continue;
      }
      if (inCode) {
        codeBuf.writeln(line);
        continue;
      }

      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        flushParagraph();
        continue;
      }
      if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
        flushParagraph();
        currentBlocks.add(const DividerBlock());
        continue;
      }

      final hMatch = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(trimmed);
      if (hMatch != null) {
        flushParagraph();
        final level = hMatch.group(1)!.length;
        final text = hMatch.group(2)!.trim();
        if (level == 1 && docTitle == fallbackTitle && chapters.isEmpty) {
          docTitle = text;
        }
        if (level <= 2 && currentBlocks.length >= 2) {
          flushChapter();
          currentTitle = text;
        } else if (currentBlocks.isEmpty) {
          currentTitle = text;
        }
        currentBlocks.add(HeadingBlock(text: text, level: level));
        continue;
      }

      if (trimmed.startsWith('>')) {
        flushParagraph();
        final quote = trimmed.replaceFirst(RegExp(r'^>\s?'), '').trim();
        if (quote.isNotEmpty) currentBlocks.add(QuoteBlock(text: quote));
        continue;
      }

      final ulMatch = RegExp(r'^[-*+]\s+(.+)$').firstMatch(trimmed);
      if (ulMatch != null) {
        flushParagraph();
        currentBlocks.add(ListItemBlock(text: ulMatch.group(1)!.trim()));
        continue;
      }

      final olMatch = RegExp(r'^(\d+\.)\s+(.+)$').firstMatch(trimmed);
      if (olMatch != null) {
        flushParagraph();
        currentBlocks.add(
          ListItemBlock(
            marker: olMatch.group(1)!,
            text: olMatch.group(2)!.trim(),
          ),
        );
        continue;
      }

      paraBuf.add(trimmed);
    }

    if (inCode && codeBuf.isNotEmpty) {
      currentBlocks.add(CodeBlock(code: codeBuf.toString().trimRight()));
    }
    flushChapter();

    return ReflowDocument(
      format: BookFormat.md,
      title: docTitle,
      isRtl: isRtl,
      chapters: chapters,
      toc: toc,
    );
  }

  static List<ReflowTextSpan> _parseInlineSpans(String input) {
    final spans = <ReflowTextSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)');
    int lastEnd = 0;
    for (final m in pattern.allMatches(input)) {
      if (m.start > lastEnd) {
        spans.add(ReflowTextSpan(input.substring(lastEnd, m.start)));
      }
      final token = m.group(0)!;
      if (token.startsWith('**')) {
        spans.add(
          ReflowTextSpan(token.substring(2, token.length - 2), bold: true),
        );
      } else if (token.startsWith('*')) {
        spans.add(
          ReflowTextSpan(token.substring(1, token.length - 1), italic: true),
        );
      } else if (token.startsWith('`')) {
        spans.add(
          ReflowTextSpan(token.substring(1, token.length - 1), code: true),
        );
      }
      lastEnd = m.end;
    }
    if (lastEnd < input.length) {
      spans.add(ReflowTextSpan(input.substring(lastEnd)));
    }
    return spans.isEmpty ? [ReflowTextSpan(input)] : spans;
  }
}
