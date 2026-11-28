import 'dart:io';

import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../errors/obd_exception.dart';

/// Mengelola izin runtime Bluetooth Classic pada Android 12+ dan Android <= 11.
class BluetoothPermissionService {
  const BluetoothPermissionService();

  /// Memastikan seluruh izin yang dibutuhkan untuk scan & koneksi Bluetooth Classic tersedia.
  /// Melempar [ObdPermissionException] jika izin ditolak.
  Future<void> ensureBluetoothPermissions() async {
    if (!Platform.isAndroid) {
      return;
    }

    // Cek dan minta izin via permission_handler untuk kontrol pesan error yang jelas.
    final statuses = await <Permission>[
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();

    final connectStatus = statuses[Permission.bluetoothConnect];
    final scanStatus = statuses[Permission.bluetoothScan];

    // Pada Android <= 11, Permission.bluetoothConnect/Scan bisa berstatus granted otomatis
    // namun pemindaian perangkat baru tetap memerlukan izin lokasi.
    if (connectStatus?.isPermanentlyDenied == true ||
        scanStatus?.isPermanentlyDenied == true) {
      throw const ObdPermissionException(
        'Izin Bluetooth ditolak permanen. Aktifkan izin Perangkat Sekitar (Nearby Devices) di Pengaturan Aplikasi.',
        isPermanentlyDenied: true,
      );
    }

    if (connectStatus?.isDenied == true || scanStatus?.isDenied == true) {
      throw const ObdPermissionException(
        'Izin Bluetooth diperlukan untuk mencari dan terhubung ke adaptor ELM327.',
      );
    }

    // Fallback check melalui plugin untuk memastikan kompatibilitas Android <= 11 (Lokasi).
    final pluginGranted =
        await FlutterBluetoothSerial.instance.ensurePermissions();
    if (!pluginGranted) {
      final locationStatus = await Permission.locationWhenInUse.request();
      if (locationStatus.isPermanentlyDenied) {
        throw const ObdPermissionException(
          'Izin Lokasi ditolak permanen. Android versi lama memerlukan izin Lokasi untuk memindai perangkat Bluetooth.',
          isPermanentlyDenied: true,
        );
      }
      if (!locationStatus.isGranted) {
        throw const ObdPermissionException(
          'Izin Bluetooth / Lokasi belum diberikan.',
        );
      }
    }
  }

  Future<bool> openSystemSettings() => openAppSettings();
}
