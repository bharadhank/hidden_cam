import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';

enum AvatarState {
  idle,
  greeting,
  explaining,
  pointing,
  thinking,
  scanning,
  safe,
  caution,
  warning,
  success
}

class AvatarGuide extends StatelessWidget {
  final AvatarState state;
  final String? speechText;
  final bool isReducedMotion;

  const AvatarGuide({
    super.key,
    this.state = AvatarState.idle,
    this.speechText,
    this.isReducedMotion = true,
  });

  Color _getAvatarColor() {
    switch (state) {
      case AvatarState.caution:
        return AppColors.softAmber;
      case AvatarState.warning:
        return AppColors.mutedCoral;
      case AvatarState.safe:
      case AvatarState.success:
        return AppColors.softSageGreen;
      case AvatarState.scanning:
        return AppColors.naturalTeal;
      default:
        return AppColors.naturalTeal;
    }
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = _getAvatarColor();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (speechText != null && speechText!.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 16, left: 16, right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [AppColors.softShadow],
              border: Border.all(color: AppColors.outlineLight),
            ),
            child: Text(
              speechText!,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.deepForestGreen,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: borderColor.withAlpha(40),
            border: Border.all(color: borderColor, width: 3),
            boxShadow: [AppColors.softShadow],
            image: const DecorationImage(
              image: AssetImage('assets/images/screen_7.jpg'),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),
        ),
      ],
    );
  }
}
