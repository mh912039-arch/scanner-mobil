/// Status satu monitor uji emisi / I/M Readiness (`0101`).
class ReadinessMonitorItem {
  const ReadinessMonitorItem({
    required this.name,
    required this.supported,
    required this.completed,
  });

  final String name;
  final bool supported;
  final bool completed;

  String get statusLabelId {
    if (!supported) return 'Tidak Didukung';
    return completed ? 'Siap' : 'Belum Siap';
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'supported': supported,
        'completed': completed,
      };

  factory ReadinessMonitorItem.fromJson(Map<String, dynamic> json) {
    return ReadinessMonitorItem(
      name: json['name'] as String? ?? '-',
      supported: json['supported'] as bool? ?? false,
      completed: json['completed'] as bool? ?? false,
    );
  }
}

/// Hasil pembacaan I/M Readiness Status dari PID `0101`.
class ImReadinessStatus {
  const ImReadinessStatus({
    required this.milOn,
    required this.dtcCount,
    required this.isDiesel,
    required this.monitors,
  });

  final bool milOn;
  final int dtcCount;
  final bool isDiesel;
  final List<ReadinessMonitorItem> monitors;

  int get supportedCount => monitors.where((m) => m.supported).length;

  int get completedCount =>
      monitors.where((m) => m.supported && m.completed).length;

  int get incompleteCount =>
      monitors.where((m) => m.supported && !m.completed).length;

  Map<String, dynamic> toJson() => {
        'mil_on': milOn,
        'dtc_count': dtcCount,
        'is_diesel': isDiesel,
        'monitors': monitors.map((m) => m.toJson()).toList(),
      };

  factory ImReadinessStatus.fromJson(Map<String, dynamic> json) {
    final rawMonitors = json['monitors'] as List<dynamic>? ?? const [];
    return ImReadinessStatus(
      milOn: json['mil_on'] as bool? ?? false,
      dtcCount: (json['dtc_count'] as num?)?.toInt() ?? 0,
      isDiesel: json['is_diesel'] as bool? ?? false,
      monitors: rawMonitors
          .whereType<Map<String, dynamic>>()
          .map(ReadinessMonitorItem.fromJson)
          .toList(),
    );
  }
}
