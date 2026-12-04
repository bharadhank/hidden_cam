import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_colors.dart';
import '../models/scan_result_model.dart';
import '../models/report_issue_model.dart';
import '../services/storage_service.dart';
import '../widgets/primary_button.dart';
import '../widgets/rounded_card.dart';
import 'report_confirmation_screen.dart';

class ReportScreen extends StatefulWidget {
  final ScanResultModel? prefillResult;

  const ReportScreen({super.key, this.prefillResult});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  ReportNoticeType _selectedType = ReportNoticeType.suspiciousDevice;
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  ScanResultModel? _linkedScan;
  bool _consentGiven = true;
  bool _isSaving = false;
  final int _maxChars = 280;

  @override
  void initState() {
    super.initState();
    if (widget.prefillResult != null) {
      _linkedScan = widget.prefillResult;
      _locationController.text = widget.prefillResult!.location;
      _notesController.text = widget.prefillResult!.detailsNotes ?? '';
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    if (_isSaving) return;

    final location = _locationController.text.trim();
    final notes = _notesController.text.trim();

    if (location.isEmpty && notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a location or brief observation note.'),
        ),
      );
      return;
    }

    if (!_consentGiven) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please confirm local consent before saving.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final String linkedSummary = _linkedScan == null
        ? notes
        : '${notes.isEmpty ? '' : '$notes\n'}[Linked Scan ${_linkedScan!.id} · ${_linkedScan!.methodTitle} · ${_linkedScan!.location}]';

    final newReport = ReportIssueModel(
      id: 'REP-${(DateTime.now().millisecondsSinceEpoch % 10000) + 1000}',
      noticeType: _selectedType,
      location: location.isEmpty ? 'Unspecified location' : location,
      notes: linkedSummary,
      hasPhotoAttached: _linkedScan != null,
      timestamp: DateTime.now(),
      consentGiven: _consentGiven,
    );

    await StorageService().saveReport(newReport);
    if (StorageService().isAudioCuesEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
    if (StorageService().isHapticEnabled) {
      await HapticFeedback.mediumImpact();
    }
    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ReportConfirmationScreen(report: newReport),
      ),
    );
  }

  void _pickScanRecordSheet() {
    final history = StorageService().getScanHistory();
    if (history.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No saved scans yet. Run a scan first to link it here.'),
        ),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Link Saved Scan Record',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: history.length,
                  separatorBuilder: (ctx, idx) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) {
                    final item = history[idx];
                    final isCurrent = _linkedScan?.id == item.id;
                    return RoundedCard(
                      padding: const EdgeInsets.all(12),
                      border: isCurrent
                          ? Border.all(color: AppColors.naturalTeal, width: 1.5)
                          : null,
                      onTap: () {
                        setState(() {
                          _linkedScan = item;
                          if (_locationController.text.trim().isEmpty) {
                            _locationController.text = item.location;
                          }
                        });
                        Navigator.pop(ctx);
                      },
                      child: Row(
                        children: [
                          Icon(
                            item.isFlagged
                                ? Icons.warning_amber_rounded
                                : Icons.radar_rounded,
                            color: item.isFlagged
                                ? AppColors.softAmber
                                : AppColors.naturalTeal,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${item.id} · ${item.methodTitle}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.deepForestGreen,
                                  ),
                                ),
                                Text(
                                  item.location,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isCurrent)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.naturalTeal,
                              size: 18,
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: AppBar(
        title: const Text('Document Finding'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Confidentiality Banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 20,
                      color: AppColors.naturalTeal,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Confidential & Local',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.deepForestGreen,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Your report remains encrypted on your device. We use this to help you log and document personal safety findings.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Section 1: Notice Type
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'What did you notice?',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                  Text(
                    'Required',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.naturalTeal,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              ...ReportNoticeType.values.map((type) {
                final isSelected = _selectedType == type;

                IconData icon;
                switch (type) {
                  case ReportNoticeType.suspiciousDevice:
                    icon = Icons.sensors_rounded;
                    break;
                  case ReportNoticeType.unexpectedCamera:
                    icon = Icons.visibility_outlined;
                    break;
                  case ReportNoticeType.unusualObject:
                    icon = Icons.category_outlined;
                    break;
                  case ReportNoticeType.other:
                    icon = Icons.more_horiz_rounded;
                    break;
                }

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RoundedCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: isSelected
                        ? Border.all(color: AppColors.naturalTeal, width: 1.5)
                        : null,
                    onTap: () {
                      setState(() => _selectedType = type);
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceContainerLow,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            icon,
                            color: isSelected
                                ? AppColors.naturalTeal
                                : AppColors.deepForestGreen,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                type.label,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.deepForestGreen,
                                ),
                              ),
                              Text(
                                type.description,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? AppColors.naturalTeal
                                : Colors.transparent,
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.naturalTeal
                                  : AppColors.outline,
                              width: 1.5,
                            ),
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 16),

              // Section 2: Location Input
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Location',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                  Text(
                    'Optional',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [AppColors.softShadow],
                ),
                child: TextField(
                  controller: _locationController,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(
                      Icons.place_outlined,
                      size: 20,
                      color: AppColors.naturalTeal,
                    ),
                    hintText: 'e.g., Room 101, Dressing Area, Restroom',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Section 3: Notes & Details with char counter
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Notes & Details',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                  Text(
                    '${_notesController.text.length} / $_maxChars',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [AppColors.softShadow],
                ),
                child: TextField(
                  controller: _notesController,
                  maxLines: 3,
                  maxLength: _maxChars,
                  onChanged: (_) => setState(() {}),
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) =>
                      null,
                  decoration: const InputDecoration(
                    hintText:
                        'Describe what you observed (blinking lens reflection, strange Bluetooth name, etc.)...',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(14),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Section 4: Link Saved Scan Context Card
              RoundedCard(
                padding: const EdgeInsets.all(14),
                onTap: _pickScanRecordSheet,
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _linkedScan != null
                            ? AppColors.surfaceContainer
                            : AppColors.surfaceContainerLow,
                      ),
                      child: Icon(
                        _linkedScan != null
                            ? Icons.link_rounded
                            : Icons.radar_rounded,
                        color: AppColors.naturalTeal,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _linkedScan != null
                                ? 'Linked: ${_linkedScan!.id} (${_linkedScan!.methodTitle})'
                                : 'Link saved scan record',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.deepForestGreen,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _linkedScan != null
                                ? 'Area: ${_linkedScan!.location} · Tap to change'
                                : 'Attach telemetry reference from a recent local scan',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (_linkedScan != null)
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.textTertiary,
                        ),
                        tooltip: 'Unlink scan',
                        onPressed: () => setState(() => _linkedScan = null),
                      )
                    else
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.naturalTeal,
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Section 5: Consent Checkbox
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _consentGiven,
                    activeColor: AppColors.naturalTeal,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                    onChanged: (val) {
                      setState(() => _consentGiven = val ?? false);
                    },
                  ),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'I understand this report is stored locally on this phone for personal safety records and is not sent to any cloud server.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Submit Button
              PrimaryButton(
                text: 'Submit Report',
                icon: Icons.arrow_forward_rounded,
                isLoading: _isSaving,
                onPressed: _submitReport,
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
