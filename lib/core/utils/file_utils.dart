import 'dart:io';

import 'package:crypto/crypto.dart';

class FileUtils {
  const FileUtils._();

  /// Computes a fast, low-memory content fingerprint using file size + first
  /// 64KB + last 64KB so even huge 300MB PDFs hash instantaneously on weak phones.
  static Future<String> computeFastHash(File file) async {
    final length = await file.length();
    final raf = await file.open(mode: FileMode.read);
    try {
      const chunkSize = 65536;
      final head = await raf.read(length < chunkSize ? length : chunkSize);
      List<int> tail = const [];
      if (length > chunkSize * 2) {
        await raf.setPosition(length - chunkSize);
        tail = await raf.read(chunkSize);
      }
      final combined = <int>[
        ...length.toString().codeUnits,
        ...head,
        ...tail,
      ];
      return sha256.convert(combined).toString();
    } finally {
      await raf.close();
    }
  }

  static String formatBytes(int bytes, {bool isArabic = true}) {
    if (bytes < 1024) return isArabic ? '$bytes بايت' : '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) {
      return isArabic
          ? '${kb.toStringAsFixed(1)} ك.ب'
          : '${kb.toStringAsFixed(1)} KB';
    }
    final mb = kb / 1024;
    return isArabic
        ? '${mb.toStringAsFixed(1)} م.ب'
        : '${mb.toStringAsFixed(1)} MB';
  }

  static String cleanBookTitleFromPath(String filePath) {
    final sep = Platform.pathSeparator;
    final name = filePath.split(sep).last;
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    return base.replaceAll('_', ' ').replaceAll('-', ' ').trim();
  }
}
