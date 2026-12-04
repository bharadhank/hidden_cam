import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/theme/app_colors.dart';
import '../core/constants/app_strings.dart';
import '../services/storage_service.dart';
import '../widgets/rounded_card.dart';
import 'onboarding_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  final StorageService _storage = StorageService();

  late bool _isReducedMotion;
  late bool _isAudioCues;
  late bool _isHaptic;
  late bool _autoSaveHistory;

  PermissionStatus _cameraStatus = PermissionStatus.denied;
  PermissionStatus _bluetoothStatus = PermissionStatus.denied;
  PermissionStatus _networkStatus = PermissionStatus.denied;
  bool _checkingPermissions = false;

  bool get _isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncPreferences();
    _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  void _syncPreferences() {
    _isReducedMotion = _storage.isReducedMotion;
    _isAudioCues = _storage.isAudioCuesEnabled;
    _isHaptic = _storage.isHapticEnabled;
    _autoSaveHistory = _storage.autoSaveHistory;
  }

  Future<void> _confirmClearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Clear All Local Data?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.deepForestGreen,
          ),
        ),
        content: const Text(
          'This removes all saved scan records and documented reports from on-device storage.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.mutedCoral,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _storage.clearAllLocalData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All local scans and reports cleared.')),
      );
    }
  }

  Future<void> _refreshPermissions() async {
    if (_isFlutterTest || (!kIsWeb && !Platform.isAndroid && !Platform.isIOS)) {
      return;
    }
    setState(() => _checkingPermissions = true);
    try {
      final cam = await Permission.camera.status;
      final bt = await Permission.bluetoothScan.status;
      final loc = await Permission.locationWhenInUse.status;
      final nearby = await Permission.nearbyWifiDevices.status;
      if (!mounted) return;
      setState(() {
        _cameraStatus = cam;
        _bluetoothStatus = bt;
        _networkStatus = nearby.isGranted ? nearby : loc;
        _checkingPermissions = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _checkingPermissions = false);
    }
  }

  Future<void> _requestOrOpenSettings(List<Permission> permissions) async {
    if (_isFlutterTest || (!kIsWeb && !Platform.isAndroid && !Platform.isIOS)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Runtime device permissions apply on Android/iOS.'),
        ),
      );
      return;
    }
    try {
      final results = await permissions.request();
      final anyPermanentlyDenied =
          results.values.any((s) => s.isPermanentlyDenied);
      if (anyPermanentlyDenied) {
        await openAppSettings();
      }
      await _refreshPermissions();
    } catch (_) {
      await openAppSettings();
    }
  }

  Future<void> _exportPrivacyLogs() async {
    final scans = _storage.getScanHistory();
    final reports = _storage.getSavedReports();
    final text = _storage.buildAuditExportText();

    await Clipboard.setData(ClipboardData(text: text));
    if (_isHaptic) {
      await HapticFeedback.lightImpact();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copied ${scans.length} scan record(s) and ${reports.length} report(s) to clipboard.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: AppBar(
        title: const Text('Settings & Privacy'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Section 1: Privacy Architecture
              _buildSectionTitle('PRIVACY ARCHITECTURE'),
              RoundedCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSwitchTile(
                      icon: Icons.history_rounded,
                      title: 'Auto-Save Scan History',
                      subtitle:
                          'Store completed scan summaries locally on this phone for later review.',
                      value: _autoSaveHistory,
                      onChanged: (val) async {
                        await _storage.setAutoSaveHistory(val);
                        setState(() => _autoSaveHistory = val);
                      },
                    ),
                    const Divider(height: 1, color: AppColors.outlineLight),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.enhanced_encryption_rounded,
                          size: 20,
                          color: AppColors.naturalTeal,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '100% On-Device Processing',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.deepForestGreen,
                                ),
                              ),
                              Text(
                                'All sensor & camera checks stay in app sandboxed storage. Zero cloud servers.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: const Text(
                            'Always On',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.naturalTeal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Section 2: Sensor & Permissions Manager
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildSectionTitle('DEVICE PERMISSIONS'),
                  if (_checkingPermissions)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                ],
              ),
              RoundedCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildPermissionItem(
                      icon: Icons.camera_alt_outlined,
                      title: 'Camera Access',
                      reason:
                          'Required for optical reflection, flashlight, and IR visual checks.',
                      status: _cameraStatus,
                      onTap: () =>
                          _requestOrOpenSettings([Permission.camera]),
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: AppColors.outlineLight),
                    const SizedBox(height: 12),
                    _buildPermissionItem(
                      icon: Icons.bluetooth_rounded,
                      title: 'Bluetooth & Nearby Devices',
                      reason:
                          'Enables passive discovery of nearby BLE advertisements.',
                      status: _bluetoothStatus,
                      onTap: () => _requestOrOpenSettings([
                        Permission.bluetoothScan,
                        Permission.bluetoothConnect,
                      ]),
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: AppColors.outlineLight),
                    const SizedBox(height: 12),
                    _buildPermissionItem(
                      icon: Icons.wifi_find_rounded,
                      title: 'Local Network & Location',
                      reason:
                          'Used by Android to read Wi-Fi info and discover local LAN devices.',
                      status: _networkStatus,
                      onTap: () => _requestOrOpenSettings([
                        Permission.locationWhenInUse,
                        Permission.nearbyWifiDevices,
                      ]),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Section 3: Accessibility & Motion
              _buildSectionTitle('ACCESSIBILITY & COMFORT'),
              RoundedCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSwitchTile(
                      icon: Icons.motion_photos_off_outlined,
                      title: 'Reduced Motion',
                      subtitle:
                          'Minimizes continuous shield and radar ring animations for visual comfort.',
                      value: _isReducedMotion,
                      onChanged: (val) async {
                        await _storage.setReducedMotion(val);
                        setState(() => _isReducedMotion = val);
                      },
                    ),
                    const Divider(height: 1, color: AppColors.outlineLight),
                    _buildSwitchTile(
                      icon: Icons.volume_up_outlined,
                      title: 'Gentle Audio Guidance',
                      subtitle: 'Subtle system click cues when checks complete.',
                      value: _isAudioCues,
                      onChanged: (val) async {
                        await _storage.setAudioCuesEnabled(val);
                        if (val) {
                          await SystemSound.play(SystemSoundType.click);
                        }
                        setState(() => _isAudioCues = val);
                      },
                    ),
                    const Divider(height: 1, color: AppColors.outlineLight),
                    _buildSwitchTile(
                      icon: Icons.vibration_rounded,
                      title: 'Haptic Guidance',
                      subtitle: 'Soft tactile feedback when completing steps.',
                      value: _isHaptic,
                      onChanged: (val) async {
                        await _storage.setHapticEnabled(val);
                        if (val) {
                          await HapticFeedback.selectionClick();
                        }
                        setState(() => _isHaptic = val);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Section 4: Data Management & Tour
              _buildSectionTitle('DATA & GUIDES'),
              RoundedCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.tour_outlined,
                        color: AppColors.naturalTeal,
                      ),
                      title: const Text(
                        'Replay Onboarding Tour',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.deepForestGreen,
                        ),
                      ),
                      subtitle: const Text(
                        'View the introduction guide again',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const OnboardingScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1, color: AppColors.outlineLight),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.file_download_outlined,
                        color: AppColors.naturalTeal,
                      ),
                      title: const Text(
                        'Export Privacy Logs',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.deepForestGreen,
                        ),
                      ),
                      subtitle: const Text(
                        'Copy offline scan & report summary to clipboard',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _exportPrivacyLogs,
                    ),
                    const Divider(height: 1, color: AppColors.outlineLight),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.mutedCoral,
                      ),
                      title: const Text(
                        'Clear Local History & Reports',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.deepForestGreen,
                        ),
                      ),
                      subtitle: const Text(
                        'Remove all saved scans and reports from this device',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _confirmClearAllData,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Section 5: Responsible Disclosure Disclaimer
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          size: 18,
                          color: AppColors.naturalTeal,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Responsible Detection Disclosure',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepForestGreen,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 6),
                    Text(
                      'SafeLens is designed as a personal privacy and awareness utility. No mobile sensor can guarantee 100% detection of concealed hardware. SafeLens presents indicators for user verification and does not replace professional physical security reviews.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Version info
              const Center(
                child: Text(
                  'SafeLens v${AppStrings.appVersion} • Serene Safeguard Edition',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textTertiary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.naturalTeal, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.deepForestGreen,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeTrackColor: AppColors.naturalTeal,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionItem({
    required IconData icon,
    required String title,
    required String reason,
    required PermissionStatus status,
    required VoidCallback onTap,
  }) {
    final bool isGranted = status.isGranted || status.isLimited;
    final bool isPermanentlyDenied = status.isPermanentlyDenied;

    final String badgeLabel = isGranted
        ? 'Granted'
        : (isPermanentlyDenied ? 'Settings' : 'Tap to Allow');
    final Color badgeBg = isGranted
        ? AppColors.surfaceContainer
        : (isPermanentlyDenied
            ? AppColors.coralLight
            : AppColors.amberLight);
    final Color badgeFg = isGranted
        ? AppColors.naturalTeal
        : (isPermanentlyDenied ? AppColors.mutedCoral : AppColors.softAmber);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.naturalTeal),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    reason,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Text(
                badgeLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: badgeFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
