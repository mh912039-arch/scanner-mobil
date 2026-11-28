enum TerminalLogDirection {
  tx,
  rx,
  system,
  error,
}

/// Satu entri log pada Debug Terminal untuk memantau komunikasi mentah ke ELM327/ECU.
class TerminalLogEntry {
  const TerminalLogEntry({
    required this.timestamp,
    required this.direction,
    required this.message,
  });

  final DateTime timestamp;
  final TerminalLogDirection direction;
  final String message;

  String get formattedTime {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    final ms = timestamp.millisecond.toString().padLeft(3, '0');
    return '$h:$m:$s.$ms';
  }
}
