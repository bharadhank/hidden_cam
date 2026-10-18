import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_cam/core/theme/app_theme.dart';
import 'package:hidden_cam/guide/guide.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('SafeLens Female Guide Character & Controller Tests', () {
    test('GuideAnimationState metadata and clip mappings', () {
      expect(GuideAnimationState.idle.clipName, 'idle');
      expect(GuideAnimationState.idle.isLooping, isTrue);

      expect(GuideAnimationState.greeting.clipName, 'greeting');
      expect(GuideAnimationState.greeting.isLooping, isFalse);

      expect(GuideAnimationState.explaining.clipName, 'explaining');
      expect(GuideAnimationState.explaining.isLooping, isTrue);

      expect(GuideAnimationState.scanning.clipName, 'scanning');
      expect(GuideAnimationState.scanning.isLooping, isTrue);

      expect(GuideAnimationState.pointing.clipName, 'pointing');
      expect(GuideAnimationState.pointing.isLooping, isFalse);

      expect(GuideAnimationState.processing.clipName, 'processing');
      expect(GuideAnimationState.processing.isLooping, isTrue);

      expect(GuideAnimationState.reassuring.clipName, 'reassuring');
      expect(GuideAnimationState.reassuring.isLooping, isFalse);

      expect(GuideAnimationState.paused.clipName, 'paused');
    });

    test('FemaleGuideAnimationController state transitions and speech text', () {
      final controller = FemaleGuideAnimationController(
        initialState: GuideAnimationState.idle,
        initialSpeechText: "Hi, I'm Aria!",
      );

      expect(controller.state, GuideAnimationState.idle);
      expect(controller.speechText, "Hi, I'm Aria!");
      expect(controller.isReducedMotion, isFalse);

      controller.setSpeechText("Let's check your room.");
      expect(controller.speechText, "Let's check your room.");

      controller.explaining();
      expect(controller.state, GuideAnimationState.explaining);

      controller.scanning();
      expect(controller.state, GuideAnimationState.scanning);

      controller.processing();
      expect(controller.state, GuideAnimationState.processing);

      controller.reassuring();
      expect(controller.state, GuideAnimationState.reassuring);

      controller.pause();
      expect(controller.state, GuideAnimationState.paused);

      controller.setReducedMotion(true);
      expect(controller.isReducedMotion, isTrue);

      controller.dispose();
    });
  });

  group('SafeLens Female Guide Widget Tests', () {
    testWidgets('GuideFallbackWidget renders with state aura and speech bubble',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          const GuideFallbackWidget(
            state: GuideAnimationState.greeting,
            speechText: 'Welcome to SafeLens!',
            height: 200,
          ),
        ),
      );

      expect(find.text('Welcome to SafeLens!'), findsOneWidget);
      expect(find.byType(GuideFallbackWidget), findsOneWidget);
    });

    testWidgets('GuideFallbackWidget renders in circular avatar mode',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          const GuideFallbackWidget(
            state: GuideAnimationState.pointing,
            isCircle: true,
            height: 48,
          ),
        ),
      );

      expect(find.byType(GuideFallbackWidget), findsOneWidget);
    });

    testWidgets('FemaleGuide3DWidget renders and supports onTap callback',
        (tester) async {
      final controller = FemaleGuideAnimationController();
      bool tapped = false;

      await tester.pumpWidget(
        _wrap(
          FemaleGuide3DWidget(
            controller: controller,
            height: 220,
            speechText: 'Tap to wave!',
            onTap: () => tapped = true,
          ),
        ),
      );

      expect(find.text('Tap to wave!'), findsOneWidget);
      await tester.tap(find.byType(FemaleGuide3DWidget));
      expect(tapped, isTrue);

      controller.dispose();
    });

    testWidgets('FemaleGuideVideoWidget renders in fallback mode safely',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          const FemaleGuideVideoWidget(
            videoAssetPath: 'assets/videos/welcome_guide.mp4',
            fallbackState: GuideAnimationState.greeting,
            speechText: "Welcome clip",
            height: 220,
          ),
        ),
      );

      expect(find.text('Welcome clip'), findsOneWidget);
      expect(find.byType(FemaleGuideVideoWidget), findsOneWidget);
    });
  });
}
