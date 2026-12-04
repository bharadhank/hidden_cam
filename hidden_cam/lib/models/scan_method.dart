import 'package:flutter/material.dart';

enum ScanMethodType {
  multiSpectrum,
  cameraFlashlight,
  infraredCheck,
  magneticSensor,
  wifiBluetooth,
}

class ScanMethod {
  final ScanMethodType type;
  final String title;
  final String subtitle;
  final IconData icon;
  final String canDetect;
  final String cannotDetect;
  final String estimatedDuration;
  final bool isRecommended;

  const ScanMethod({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.canDetect,
    required this.cannotDetect,
    required this.estimatedDuration,
    this.isRecommended = false,
  });

  static const List<ScanMethod> availableMethods = [
    ScanMethod(
      type: ScanMethodType.multiSpectrum,
      title: 'Full Multi-Spectrum Check',
      subtitle:
          'Runs Camera + Flashlight, Infrared, Magnetic Sensor, and Wi-Fi + Bluetooth checks.',
      icon: Icons.radar,
      canDetect:
          'Optical glints (visual), IR dots (camera-dependent), magnetic field shifts, and local Wi-Fi/BLE devices.',
      cannotDetect:
          'Shielded offline hardware, weak IR blocked by IR-cut filters, or non-emitting objects.',
      estimatedDuration: 'Guided (~20–30s)',
      isRecommended: true,
    ),
    ScanMethod(
      type: ScanMethodType.cameraFlashlight,
      title: 'Camera + Flashlight Check',
      subtitle:
          'Live camera preview with flashlight control to visually inspect surfaces for curved lens glints.',
      icon: Icons.flashlight_on_outlined,
      canDetect:
          'Direct light reflections on curved glass surfaces when sweeping slowly across objects.',
      cannotDetect:
          'Reflections alone do not confirm a camera — mirrors, screws, and glossy finishes also reflect light.',
      estimatedDuration: 'Interactive',
    ),
    ScanMethod(
      type: ScanMethodType.infraredCheck,
      title: 'Infrared (IR) Check',
      subtitle:
          'Camera-based inspection in dim light where the device camera sensor can see near-IR LEDs.',
      icon: Icons.visibility_outlined,
      canDetect:
          'Bright near-IR night-vision emitters if your camera lens lacks a strict IR-cut filter.',
      cannotDetect:
          'Many rear phone cameras block IR light completely; non-IR cameras emit no IR glow.',
      estimatedDuration: 'Interactive',
    ),
    ScanMethod(
      type: ScanMethodType.magneticSensor,
      title: 'Magnetic Sensor Check',
      subtitle:
          'Measures live magnetic flux (µT) using the phone magnetometer to spot strong field variations.',
      icon: Icons.explore_outlined,
      canDetect:
          'Notable localized magnetic variations near speakers, magnets, or powered electronic coils.',
      cannotDetect:
          'Magnetic changes are NOT proof of a camera; latches, speakers, metal frames, and chargers trigger shifts.',
      estimatedDuration: '~6 seconds',
    ),
    ScanMethod(
      type: ScanMethodType.wifiBluetooth,
      title: 'Wi-Fi + Bluetooth Check',
      subtitle:
          'Discovers active local network hosts/services and nearby BLE beacons with your permission.',
      icon: Icons.wifi_tethering,
      canDetect:
          'Local Wi-Fi mDNS services, active LAN hosts, and nearby BLE advertisements with signal strength.',
      cannotDetect:
          'Ordinary smart TVs, routers, or phones are normal devices — offline SD-card cameras are invisible here.',
      estimatedDuration: '~8 seconds',
    ),
  ];
}
