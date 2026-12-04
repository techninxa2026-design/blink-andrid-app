import 'dart:async';
import 'package:flutter/material.dart';

/// Revalidates data only while its route is visible and the app is foregrounded.
/// It does not replay mutations, and cancels timers when the widget is disposed.
mixin ForegroundSync<T extends StatefulWidget> on State<T> {
  Timer? _blinkSyncTimer;
  bool _blinkSyncBusy = false;
  bool _blinkWasVisible = false;
  Future<void> refreshFromServer();
  int get syncIntervalSeconds => 6;

  @override
  void initState() {
    super.initState();
    _blinkSyncTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      final visible = ModalRoute.of(context)?.isCurrent == true &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (!visible) { _blinkWasVisible = false; return; }
      final justVisible = !_blinkWasVisible;
      _blinkWasVisible = true;
      // One refresh on return and at the configured interval while visible.
      if (justVisible || _blinkSyncTimer!.tick % (syncIntervalSeconds ~/ 2).clamp(1, 60) == 0) {
        unawaited(_blinkRefresh());
      }
    });
  }

  Future<void> _blinkRefresh() async {
    if (_blinkSyncBusy || !mounted) return;
    _blinkSyncBusy = true;
    try { await refreshFromServer(); }
    catch (error) { debugPrint('Blink foreground sync: $error'); }
    finally { _blinkSyncBusy = false; }
  }

  @override
  void dispose() {
    _blinkSyncTimer?.cancel();
    super.dispose();
  }
}
