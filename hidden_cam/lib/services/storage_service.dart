import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/scan_result_model.dart';
import '../models/report_issue_model.dart';

class StorageService extends ChangeNotifier {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  SharedPreferences? _prefs;

  Future<void> init({bool forceReload = false}) async {
    if (forceReload || _prefs == null) {
      _prefs = await SharedPreferences.getInstance();
    }
  }

  // Onboarding
  bool get hasCompletedOnboarding =>
      _prefs?.getBool('hasCompletedOnboarding') ?? false;

  Future<void> setCompletedOnboarding(bool value) async {
    await _prefs?.setBool('hasCompletedOnboarding', value);
    notifyListeners();
  }

  // Accessibility & Settings
  bool get isReducedMotion => _prefs?.getBool('isReducedMotion') ?? false;

  Future<void> setReducedMotion(bool value) async {
    await _prefs?.setBool('isReducedMotion', value);
    notifyListeners();
  }

  bool get isAudioCuesEnabled => _prefs?.getBool('isAudioCuesEnabled') ?? true;

  Future<void> setAudioCuesEnabled(bool value) async {
    await _prefs?.setBool('isAudioCuesEnabled', value);
    notifyListeners();
  }

  bool get isHapticEnabled => _prefs?.getBool('isHapticEnabled') ?? true;

  Future<void> setHapticEnabled(bool value) async {
    await _prefs?.setBool('isHapticEnabled', value);
    notifyListeners();
  }

  bool get autoSaveHistory => _prefs?.getBool('autoSaveHistory') ?? true;

  Future<void> setAutoSaveHistory(bool value) async {
    await _prefs?.setBool('autoSaveHistory', value);
    notifyListeners();
  }

  // Scan History
  List<ScanResultModel> getScanHistory() {
    final list = _prefs?.getStringList('scanHistory');
    if (list == null || list.isEmpty) {
      return [];
    }
    final parsed = <ScanResultModel>[];
    for (final item in list) {
      try {
        parsed.add(ScanResultModel.fromJson(item));
      } catch (e) {
        debugPrint('Skipping corrupted scan history item: $e');
      }
    }
    return parsed;
  }

  Future<void> saveScanResult(ScanResultModel result) async {
    final current = getScanHistory();
    current.insert(0, result);
    final stringList = current.map((e) => e.toJson()).toList();
    await _prefs?.setBool('historyCleared', false);
    await _prefs?.setStringList('scanHistory', stringList);
    notifyListeners();
  }

  Future<void> deleteScanResult(String id) async {
    final current = getScanHistory()..removeWhere((item) => item.id == id);
    if (current.isEmpty) {
      await clearScanHistory();
      return;
    }
    final stringList = current.map((e) => e.toJson()).toList();
    await _prefs?.setBool('historyCleared', false);
    await _prefs?.setStringList('scanHistory', stringList);
    notifyListeners();
  }

  Future<void> clearScanHistory() async {
    await _prefs?.setBool('historyCleared', true);
    await _prefs?.setStringList('scanHistory', const []);
    notifyListeners();
  }

  // Reports
  List<ReportIssueModel> getSavedReports() {
    final list = _prefs?.getStringList('savedReports');
    if (list == null || list.isEmpty) return [];
    final parsed = <ReportIssueModel>[];
    for (final item in list) {
      try {
        parsed.add(ReportIssueModel.fromJson(item));
      } catch (e) {
        debugPrint('Skipping corrupted report item: $e');
      }
    }
    return parsed;
  }

  Future<void> saveReport(ReportIssueModel report) async {
    final current = getSavedReports();
    current.insert(0, report);
    final stringList = current.map((e) => e.toJson()).toList();
    await _prefs?.setStringList('savedReports', stringList);
    notifyListeners();
  }

  Future<void> deleteReport(String id) async {
    final current = getSavedReports()..removeWhere((item) => item.id == id);
    final stringList = current.map((e) => e.toJson()).toList();
    await _prefs?.setStringList('savedReports', stringList);
    notifyListeners();
  }

  Future<void> clearAllReports() async {
    await _prefs?.setStringList('savedReports', const []);
    notifyListeners();
  }

  Future<void> clearAllLocalData() async {
    await _prefs?.setBool('historyCleared', true);
    await _prefs?.setStringList('scanHistory', const []);
    await _prefs?.setStringList('savedReports', const []);
    notifyListeners();
  }

  String buildAuditExportText() {
    final scans = getScanHistory();
    final reports = getSavedReports();
    final buffer = StringBuffer()
      ..writeln('SafeLens On-Device Privacy & Scan Summary')
      ..writeln('Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('Scan Records: ${scans.length}')
      ..writeln('Saved Reports: ${reports.length}')
      ..writeln('');

    for (final s in scans) {
      buffer.writeln(
        '- [${s.id}] ${s.timestamp.toIso8601String()} | ${s.methodTitle} | ${s.type.name} | ${s.location}',
      );
      if (s.detailsNotes != null && s.detailsNotes!.isNotEmpty) {
        buffer.writeln('  Notes: ${s.detailsNotes}');
      }
    }
    if (reports.isNotEmpty) {
      buffer.writeln('\nSaved Reports:');
      for (final r in reports) {
        buffer.writeln(
          '- [${r.id}] ${r.timestamp.toIso8601String()} | ${r.noticeType.label} | ${r.location}',
        );
        if (r.notes.isNotEmpty) {
          buffer.writeln('  Notes: ${r.notes}');
        }
      }
    }
    return buffer.toString();
  }
}
