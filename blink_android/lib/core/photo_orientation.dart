import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Convert EXIF rotations/reflections into real pixels, so every viewer sees
/// the same orientation. Return null for an already-upright JPEG to avoid a
/// second lossy encode. Runs in a background isolate during camera capture.
Uint8List? normalizeCapturedJpeg(Uint8List bytes, {bool mirror = false}) {
  // Read the original EXIF first: recent JPEG decoders automatically bake
  // orientation and clear its tag on their decoded image.
  final orientation = img.decodeJpgExif(bytes)?.imageIfd.orientation;
  if (!mirror && (orientation == null || orientation == 1)) return null;
  final decoded = img.decodeJpg(bytes);
  if (decoded == null) return null;
  final upright = decoded.exif.imageIfd.hasOrientation
    ? img.bakeOrientation(decoded) : decoded;
  // Strip source metadata (including old orientation and potential GPS data).
  final result = mirror ? img.flipHorizontal(upright) : upright;
  result.exif = img.ExifData();
  return img.encodeJpg(result, quality: 95);
}

/// Isolate entry point. Only front-camera stills are mirrored; gallery images
/// and rear-camera captures retain their original horizontal direction.
Uint8List? prepareCameraJpeg((Uint8List, bool) capture) =>
    normalizeCapturedJpeg(capture.$1, mirror: capture.$2);
