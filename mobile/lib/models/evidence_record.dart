class EvidenceRecord {
  final String category;
  final String brand;
  final String modelName;
  final String serialNumber;
  final String imei;
  final String licensePlate;
  final String condition;
  final String responsibleTeam;
  final String narrative;

  const EvidenceRecord({
    required this.category,
    required this.brand,
    required this.modelName,
    required this.serialNumber,
    required this.imei,
    required this.licensePlate,
    required this.condition,
    required this.responsibleTeam,
    required this.narrative,
  });

  Map<String, dynamic> toJson() {
    return {
      'category': category,
      'brand': brand,
      'model_name': modelName,
      'serial_number': serialNumber,
      'imei': imei,
      'license_plate': licensePlate,
      'condition': condition,
      'responsible_team': responsibleTeam,
      'narrative': narrative,
    };
  }
}
