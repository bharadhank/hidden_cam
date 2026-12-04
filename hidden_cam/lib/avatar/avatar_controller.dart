import 'package:flutter/foundation.dart';
import 'avatar_state.dart';

class SafeLensAvatarController extends ChangeNotifier {
  AvatarState _state = AvatarState.idle;
  final bool _isLoaded = true;
  final List<String> _availableAnimations = const [];

  AvatarState get state => _state;
  bool get isLoaded => _isLoaded;
  List<String> get availableAnimations => List.unmodifiable(_availableAnimations);

  Future<void> play(
    AvatarState newState, {
    int loopCount = 0,
  }) async {
    _state = newState;
    notifyListeners();
  }

  Future<void> idle() async => play(AvatarState.idle);

  Future<void> greeting() async => play(AvatarState.greeting);

  Future<void> talking() async => play(AvatarState.talking);

  Future<void> thinking() async => play(AvatarState.thinking);

  Future<void> scanning() async => play(AvatarState.scanning);

  Future<void> pointingLeft() async => play(AvatarState.pointingLeft);

  Future<void> pointingRight() async => play(AvatarState.pointingRight);

  Future<void> pointingDown() async => play(AvatarState.pointingDown);

  Future<void> safe() async => play(AvatarState.safe);

  Future<void> caution() async => play(AvatarState.caution);

  Future<void> warning() async => play(AvatarState.warning);

  Future<void> success() async => play(AvatarState.success);

  void pause() {}

  void reset() {
    _state = AvatarState.idle;
    notifyListeners();
  }
}
