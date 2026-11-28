import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/obd_providers.dart';
import 'dashboard_page.dart';
import 'debug_terminal_page.dart';
import 'dtc_diagnostics_page.dart';
import 'logs_export_page.dart';
import 'tb_relearn_page.dart';

/// Kerangka navigasi utama aplikasi dengan 5 tab Pro + peringatan keselamatan berkendara.
class MainShellPage extends ConsumerStatefulWidget {
  const MainShellPage({super.key});

  @override
  ConsumerState<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends ConsumerState<MainShellPage> {
  int _currentIndex = 4; // Mulai di Terminal/Koneksi agar pengguna langsung hubungkan dongle atau Mode Demo.
  bool _safetyDialogShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_safetyDialogShown && mounted) {
        _safetyDialogShown = true;
        _showDrivingSafetyDialog();
      }
    });
  }

  Future<void> _showDrivingSafetyDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.shield_outlined, color: Color(0xFFFBBF24)),
              SizedBox(width: 8),
              Expanded(child: Text('Peringatan Keselamatan Berkendara')),
            ],
          ),
          content: const Text(
            'Demi keselamatan di jalan raya:\n\n'
            '• Jangan mengoperasikan menu diagnosa, TB Relearn, atau menekan Reset ECU saat mobil sedang melaju.\n'
            '• Hentikan kendaraan di tempat aman sebelum menghubungkan adaptor ELM327 atau meninjau layar scanner.\n'
            '• Aplikasi ini 100% berjalan offline dan hanya membaca data standar OBD-II (tidak melakukan remapping ECU).',
            style: TextStyle(height: 1.45),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Saya Mengerti'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDemoActive = ref.watch(
      obdTerminalProvider.select((s) => s.isDemoModeActive),
    );

    final pages = [
      DashboardPage(
        onGoToConnectionTab: () => setState(() => _currentIndex = 4),
      ),
      const DtcDiagnosticsPage(),
      TbRelearnPage(
        onGoToConnectionTab: () => setState(() => _currentIndex = 4),
      ),
      const LogsExportPage(),
      const DebugTerminalPage(),
    ];

    return Scaffold(
      body: Column(
        children: [
          if (isDemoActive)
            Material(
              color: const Color(0xFF78350F),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.science_outlined,
                        size: 16,
                        color: Color(0xFFFDE68A),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'MODE SIMULASI / DEMO AKTIF — Data sensor & DTC bukan dari mobil asli',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFFDE68A),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            ref.read(obdTerminalProvider.notifier).disconnect(),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Keluar Demo',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.speed_outlined),
            selectedIcon: Icon(Icons.speed),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.car_repair_outlined),
            selectedIcon: Icon(Icons.car_repair),
            label: 'Diagnosa',
          ),
          NavigationDestination(
            icon: Icon(Icons.build_circle_outlined),
            selectedIcon: Icon(Icons.build_circle),
            label: 'Relearn',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.terminal_outlined),
            selectedIcon: Icon(Icons.terminal),
            label: 'Terminal',
          ),
        ],
      ),
    );
  }
}
