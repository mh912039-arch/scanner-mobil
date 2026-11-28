import 'package:flutter/material.dart';

import '../../domain/models/obd_connection_state.dart';

/// Banner ringkas status koneksi ELM327 dengan aksi cepat Reconnect / Pengaturan Izin.
class ConnectionStatusBanner extends StatelessWidget {
  const ConnectionStatusBanner({
    super.key,
    required this.connectionState,
    required this.lastError,
    required this.canReconnect,
    required this.permissionPermanentlyDenied,
    required this.onReconnect,
    required this.onOpenSettings,
    this.isDemoMode = false,
  });

  final ObdConnectionState connectionState;
  final String? lastError;
  final bool canReconnect;
  final bool permissionPermanentlyDenied;
  final VoidCallback onReconnect;
  final VoidCallback onOpenSettings;
  final bool isDemoMode;

  @override
  Widget build(BuildContext context) {
    final showDemoStyling = isDemoMode && connectionState.isActiveConnection;
    final statusStyle = showDemoStyling
        ? const _StatusVisual(
            icon: Icons.science_outlined,
            accentColor: Color(0xFFFBBF24),
            backgroundColor: Color(0xFF2D1E07),
            borderColor: Color(0xFFD97706),
          )
        : _resolveStyle(connectionState);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: statusStyle.backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: statusStyle.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusStyle.icon, size: 18, color: statusStyle.accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  showDemoStyling
                      ? '${connectionState.labelId} (Simulasi)'
                      : connectionState.labelId,
                  style: TextStyle(
                    color: statusStyle.accentColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              if (showDemoStyling)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF78350F),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFFF59E0B)),
                  ),
                  child: const Text(
                    'DEMO',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFDE68A),
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              if (connectionState == ObdConnectionState.connecting ||
                  connectionState == ObdConnectionState.initializing)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: statusStyle.accentColor,
                  ),
                ),
              if (canReconnect &&
                  (connectionState == ObdConnectionState.disconnected ||
                      connectionState == ObdConnectionState.error))
                TextButton.icon(
                  onPressed: onReconnect,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Reconnect'),
                  style: TextButton.styleFrom(
                    foregroundColor: statusStyle.accentColor,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          if (lastError != null) ...[
            const SizedBox(height: 6),
            Text(
              lastError!,
              style: const TextStyle(
                color: Color(0xFFFCA5A5),
                fontSize: 12,
                height: 1.35,
              ),
            ),
            if (permissionPermanentlyDenied) ...[
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(Icons.settings, size: 15),
                label: const Text('Buka Pengaturan Izin'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFDE68A),
                  side: const BorderSide(color: Color(0xFFF59E0B)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  _StatusVisual _resolveStyle(ObdConnectionState state) {
    switch (state) {
      case ObdConnectionState.initialized:
        return const _StatusVisual(
          icon: Icons.check_circle_outline,
          accentColor: Color(0xFF34D399),
          backgroundColor: Color(0xFF06281E),
          borderColor: Color(0xFF065F46),
        );
      case ObdConnectionState.connected:
      case ObdConnectionState.connecting:
      case ObdConnectionState.initializing:
        return const _StatusVisual(
          icon: Icons.sync,
          accentColor: Color(0xFF38BDF8),
          backgroundColor: Color(0xFF082032),
          borderColor: Color(0xFF0369A1),
        );
      case ObdConnectionState.error:
        return const _StatusVisual(
          icon: Icons.error_outline,
          accentColor: Color(0xFFF87171),
          backgroundColor: Color(0xFF2B0F13),
          borderColor: Color(0xFF991B1B),
        );
      case ObdConnectionState.disconnected:
        return const _StatusVisual(
          icon: Icons.link_off,
          accentColor: Color(0xFF94A3B8),
          backgroundColor: Color(0xFF1E293B),
          borderColor: Color(0xFF334155),
        );
    }
  }
}

class _StatusVisual {
  const _StatusVisual({
    required this.icon,
    required this.accentColor,
    required this.backgroundColor,
    required this.borderColor,
  });

  final IconData icon;
  final Color accentColor;
  final Color backgroundColor;
  final Color borderColor;
}
