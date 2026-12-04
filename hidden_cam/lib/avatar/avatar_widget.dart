import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import 'avatar_controller.dart';

class SafeLensAvatar extends StatelessWidget {
  final SafeLensAvatarController avatarController;
  final double height;
  final bool enableTouch;

  const SafeLensAvatar({
    super.key,
    required this.avatarController,
    this.height = 360,
    this.enableTouch = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.outlineLight),
            ),
            child: Image.asset(
              'assets/images/screen_7.jpg',
              height: height,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),
        ),
      ),
    );
  }
}
