class ImageAnalysisResult {
  const ImageAnalysisResult({
    required this.ocrText,
    required this.category,
    required this.condition,
    required this.serialNumber,
    required this.imei,
    required this.licensePlate,
    required this.checklist,
    required this.latencyMs,
  });

  final String ocrText;
  final String category;
  final String condition;
  final String serialNumber;
  final String imei;
  final String licensePlate;
  final List<String> checklist;
  final int latencyMs;

  factory ImageAnalysisResult.fromJson(Map<String, dynamic> json) {
    final extractedFields = (json['extracted_fields'] as Map<String, dynamic>? ?? {});
    final suggestions = (json['suggestions'] as Map<String, dynamic>? ?? {});
    final ocr = (json['ocr'] as Map<String, dynamic>? ?? {});

    return ImageAnalysisResult(
      ocrText: (ocr['text'] as String?) ?? '',
      category: (suggestions['category'] as String?) ?? 'OTHER',
      condition: (suggestions['condition'] as String?) ?? 'USED',
      serialNumber: (extractedFields['serial_number'] as String?) ?? '',
      imei: (extractedFields['imei'] as String?) ?? '',
      licensePlate: (extractedFields['license_plate'] as String?) ?? '',
      checklist: (suggestions['checklist'] as List<dynamic>? ?? [])
          .map((item) => item.toString())
          .toList(),
      latencyMs: (json['latency_ms'] as int?) ?? 0,
    );
  }
}
