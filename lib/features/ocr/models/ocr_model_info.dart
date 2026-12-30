/// Metadata for a downloadable offline Waraqa OCR ONNX model entry.
class OcrModelInfo {
  const OcrModelInfo({
    required this.id,
    required this.version,
    required this.labelAr,
    required this.labelEn,
    required this.descAr,
    required this.descEn,
    required this.fileName,
    required this.sizeBytes,
    required this.url,
    required this.fallbackUrl,
    required this.sha256,
  });

  final String id;
  final String version;
  final String labelAr;
  final String labelEn;
  final String descAr;
  final String descEn;
  final String fileName;
  final int sizeBytes;
  final String url;
  final String fallbackUrl;
  final String sha256;

  String label({required bool isArabic}) => isArabic ? labelAr : labelEn;
  String description({required bool isArabic}) => isArabic ? descAr : descEn;

  factory OcrModelInfo.fromJson(Map<String, dynamic> json) {
    return OcrModelInfo(
      id: (json['id'] as String?) ?? '',
      version: (json['version'] as String?) ?? '1.0.0',
      labelAr: (json['labelAr'] as String?) ?? '',
      labelEn: (json['labelEn'] as String?) ?? '',
      descAr: (json['descAr'] as String?) ?? '',
      descEn: (json['descEn'] as String?) ?? '',
      fileName: (json['fileName'] as String?) ?? 'waraqa.onnx',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      url: (json['url'] as String?) ?? '',
      fallbackUrl: (json['fallbackUrl'] as String?) ?? '',
      sha256: ((json['sha256'] as String?) ?? '').toLowerCase(),
    );
  }

  /// Built-in default entries so OCR stays discoverable even offline before
  /// the first manifest fetch.
  static const List<OcrModelInfo> builtInDefaults = [
    OcrModelInfo(
      id: 'waraqa-v1-int8',
      version: '1.0.0',
      labelAr: 'متوازن وخفيف (INT8)',
      labelEn: 'Balanced & Light (INT8)',
      descAr: 'أسرع وأصغر بـ 40% مع نفس الدقّة العالية للتشكيل والكتب العربية',
      descEn: '40% smaller and faster with matching diacritic accuracy',
      fileName: 'waraqa-v1-int8.onnx',
      sizeBytes: 14430201,
      url: 'https://raffapp.pages.dev/models/waraqa-v1-int8.onnx',
      fallbackUrl: 'https://huggingface.co/ieasybooks-org/waraqa/resolve/main/models/v1-int8.onnx',
      sha256:
          '37acb6288f5d557b0dbf16cbd864baa7aedd6cd10e630fbf8f4f2b5ce5b9f8a6',
    ),
    OcrModelInfo(
      id: 'waraqa-v1-fp16',
      version: '1.0.0',
      labelAr: 'دقّة عالية (FP16)',
      labelEn: 'High Precision (FP16)',
      descAr: 'أوزان FP16 الكاملة — دقة مرجعية للنصوص التراثية الدقيقة',
      descEn: 'Full FP16 weights for archival classical typography',
      fileName: 'waraqa-v1.onnx',
      sizeBytes: 24262301,
      url: 'https://raffapp.pages.dev/models/waraqa-v1.onnx',
      fallbackUrl: 'https://huggingface.co/ieasybooks-org/waraqa/resolve/main/models/v1.onnx',
      sha256:
          '4b365feb518204c465543c94174d839234c07d3f00444d1ed9b7d963ee3b65d5',
    ),
  ];
}

enum OcrDownloadStatus {
  idle,
  checking,
  downloading,
  paused,
  retrying,
  verifying,
  completed,
  failed,
}

class OcrDownloadState {
  const OcrDownloadState({
    this.availableModels = OcrModelInfo.builtInDefaults,
    this.selectedModelId = 'waraqa-v1-int8',
    this.installedModelId,
    this.installedPath,
    this.installedVersion,
    this.installedBytes = 0,
    this.status = OcrDownloadStatus.idle,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.speedBytesPerSec = 0,
    this.retryAttempt = 0,
    this.updateAvailable = false,
    this.errorMessage,
  });

  final List<OcrModelInfo> availableModels;
  final String selectedModelId;
  final String? installedModelId;
  final String? installedPath;
  final String? installedVersion;
  final int installedBytes;
  final OcrDownloadStatus status;
  final int receivedBytes;
  final int totalBytes;
  final double speedBytesPerSec;
  final int retryAttempt;
  final bool updateAvailable;
  final String? errorMessage;

  bool get isReady => installedPath != null && installedPath!.isNotEmpty;

  OcrModelInfo get selectedModel => availableModels.firstWhere(
    (m) => m.id == selectedModelId,
    orElse: () => availableModels.first,
  );

  double get progress {
    if (totalBytes <= 0) return 0;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  bool get isBusy =>
      status == OcrDownloadStatus.checking ||
      status == OcrDownloadStatus.downloading ||
      status == OcrDownloadStatus.retrying ||
      status == OcrDownloadStatus.verifying;

  OcrDownloadState copyWith({
    List<OcrModelInfo>? availableModels,
    String? selectedModelId,
    String? installedModelId,
    String? installedPath,
    String? installedVersion,
    int? installedBytes,
    bool clearInstalled = false,
    OcrDownloadStatus? status,
    int? receivedBytes,
    int? totalBytes,
    double? speedBytesPerSec,
    int? retryAttempt,
    bool? updateAvailable,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OcrDownloadState(
      availableModels: availableModels ?? this.availableModels,
      selectedModelId: selectedModelId ?? this.selectedModelId,
      installedModelId: clearInstalled
          ? null
          : (installedModelId ?? this.installedModelId),
      installedPath: clearInstalled
          ? null
          : (installedPath ?? this.installedPath),
      installedVersion: clearInstalled
          ? null
          : (installedVersion ?? this.installedVersion),
      installedBytes: clearInstalled
          ? 0
          : (installedBytes ?? this.installedBytes),
      status: status ?? this.status,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      retryAttempt: retryAttempt ?? this.retryAttempt,
      updateAvailable: updateAvailable ?? this.updateAvailable,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
