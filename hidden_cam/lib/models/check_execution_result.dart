import 'dart:convert';

enum CheckExecutionStatus {
  completedNormal,
  indicatorNoted,
  unavailable,
  permissionDenied,
  failed,
  skipped,
}

extension CheckExecutionStatusLabel on CheckExecutionStatus {
  String get label {
    switch (this) {
      case CheckExecutionStatus.completedNormal:
        return 'Completed';
      case CheckExecutionStatus.indicatorNoted:
        return 'Needs Look';
      case CheckExecutionStatus.unavailable:
        return 'Unavailable';
      case CheckExecutionStatus.permissionDenied:
        return 'Permission Denied';
      case CheckExecutionStatus.failed:
        return 'Failed';
      case CheckExecutionStatus.skipped:
        return 'Skipped';
    }
  }

  bool get didComplete =>
      this == CheckExecutionStatus.completedNormal ||
      this == CheckExecutionStatus.indicatorNoted;
}

class DiscoveredDeviceInfo {
  final String name;
  final String address;
  final String category;
  final String? signalInfo;
  final bool isStreamingService;

  const DiscoveredDeviceInfo({
    required this.name,
    required this.address,
    required this.category,
    this.signalInfo,
    this.isStreamingService = false,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'address': address,
        'category': category,
        'signalInfo': signalInfo,
        'isStreamingService': isStreamingService,
      };

  factory DiscoveredDeviceInfo.fromMap(Map<String, dynamic> map) {
    return DiscoveredDeviceInfo(
      name: (map['name'] ?? 'Unknown device').toString(),
      address: (map['address'] ?? '').toString(),
      category: (map['category'] ?? 'Device').toString(),
      signalInfo: map['signalInfo']?.toString(),
      isStreamingService: map['isStreamingService'] == true,
    );
  }
}

class CheckExecutionResult {
  final String checkId;
  final String title;
  final CheckExecutionStatus status;
  final String summary;
  final String? limitationNote;
  final Map<String, String> readings;
  final List<DiscoveredDeviceInfo> discoveredDevices;

  const CheckExecutionResult({
    required this.checkId,
    required this.title,
    required this.status,
    required this.summary,
    this.limitationNote,
    this.readings = const {},
    this.discoveredDevices = const [],
  });

  Map<String, dynamic> toMap() => {
        'checkId': checkId,
        'title': title,
        'status': status.name,
        'summary': summary,
        'limitationNote': limitationNote,
        'readings': readings,
        'discoveredDevices': discoveredDevices.map((d) => d.toMap()).toList(),
      };

  factory CheckExecutionResult.fromMap(Map<String, dynamic> map) {
    final rawReadings = map['readings'];
    final parsedReadings = <String, String>{};
    if (rawReadings is Map) {
      rawReadings.forEach((k, v) {
        parsedReadings[k.toString()] = v.toString();
      });
    }

    final rawDevices = map['discoveredDevices'];
    final parsedDevices = <DiscoveredDeviceInfo>[];
    if (rawDevices is List) {
      for (final item in rawDevices) {
        if (item is Map<String, dynamic>) {
          parsedDevices.add(DiscoveredDeviceInfo.fromMap(item));
        } else if (item is Map) {
          parsedDevices.add(
            DiscoveredDeviceInfo.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return CheckExecutionResult(
      checkId: (map['checkId'] ?? '').toString(),
      title: (map['title'] ?? 'Device Check').toString(),
      status: CheckExecutionStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => CheckExecutionStatus.unavailable,
      ),
      summary: (map['summary'] ?? '').toString(),
      limitationNote: map['limitationNote']?.toString(),
      readings: parsedReadings,
      discoveredDevices: parsedDevices,
    );
  }

  String toJson() => json.encode(toMap());
}
