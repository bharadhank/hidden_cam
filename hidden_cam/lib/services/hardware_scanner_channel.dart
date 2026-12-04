import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

class HardwareScannerChannel {
  static const MethodChannel _channel =
      MethodChannel('com.example.hidden_cam/hardware_scanner');

  static bool get isAndroidPlatform => !kIsWeb && Platform.isAndroid;

  static Future<Map<String, dynamic>> getCameraCapabilities() async {
    if (!isAndroidPlatform) {
      return {
        'hasCamera': false,
        'hasFlash': false,
        'hasFrontCamera': false,
        'hasMonochromeSensor': false,
        'cameraCount': 0,
      };
    }
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('getCameraCapabilities')
          .timeout(const Duration(seconds: 4));
      return result ?? <String, dynamic>{'hasCamera': false};
    } on MissingPluginException {
      return {'hasCamera': false, 'hasFlash': false};
    } catch (e) {
      return {'hasCamera': false, 'hasFlash': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> getSensorCapabilities() async {
    if (!isAndroidPlatform) {
      return {'hasMagnetometer': false};
    }
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('getSensorCapabilities')
          .timeout(const Duration(seconds: 4));
      return result ?? <String, dynamic>{'hasMagnetometer': false};
    } on MissingPluginException {
      return {'hasMagnetometer': false};
    } catch (e) {
      return {'hasMagnetometer': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> scanLocalNetwork() async {
    if (!isAndroidPlatform) {
      return {
        'status': 'unsupported',
        'message': 'Local Wi-Fi/mDNS network discovery requires Android.',
        'devices': const [],
      };
    }
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('scanLocalNetwork')
          .timeout(const Duration(seconds: 13));
      return result ??
          {
            'status': 'failed',
            'message': 'No response from network scanner.',
            'devices': const [],
          };
    } on MissingPluginException {
      return {
        'status': 'unsupported',
        'message': 'Network scanner plugin is unavailable in this environment.',
        'devices': const [],
      };
    } catch (e) {
      return {
        'status': 'failed',
        'message': 'Network scan error or timeout: $e',
        'devices': const [],
      };
    }
  }

  static Future<Map<String, dynamic>> scanBluetoothDevices() async {
    if (!isAndroidPlatform) {
      return {
        'status': 'unsupported',
        'message': 'Bluetooth Low Energy scanning requires Android.',
        'devices': const [],
      };
    }
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('scanBluetoothDevices')
          .timeout(const Duration(seconds: 10));
      return result ??
          {
            'status': 'failed',
            'message': 'No response from Bluetooth scanner.',
            'devices': const [],
          };
    } on MissingPluginException {
      return {
        'status': 'unsupported',
        'message': 'Bluetooth scanner plugin is unavailable in this environment.',
        'devices': const [],
      };
    } catch (e) {
      return {
        'status': 'failed',
        'message': 'Bluetooth scan error or timeout: $e',
        'devices': const [],
      };
    }
  }
}
