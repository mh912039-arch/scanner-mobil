/// Representasi perangkat Bluetooth Classic (domain-level, bebas dependensi plugin).
class ObdDevice {
  const ObdDevice({
    required this.address,
    required this.name,
    this.isBonded = false,
  });

  final String address;
  final String name;
  final bool isBonded;

  /// Menandai perangkat yang kemungkinan besar merupakan dongle OBD-II / ELM327.
  bool get looksLikeObdAdapter {
    final upper = name.toUpperCase();
    return upper.contains('OBD') ||
        upper.contains('ELM') ||
        upper.contains('V-LINK') ||
        upper.contains('VGATE') ||
        upper.contains('KONNWEI');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ObdDevice &&
          runtimeType == other.runtimeType &&
          address == other.address;

  @override
  int get hashCode => address.hashCode;
}
