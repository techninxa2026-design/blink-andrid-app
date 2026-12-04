import 'dart:async';

/// Invalidation events never contain names or message bodies.
/// Screens always fetch their own authenticated REST projection.
class BlinkLiveUpdates {
  static final _hearts = StreamController<void>.broadcast();
  static Stream<void> get hearts => _hearts.stream;
  static void notifyHeart() => _hearts.add(null);
}
