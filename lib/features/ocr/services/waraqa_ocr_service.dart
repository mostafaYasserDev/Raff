import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

class OcrResult {
  const OcrResult({
    required this.text,
    required this.confidence,
    required this.durationMs,
    required this.lineCount,
  });

  final String text;
  final double confidence;
  final int durationMs;
  final int lineCount;
}

/// Offline Arabic OCR engine powered by Waraqa (`ieasybooks/waraqa`, Apache-2.0)
/// via `flutter_onnxruntime`. Runs 100% locally on CPU without any API keys.
/// Embedded fallback copy of Waraqa v1's 223-character CTC alphabet
/// (used when platform ONNX Runtime wrappers omit custom metadata maps).
const List<String> kWaraqaV1Alphabet = [
  ' ',
  'ا',
  'ی',
  'ر',
  'د',
  'ن',
  'ه',
  'م',
  'و',
  'ب',
  'ت',
  'ک',
  'س',
  'ش',
  'ل',
  'ز',
  '\u200c',
  '.',
  'گ',
  'ف',
  'خ',
  'ق',
  'ع',
  '،',
  'ج',
  'آ',
  'ح',
  'پ',
  'چ',
  'ط',
  'ص',
  ':',
  'غ',
  '«',
  '»',
  'ذ',
  'ض',
  'ظ',
  '؟',
  'ث',
  'ئ',
  'ِ',
  'e',
  'ً',
  '*',
  '-',
  '!',
  ')',
  '(',
  'a',
  '؛',
  'i',
  'n',
  'o',
  'ژ',
  '۱',
  '\u0654',
  'r',
  't',
  '1',
  'َ',
  '"',
  's',
  'ـ',
  'أ',
  'l',
  '2',
  'ّ',
  '۲',
  ',',
  '0',
  'ُ',
  'c',
  '۰',
  '۳',
  'd',
  '3',
  'h',
  '۹',
  'u',
  'ؤ',
  '9',
  '۵',
  'm',
  '۴',
  '5',
  '4',
  '۸',
  'ْ',
  'g',
  '6',
  '۶',
  'p',
  '۷',
  '8',
  '7',
  'y',
  'f',
  'S',
  'A',
  'ء',
  'P',
  'C',
  'b',
  '/',
  'M',
  'v',
  'w',
  'T',
  'k',
  'B',
  'D',
  'R',
  'I',
  'ة',
  '–',
  'E',
  '_',
  '[',
  ']',
  'L',
  'N',
  'H',
  'F',
  'G',
  'W',
  'J',
  '•',
  'O',
  '”',
  '“',
  'إ',
  ';',
  'K',
  'x',
  'z',
  '…',
  'V',
  'U',
  '—',
  "'",
  '=',
  'Y',
  '&',
  '+',
  'ٌ',
  '%',
  'j',
  '’',
  '←',
  'q',
  'Q',
  'Z',
  '·',
  'X',
  '#',
  'é',
  '{',
  '}',
  'ٍ',
  '‘',
  '|',
  '?',
  '\$',
  '`',
  '>',
  '×',
  '@',
  '٬',
  '٪',
  '›',
  '٫',
  'ü',
  '‹',
  '\\',
  '^',
  'о',
  'è',
  '<',
  'ö',
  'ä',
  'ك',
  'ي',
  'ى',
  'ٱ',
  '٠',
  '١',
  '٢',
  '٣',
  '٤',
  '٥',
  '٦',
  '٧',
  '٨',
  '٩',
  'ٰ',
  'ٓ',
  'ٕ',
  'ٖ',
  'ٗ',
  'ۡ',
  '۟',
  'ۥ',
  'ۦ',
  '﴾',
  '﴿',
  'ﷺ',
  'ﷻ',
  '۝',
  '۞',
  '۩',
  'ؐ',
  'ؑ',
  'ؒ',
  'ؓ',
  '٭',
  '؍',
  '؞',
  '~',
  '§',
  '÷',
  '±',
  '°',
];

class WaraqaOcrService {
  OrtSession? _session;
  String? _loadedModelPath;
  List<String> _alphabet = const [];
  int _lineHeight = 64;
  int _maxWidth = 2048;

  static const int _padRight = 16;

  Future<void> _ensureLoaded(String modelPath) async {
    if (_session != null && _loadedModelPath == modelPath) return;
    await dispose();
    final ort = OnnxRuntime();
    final session = await ort.createSession(
      modelPath,
      options: OrtSessionOptions(intraOpNumThreads: 2),
    );
    final meta = await session.getMetadata();
    final rawAlpha = meta.customMetadataMap['alphabet'];
    if (rawAlpha != null && rawAlpha.isNotEmpty) {
      _alphabet = (jsonDecode(rawAlpha) as List)
          .map((e) => e.toString())
          .toList(growable: false);
    } else {
      // Some desktop/mobile ONNX Runtime wrappers omit customMetadataMap.
      _alphabet = kWaraqaV1Alphabet;
    }
    _lineHeight =
        int.tryParse(meta.customMetadataMap['line_height'] ?? '') ?? 64;
    _maxWidth = int.tryParse(meta.customMetadataMap['max_width'] ?? '') ?? 2048;
    _session = session;
    _loadedModelPath = modelPath;
  }

  /// Groups normalized highlight rects into visual lines sorted top-to-bottom,
  /// and sorts segments inside each line right-to-left (Arabic RTL reading order).
  static List<List<Rect>> sortAndGroupHighlightRects(List<Rect> rects) {
    final valid = rects
        .where((r) => r.width > 0.001 && r.height > 0.001)
        .toList(growable: false);
    if (valid.isEmpty) return const [];

    final byTop = [...valid]..sort((a, b) => a.top.compareTo(b.top));
    final lines = <List<Rect>>[];

    for (final rect in byTop) {
      var placed = false;
      for (final line in lines) {
        final lineTop = line.map((e) => e.top).reduce(math.min);
        final lineBottom = line.map((e) => e.bottom).reduce(math.max);
        final overlapTop = math.max(lineTop, rect.top);
        final overlapBottom = math.min(lineBottom, rect.bottom);
        final overlap = math.max(0.0, overlapBottom - overlapTop);
        final minHeight = math.min(lineBottom - lineTop, rect.height);
        if (minHeight > 0 && (overlap / minHeight) >= 0.45) {
          line.add(rect);
          placed = true;
          break;
        }
      }
      if (!placed) lines.add([rect]);
    }

    lines.sort((a, b) {
      final topA = a.map((e) => e.top).reduce(math.min);
      final topB = b.map((e) => e.top).reduce(math.min);
      return topA.compareTo(topB);
    });

    for (final line in lines) {
      line.sort((a, b) => b.right.compareTo(a.right));
    }
    return lines;
  }

  /// Recognizes one or multiple printed Arabic lines from a PNG/JPEG clip.
  /// When [highlightRects] (normalized `[0..1]` inside the clip) are provided,
  /// OCR runs **only** on those cropped highlighted regions in RTL reading order.
  Future<OcrResult> recognizeClipPng({
    required Uint8List pngBytes,
    required String modelPath,
    List<Rect>? highlightRects,
  }) async {
    final sw = Stopwatch()..start();
    await _ensureLoaded(modelPath);

    final decoded = img.decodeImage(pngBytes);
    if (decoded == null) {
      return OcrResult(
        text: '',
        confidence: 0,
        durationMs: sw.elapsedMilliseconds,
        lineCount: 0,
      );
    }

    final gray = img.grayscale(decoded);
    final outLines = <String>[];
    final confs = <double>[];

    final grouped = (highlightRects != null && highlightRects.isNotEmpty)
        ? sortAndGroupHighlightRects(highlightRects)
        : const <List<Rect>>[];

    if (grouped.isNotEmpty) {
      const padPx = 4;
      for (final lineRects in grouped) {
        final segTexts = <String>[];
        for (final r in lineRects) {
          final x0 = ((r.left * gray.width).floor() - padPx).clamp(
            0,
            gray.width - 1,
          );
          final y0 = ((r.top * gray.height).floor() - padPx).clamp(
            0,
            gray.height - 1,
          );
          final x1 = ((r.right * gray.width).ceil() + padPx).clamp(
            x0 + 1,
            gray.width,
          );
          final y1 = ((r.bottom * gray.height).ceil() + padPx).clamp(
            y0 + 1,
            gray.height,
          );
          final crop = img.copyCrop(
            gray,
            x: x0,
            y: y0,
            width: x1 - x0,
            height: y1 - y0,
          );
          final (segLines, segConfs) = await _recognizeImageBands(crop);
          if (segLines.isNotEmpty) {
            segTexts.add(segLines.join(' '));
            confs.addAll(segConfs);
          }
        }
        final joined = segTexts.join(' ').trim();
        if (joined.isNotEmpty) outLines.add(joined);
      }
    } else {
      final (allLines, allConfs) = await _recognizeImageBands(gray);
      outLines.addAll(allLines);
      confs.addAll(allConfs);
    }

    sw.stop();
    final avgConf = confs.isEmpty
        ? 0.0
        : confs.reduce((a, b) => a + b) / confs.length;
    return OcrResult(
      text: outLines.join('\n'),
      confidence: avgConf,
      durationMs: sw.elapsedMilliseconds,
      lineCount: outLines.length,
    );
  }

  Future<(List<String>, List<double>)> _recognizeImageBands(
    img.Image gray,
  ) async {
    final bands = splitLineBands(gray);
    final outLines = <String>[];
    final confs = <double>[];

    for (final (y0, y1) in bands) {
      final lineImg = img.copyCrop(
        gray,
        x: 0,
        y: y0,
        width: gray.width,
        height: y1 - y0,
      );
      final prepared = _prepareLineTensor(lineImg);
      if (prepared == null) continue;

      final (tensor, shape, validW) = prepared;
      final imgVal = await OrtValue.fromList(tensor, shape);
      final wVal = await OrtValue.fromList(Int64List.fromList([validW]), [1]);

      try {
        final outputs = await _session!.run({'image': imgVal, 'widths': wVal});
        final logprobsVal = outputs['logprobs'];
        final lengthsVal = outputs['lengths'];
        if (logprobsVal == null || lengthsVal == null) continue;

        try {
          final flat = await logprobsVal.asFlattenedList();
          final lenList = await lengthsVal.asList();
          final seqLen = lenList.isNotEmpty
              ? (lenList.first as num).toInt()
              : 0;
          final classes = _alphabet.length + 1;
          final (visual, conf) = _greedyCtcDecode(
            flat,
            seqLen: seqLen,
            classes: classes,
            alphabet: _alphabet,
          );
          final logical = logicalFromVisual(visual.trim());
          if (logical.trim().isNotEmpty) {
            outLines.add(logical.trim());
            confs.add(conf);
          }
        } finally {
          for (final v in outputs.values) {
            await v.dispose();
          }
        }
      } finally {
        await imgVal.dispose();
        await wVal.dispose();
      }
    }
    return (outLines, confs);
  }

  /// Prepares one grayscale line image to match Waraqa's exact spec:
  /// tight ink crop -> height 64 -> `1.0 - gray/255.0` -> `PAD_RIGHT=16` -> multiple of 4.
  (Float32List, List<int>, int)? _prepareLineTensor(img.Image line) {
    final w = line.width;
    final h = line.height;
    var minX = w;
    var maxX = -1;
    var minY = h;
    var maxY = -1;

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final lum = line.getPixel(x, y).r;
        if (lum < 228) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
    if (maxX <= minX || maxY <= minY) return null;

    final y0 = math.max(0, minY - 4);
    final y1 = math.min(h, maxY + 5);
    final x0 = math.max(0, minX - 6);
    final x1 = math.min(w, maxX + 7);
    final cropped = img.copyCrop(
      line,
      x: x0,
      y: y0,
      width: x1 - x0,
      height: y1 - y0,
    );

    final newW = ((cropped.width * (_lineHeight / cropped.height)).round())
        .clamp(8, _maxWidth);
    final resized = img.copyResize(
      cropped,
      width: newW,
      height: _lineHeight,
      interpolation: img.Interpolation.cubic,
    );

    final padW = ((newW + _padRight + 3) ~/ 4) * 4;
    final tensor = Float32List(_lineHeight * padW);
    for (var y = 0; y < _lineHeight; y++) {
      final rowOff = y * padW;
      for (var x = 0; x < newW; x++) {
        tensor[rowOff + x] = 1.0 - (resized.getPixel(x, y).r / 255.0);
      }
    }
    return (tensor, [1, 1, _lineHeight, padW], newW);
  }

  /// Splits a multi-line grayscale clip into vertical `(y0, y1)` line bands
  /// using horizontal ink projection.
  static List<(int, int)> splitLineBands(img.Image gray) {
    final w = gray.width;
    final h = gray.height;
    if (w <= 0 || h <= 0) return const [];

    final rowInk = List<int>.filled(h, 0);
    for (var y = 0; y < h; y++) {
      var count = 0;
      for (var x = 0; x < w; x++) {
        if (gray.getPixel(x, y).r < 200) count++;
      }
      rowInk[y] = count;
    }

    final threshold = math.max(2, (w * 0.004).round());
    final rawBands = <(int, int)>[];
    int? start;
    for (var y = 0; y < h; y++) {
      if (rowInk[y] >= threshold) {
        start ??= y;
      } else if (start != null) {
        rawBands.add((start, y));
        start = null;
      }
    }
    if (start != null) rawBands.add((start, h));
    if (rawBands.isEmpty) return [(0, h)];

    // Merge tiny vertical gaps caused by Arabic floating tashkeel/dots
    final merged = <(int, int)>[rawBands.first];
    for (final band in rawBands.skip(1)) {
      final prev = merged.last;
      final gap = band.$1 - prev.$2;
      if (gap <= 7 || (band.$2 - band.$1) <= 6) {
        merged[merged.length - 1] = (prev.$1, band.$2);
      } else {
        merged.add(band);
      }
    }

    // Add gentle vertical margin for ascenders/descenders
    return merged
        .map((b) => (math.max(0, b.$1 - 4), math.min(h, b.$2 + 4)))
        .toList(growable: false);
  }

  static (String, double) _greedyCtcDecode(
    List<dynamic> flatLogprobs, {
    required int seqLen,
    required int classes,
    required List<String> alphabet,
  }) {
    final chars = <String>[];
    final confs = <double>[];
    var prev = 0;
    final maxSteps = math.min(seqLen, flatLogprobs.length ~/ classes);
    for (var t = 0; t < maxSteps; t++) {
      final base = t * classes;
      var bestIdx = 0;
      var bestVal = (flatLogprobs[base] as num).toDouble();
      for (var c = 1; c < classes; c++) {
        final v = (flatLogprobs[base + c] as num).toDouble();
        if (v > bestVal) {
          bestVal = v;
          bestIdx = c;
        }
      }
      if (bestIdx != 0 && bestIdx != prev && (bestIdx - 1) < alphabet.length) {
        chars.add(alphabet[bestIdx - 1]);
        confs.add(math.exp(bestVal).clamp(0.0, 1.0));
      } else if (bestIdx != 0 && confs.isNotEmpty) {
        final p = math.exp(bestVal).clamp(0.0, 1.0);
        if (p > confs.last) confs[confs.length - 1] = p;
      }
      prev = bestIdx;
    }
    final avgConf = confs.isEmpty
        ? 0.0
        : confs.reduce((a, b) => a + b) / confs.length;
    return (chars.join(), avgConf);
  }

  /// Converts Waraqa's visual left-to-right output into logical Arabic
  /// reading order while keeping Western (`0-9`) & Arabic-Indic (`٠-٩`) digit
  /// sequences and Latin words in their natural left-to-right order.
  static String logicalFromVisual(String visual) {
    if (visual.isEmpty) return visual;
    final reversed = String.fromCharCodes(visual.runes.toList().reversed);
    // Re-reverse contiguous LTR runs (digits, decimals, Latin words)
    final ltrRun = RegExp(r'[0-9٠-٩A-Za-z]+(?:[.,:/\-][0-9٠-٩A-Za-z]+)*');
    return reversed.replaceAllMapped(ltrRun, (m) {
      final token = m.group(0)!;
      return String.fromCharCodes(token.runes.toList().reversed);
    });
  }

  Future<void> dispose() async {
    final s = _session;
    _session = null;
    _loadedModelPath = null;
    if (s != null) {
      await s.close();
    }
  }
}

final waraqaOcrServiceProvider = Provider<WaraqaOcrService>((ref) {
  final service = WaraqaOcrService();
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});
