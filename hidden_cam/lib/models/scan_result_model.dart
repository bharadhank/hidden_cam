import 'dart:convert';
import 'check_execution_result.dart';

enum ScanResultType {
  normal,
  possibleIndicator,
  unableToConfirm,
}

class ScanResultModel {
  final String id;
  final DateTime timestamp;
  final ScanResultType type;
  final String methodTitle;
  final String location;
  final String? deviceName;
  final String? signalDbm;
  final String? frequencyBand;
  final String? detailsNotes;
  final String? approximateArea;
  final bool isDemo;
  final List<CheckExecutionResult> checkResults;

  const ScanResultModel({
    required this.id,
    required this.timestamp,
    required this.type,
    required this.methodTitle,
    required this.location,
    this.deviceName,
    this.signalDbm,
    this.frequencyBand,
    this.detailsNotes,
    this.approximateArea,
    this.isDemo = false,
    this.checkResults = const [],
  });

  bool get isFlagged => type == ScanResultType.possibleIndicator;
  bool get isClean => type == ScanResultType.normal;
  bool get isInconclusive => type == ScanResultType.unableToConfirm;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'timestamp': timestamp.toIso8601String(),
      'type': type.name,
      'methodTitle': methodTitle,
      'location': location,
      'deviceName': deviceName,
      'signalDbm': signalDbm,
      'frequencyBand': frequencyBand,
      'detailsNotes': detailsNotes,
      'approximateArea': approximateArea,
      'isDemo': isDemo,
      'checkResults': checkResults.map((c) => c.toMap()).toList(),
    };
  }

  factory ScanResultModel.fromMap(Map<String, dynamic> map) {
    final rawChecks = map['checkResults'];
    final parsedChecks = <CheckExecutionResult>[];
    if (rawChecks is List) {
      for (final item in rawChecks) {
        if (item is Map<String, dynamic>) {
          parsedChecks.add(CheckExecutionResult.fromMap(item));
        } else if (item is Map) {
          parsedChecks.add(
            CheckExecutionResult.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return ScanResultModel(
      id: map['id'] ?? '',
      timestamp: DateTime.tryParse(map['timestamp'] ?? '') ?? DateTime.now(),
      type: ScanResultType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => ScanResultType.unableToConfirm,
      ),
      methodTitle: map['methodTitle'] ?? 'Device Check',
      location: map['location'] ?? 'Current Space',
      deviceName: map['deviceName'],
      signalDbm: map['signalDbm'],
      frequencyBand: map['frequencyBand'],
      detailsNotes: map['detailsNotes'],
      approximateArea: map['approximateArea'],
      isDemo: map['isDemo'] ?? false,
      checkResults: parsedChecks,
    );
  }

  String toJson() => json.encode(toMap());

  factory ScanResultModel.fromJson(String source) =>
      ScanResultModel.fromMap(json.decode(source));

  static List<ScanResultModel> get initialSampleHistory => [
        ScanResultModel(
          id: 'SL-8042',
          timestamp: DateTime.now().subtract(const Duration(minutes: 18)),
          type: ScanResultType.normal,
          methodTitle: 'Magnetic Sensor Check',
          location: 'Sample Entry (Demo)',
          detailsNotes:
              'Example baseline entry: 44.2 µT baseline, Δ 2.1 µT variation.',
          isDemo: true,
        ),
        ScanResultModel(
          id: 'SL-8041',
          timestamp: DateTime.now().subtract(const Duration(hours: 3, minutes: 20)),
          type: ScanResultType.possibleIndicator,
          methodTitle: 'Full Multi-Spectrum Check',
          location: 'Sample Entry (Demo)',
          deviceName: 'Sample flagged observation',
          signalDbm: '-68 dBm',
          frequencyBand: '2.4 GHz',
          approximateArea: 'Immediate vicinity',
          detailsNotes:
              'Example indicator record from starter history.',
          isDemo: true,
        ),
        ScanResultModel(
          id: 'SL-8022',
          timestamp: DateTime.now().subtract(const Duration(days: 2, hours: 4)),
          type: ScanResultType.unableToConfirm,
          methodTitle: 'Wi-Fi + Bluetooth Check',
          location: 'Sample Entry (Demo)',
          detailsNotes:
              'Example inconclusive check when permissions were unavailable.',
          isDemo: true,
        ),
      ];
}
