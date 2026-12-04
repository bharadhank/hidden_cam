import 'package:flutter/foundation.dart';
import 'guide_animation_state.dart';

/// State controller for the SafeLens Guide (Aria).
///
/// Manages guide context states and companion speech bubble text without
/// driving 3D or moving character animations.
class FemaleGuideAnimationController extends ChangeNotifier {
  GuideAnimationState _state = GuideAnimationState.idle;
  final bool _isLoaded = true;
  final bool _isLoading = false;
  String? _errorMessage;
  final List<String> _availableAnimations = const [];
  String? _speechText;
  bool _isReducedMotion = false;

  GuideAnimationState get state => _state;
  bool get isLoaded => _isLoaded;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<String> get availableAnimations => List.unmodifiable(_availableAnimations);
  String? get speechText => _speechText;
  bool get isReducedMotion => _isReducedMotion;

  FemaleGuideAnimationController({
    GuideAnimationState initialState = GuideAnimationState.idle,
    String? initialSpeechText,
    bool isReducedMotion = false,
  })  : _state = initialState,
        _speechText = initialSpeechText,
        _isReducedMotion = isReducedMotion;

  /// Update the speech text shown in the guide's companion dialog bubble.
  void setSpeechText(String? text) {
    if (_speechText != text) {
      _speechText = text;
      notifyListeners();
    }
  }

  /// Update reduced motion preference.
  void setReducedMotion(bool value) {
    if (_isReducedMotion != value) {
      _isReducedMotion = value;
      notifyListeners();
    }
  }

  void handleLoadError(String error) {
    _errorMessage = error;
    notifyListeners();
  }

  /// Transition to a new guide context state.
  Future<void> play(
    GuideAnimationState newState, {
    int? loopCount,
  }) async {
    _state = newState;
    notifyListeners();
  }

  Future<void> idle() async => play(GuideAnimationState.idle);

  Future<void> greeting() async => play(GuideAnimationState.greeting);

  Future<void> explaining() async => play(GuideAnimationState.explaining);

  Future<void> scanning() async => play(GuideAnimationState.scanning);

  Future<void> pointing() async => play(GuideAnimationState.pointing);

  Future<void> processing() async => play(GuideAnimationState.processing);

  Future<void> reassuring() async => play(GuideAnimationState.reassuring);

  void pause() {
    _state = GuideAnimationState.paused;
    notifyListeners();
  }
}
