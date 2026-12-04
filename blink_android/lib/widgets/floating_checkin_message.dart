import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// A small hue histogram picks a representative accent rather than averaging
/// unrelated colours into brown. Neutral photos retain a neutral accent.
Color? checkinPhotoAccent(Uint8List rgba) {
  final weights = List<double>.filled(12, 0);
  final reds = List<double>.filled(12, 0);
  final greens = List<double>.filled(12, 0);
  final blues = List<double>.filled(12, 0);
  double neutralSum = 0, neutralWeight = 0;
  for (int i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
    final max = math.max(r, math.max(g, b));
    final min = math.min(r, math.min(g, b));
    final saturation = max == 0 ? 0.0 : (max - min) / max;
    final value = max / 255;
    if (value < .09 || value > .97 && saturation < .10) continue;
    if (saturation < .16) {
      neutralSum += (r + g + b) / 3;
      neutralWeight++;
      continue;
    }
    final hue = HSVColor.fromColor(Color.fromARGB(255, r, g, b)).hue;
    final bucket = ((hue + 15) / 30).floor() % 12;
    final weight = saturation * (.45 + value * .55);
    weights[bucket] += weight;
    reds[bucket] += r * weight;
    greens[bucket] += g * weight;
    blues[bucket] += b * weight;
  }
  int best = 0;
  for (int i = 1; i < weights.length; i++) {
    if (weights[i] > weights[best]) best = i;
  }
  if (weights[best] > 0) {
    return Color.fromARGB(255, (reds[best] / weights[best]).round(),
      (greens[best] / weights[best]).round(), (blues[best] / weights[best]).round());
  }
  if (neutralWeight > 0) {
    final gray = (neutralSum / neutralWeight).round();
    return Color.fromARGB(255, gray, gray, gray);
  }
  return null;
}

/// Sample the already-decoded avatar at 24x24. No extra HTTP request,
/// full-resolution pixel scan, or third-party palette dependency.
Future<Color?> _sampleAvatar(ui.Image image) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImageRect(image,
    ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    const ui.Rect.fromLTWH(0, 0, 24, 24),
    ui.Paint()..filterQuality = ui.FilterQuality.low);
  final picture = recorder.endRecording();
  ui.Image? small;
  try {
    small = await picture.toImage(24, 24);
    final data = await small.toByteData(format: ui.ImageByteFormat.rawRgba);
    return data == null ? null : checkinPhotoAccent(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  } finally {
    small?.dispose();
    picture.dispose();
  }
}

class BlinkFloatingCheckinMessage extends StatefulWidget {
  const BlinkFloatingCheckinMessage({
    super.key, required this.message, required this.height,
    this.avatar, this.animate = true, this.phase = 0,
  });
  final String message;
  final double height;
  final ImageProvider? avatar;
  final bool animate;
  final double phase;
  @override State<BlinkFloatingCheckinMessage> createState() => _FloatingCheckinState();
}

class _FloatingCheckinState extends State<BlinkFloatingCheckinMessage>
    with SingleTickerProviderStateMixin {
  // Bounded cache keyed by the same provider used for the actual profile image.
  static final Map<ImageProvider, Color> _palette = {};
  late final AnimationController _motion;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageProvider? _resolved;
  Color? _accent;
  int _generation = 0;
  bool _canMove = false;

  @override void initState() {
    super.initState();
    _motion = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  }

  @override void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
    _resolveAvatar();
  }

  @override void didUpdateWidget(covariant BlinkFloatingCheckinMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
    if (oldWidget.avatar != widget.avatar) _resolveAvatar();
  }

  void _syncMotion() {
    final enabled = widget.animate && !MediaQuery.disableAnimationsOf(context) &&
      TickerMode.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    _canMove = enabled;
    if (enabled && !_motion.isAnimating) {
      _motion.repeat();
    } else if (!enabled && _motion.isAnimating) {
      _motion.stop();
    }
  }

  void _detach() {
    final stream = _stream, listener = _listener;
    _stream = null;
    _listener = null;
    if (stream != null && listener != null) stream.removeListener(listener);
  }

  void _resolveAvatar() {
    final provider = widget.avatar;
    if (_resolved == provider) return;
    _resolved = provider;
    final generation = ++_generation;
    _detach();
    _accent = provider == null ? null : _palette[provider];
    if (provider == null || _accent != null) return;
    final stream = provider.resolve(createLocalImageConfiguration(context));
    _stream = stream;
    _listener = ImageStreamListener((info, _) async {
      _detach();
      Color? accent;
      try {
        accent = await _sampleAvatar(info.image);
      } catch (_) {
        // A broken or unavailable image keeps the normal Blink accent.
      } finally {
        info.dispose();
      }
      if (accent != null) {
        _palette[provider] = accent;
        if (_palette.length > 160) _palette.remove(_palette.keys.first);
      }
      if (mounted && generation == _generation && accent != null) {
        setState(() => _accent = accent);
      }
    }, onError: (_, __) => _detach());
    stream.addListener(_listener!);
  }

  @override void dispose() {
    ++_generation;
    _detach();
    _motion.dispose();
    super.dispose();
  }

  @override Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hsl = HSLColor.fromColor(_accent ?? scheme.primary);
    final tone = hsl.withLightness(dark ? .66 : .46).toColor();
    final base = scheme.surfaceContainerHighest;
    final upper = Color.alphaBlend(tone.withValues(alpha: dark ? .20 : .10), base);
    final lower = Color.alphaBlend(tone.withValues(alpha: dark ? .09 : .04), base);
    return RepaintBoundary(child: AnimatedBuilder(
      animation: _motion,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Center(child: Text(widget.message, maxLines: 2, overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, height: 1.15,
            color: scheme.onSurface, fontWeight: FontWeight.w600)))),
      builder: (context, child) {
        final wave = _canMove
          ? (math.sin((_motion.value + widget.phase) * 2 * math.pi) + 1) / 2
          : .5;
        return Transform.translate(
          key: const ValueKey('checkin-float-transform'),
          offset: Offset(0, _canMove ? -5 * wave : 0),
          child: Container(
            key: const ValueKey('checkin-glowing-surface'),
            height: widget.height,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [upper, lower]),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tone.withValues(alpha: dark ? .70 : .48)),
              boxShadow: [
                BoxShadow(color: tone.withValues(alpha: (dark ? .21 : .15) + wave * .10),
                  blurRadius: 8 + wave * 3, spreadRadius: .3, offset: const Offset(0, 2)),
              ],
            ),
            child: child,
          ),
        );
      },
    ));
  }
}
