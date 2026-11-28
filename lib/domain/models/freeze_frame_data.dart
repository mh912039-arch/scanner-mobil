/// Data Freeze Frame (OBD-II Mode 02) yang merekam kondisi mesin saat DTC pertama kali muncul.
class FreezeFrameData {
  const FreezeFrameData({
    this.dtcCode,
    this.rpm,
    this.speedKmh,
    this.coolantTempC,
    this.engineLoadPercent,
  });

  final String? dtcCode;
  final double? rpm;
  final int? speedKmh;
  final int? coolantTempC;
  final double? engineLoadPercent;

  bool get hasAnyData =>
      (dtcCode != null && dtcCode!.isNotEmpty) ||
      rpm != null ||
      speedKmh != null ||
      coolantTempC != null ||
      engineLoadPercent != null;

  Map<String, dynamic> toJson() => {
        'dtc_code': dtcCode,
        'rpm': rpm,
        'speed_kmh': speedKmh,
        'coolant_c': coolantTempC,
        'engine_load_pct': engineLoadPercent,
      };

  factory FreezeFrameData.fromJson(Map<String, dynamic> json) {
    return FreezeFrameData(
      dtcCode: json['dtc_code'] as String?,
      rpm: (json['rpm'] as num?)?.toDouble(),
      speedKmh: (json['speed_kmh'] as num?)?.toInt(),
      coolantTempC: (json['coolant_c'] as num?)?.toInt(),
      engineLoadPercent: (json['engine_load_pct'] as num?)?.toDouble(),
    );
  }
}
