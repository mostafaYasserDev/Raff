import 'dart:convert';
import 'dart:typed_data';

import 'package:raff/features/reader/reflow/models/reflow_document.dart';

/// Pure-Dart TXT parser with automatic UTF-8 & Windows-1256 (Arabic) decoding
/// and smart Arabic/English chapter heading detection.
class TxtParser {
  const TxtParser._();

  // Windows-1256 (Arabic) mapping table for bytes 0x80..0xFF.
  static const List<int> _win1256 = [
    0x20AC,
    0x067E,
    0x201A,
    0x0192,
    0x201E,
    0x2026,
    0x2020,
    0x2021,
    0x02C6,
    0x2030,
    0x0679,
    0x2039,
    0x0152,
    0x0686,
    0x0698,
    0x0688,
    0x06AF,
    0x2018,
    0x2019,
    0x201C,
    0x201D,
    0x2022,
    0x2013,
    0x2014,
    0x06A9,
    0x2122,
    0x0691,
    0x203A,
    0x0153,
    0x200C,
    0x200D,
    0x06BA,
    0x00A0,
    0x060C,
    0x00A2,
    0x00A3,
    0x00A4,
    0x00A5,
    0x00A6,
    0x00A7,
    0x00A8,
    0x00A9,
    0x06BE,
    0x00AB,
    0x00AC,
    0x00AD,
    0x00AE,
    0x00AF,
    0x00B0,
    0x00B1,
    0x00B2,
    0x00B3,
    0x00B4,
    0x00B5,
    0x00B6,
    0x00B7,
    0x00B8,
    0x00B9,
    0x061B,
    0x00BB,
    0x00BC,
    0x00BD,
    0x00BE,
    0x061F,
    0x06C1,
    0x0621,
    0x0622,
    0x0623,
    0x0624,
    0x0625,
    0x0626,
    0x0627,
    0x0628,
    0x0629,
    0x062A,
    0x062B,
    0x062C,
    0x062D,
    0x062E,
    0x062F,
    0x0630,
    0x0631,
    0x0632,
    0x0633,
    0x0634,
    0x0635,
    0x0636,
    0x00D7,
    0x0637,
    0x0638,
    0x0639,
    0x063A,
    0x0640,
    0x0641,
    0x0642,
    0x0643,
    0x00E0,
    0x0644,
    0x00E2,
    0x0645,
    0x0646,
    0x0647,
    0x0648,
    0x00E7,
    0x00E8,
    0x00E9,
    0x00EA,
    0x00EB,
    0x0649,
    0x064A,
    0x00EE,
    0x00EF,
    0x064B,
    0x064C,
    0x064D,
    0x064E,
    0x00F4,
    0x064F,
    0x0650,
    0x00F7,
    0x0651,
    0x00F9,
    0x0652,
    0x00FB,
    0x00FC,
    0x200E,
    0x200F,
    0x06D2,
  ];

  static String decodeSmart(Uint8List bytes) {
    // Strip UTF-8 BOM if present
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return utf8.decode(bytes.sublist(3), allowMalformed: true);
    }
    try {
      return utf8.decode(bytes, allowMalformed: false);
    } catch (_) {
      // Fallback: Windows-1256 (very common in legacy Arabic TXT novels)
      final codes = List<int>.generate(bytes.length, (i) {
        final b = bytes[i];
        return b < 0x80 ? b : _win1256[b - 0x80];
      });
      return String.fromCharCodes(codes);
    }
  }

  static final RegExp _chapterPattern = RegExp(
    r'^(الفصل|الباب|الجزء|المقدمة|الخاتمة|Chapter|Part|Book|Prologue|Epilogue)(?:\s|$|:|-|\d)',
    caseSensitive: false,
  );

  static ReflowDocument parse(
    Uint8List bytes, {
    required String fallbackTitle,
  }) {
    final raw = decodeSmart(bytes)
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final isRtl = detectTextIsRtl(raw);
    final lines = raw.split('\n');

    final chapters = <ReflowChapter>[];
    final toc = <ReflowTocEntry>[];
    var currentBlocks = <ReflowBlock>[];
    var currentTitle = fallbackTitle;
    var paraBuf = <String>[];

    void flushParagraph() {
      if (paraBuf.isEmpty) return;
      final text = paraBuf.join('\n').trim();
      paraBuf = [];
      if (text.isNotEmpty) {
        currentBlocks.add(ParagraphBlock(spans: [ReflowTextSpan(text)]));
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
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        flushParagraph();
        continue;
      }
      if (trimmed.length <= 72 && _chapterPattern.hasMatch(trimmed)) {
        flushParagraph();
        if (currentBlocks.isNotEmpty) {
          flushChapter();
        }
        currentTitle = trimmed;
        currentBlocks.add(HeadingBlock(text: trimmed, level: 2));
        continue;
      }
      paraBuf.add(trimmed);
    }
    flushChapter();

    return ReflowDocument(
      format: BookFormat.txt,
      title: fallbackTitle,
      isRtl: isRtl,
      chapters: chapters,
      toc: toc,
    );
  }
}
