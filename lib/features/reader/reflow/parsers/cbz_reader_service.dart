import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:raff/features/reader/reflow/models/reflow_document.dart';

/// Lazy CBZ (Comic Book ZIP) reader service.
/// Decodes only the directory listing up front and inflates requested pages
/// on demand so even 300 MB comics stay light on RAM.
class CbzArchiveHandle {
  CbzArchiveHandle._(this._archive, this.pageNames);

  final Archive _archive;
  final List<String> pageNames;

  int get pageCount => pageNames.length;

  Uint8List? readPageBytes(int index) {
    if (index < 0 || index >= pageNames.length) return null;
    final target = pageNames[index];
    final file = _archive.findFile(target);
    if (file == null) return null;
    final raw = file.readBytes();
    if (raw == null || raw.isEmpty) return null;
    return Uint8List.fromList(raw);
  }
}

class CbzReaderService {
  const CbzReaderService._();

  static const Set<String> _imageExts = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
  };

  static bool _isImageEntry(ArchiveFile f) {
    if (!f.isFile) return false;
    final lower = f.name.toLowerCase();
    if (lower.startsWith('__macosx/')) return false;
    return _imageExts.any(lower.endsWith);
  }

  static int _naturalCompare(String a, String b) {
    final reg = RegExp(r'(\d+|\D+)');
    final ma = reg.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
    final mb = reg.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
    final len = ma.length < mb.length ? ma.length : mb.length;
    for (int i = 0; i < len; i++) {
      final na = int.tryParse(ma[i]);
      final nb = int.tryParse(mb[i]);
      if (na != null && nb != null) {
        final cmp = na.compareTo(nb);
        if (cmp != 0) return cmp;
      } else {
        final cmp = ma[i].compareTo(mb[i]);
        if (cmp != 0) return cmp;
      }
    }
    return ma.length.compareTo(mb.length);
  }

  static CbzArchiveHandle open(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final names = archive.files.where(_isImageEntry).map((f) => f.name).toList()
      ..sort(_naturalCompare);
    return CbzArchiveHandle._(archive, names);
  }

  static ImportedBookMeta extractMetadata(Uint8List bytes) {
    try {
      final handle = open(bytes);
      return ImportedBookMeta(
        pageCount: handle.pageCount,
        coverBytes: handle.pageCount > 0 ? handle.readPageBytes(0) : null,
      );
    } catch (_) {
      return const ImportedBookMeta();
    }
  }
}
