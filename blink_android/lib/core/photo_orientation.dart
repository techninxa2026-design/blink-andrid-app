import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Convert EXIF rotations/reflections into real pixels, so every viewer sees
/// the same orientation. Return null for an already-upright JPEG to avoid a
/// second lossy encode. Runs in a background isolate during camera capture.
Uint8List? normalizeCapturedJpeg(Uint8List bytes) {
  final decoded = img.decodeJpg(bytes);
  if (decoded == null) return null;
  final orientation = decoded.exif.imageIfd.orientation;
  if (orientation == null || orientation == 1) return null;
  final upright = img.bakeOrientation(decoded);
  // Strip source metadata (including old orientation and potential GPS data).
  upright.exif = img.ExifData();
  return img.encodeJpg(upright, quality: 95);
}
