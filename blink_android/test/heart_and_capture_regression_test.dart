import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:blink_android/core/photo_orientation.dart';
import 'package:blink_android/screens/live_activities.dart';

void main() {
  test('captured portrait orientation is baked into pixels only once', () {
    final source = img.Image(width: 12, height: 8);
    source.exif.imageIfd.orientation = 6;
    final result = normalizeCapturedJpeg(img.encodeJpg(source));
    expect(result, isNotNull);
    final output = img.decodeJpg(result!)!;
    expect(output.width, 8);
    expect(output.height, 12);
    expect(normalizeCapturedJpeg(result), isNull);
  });
  test('front camera mirrors asymmetric pixels while rear camera stays unchanged', () {
    final source = img.Image(width: 40, height: 20);
    for (final p in source) {
      if (p.x < 20) { p.setRgb(240, 10, 10); }
      else { p.setRgb(10, 10, 240); }
    }
    final original = img.encodeJpg(source, quality: 100);
    expect(prepareCameraJpeg((original, false)), isNull);
    final mirrored = img.decodeJpg(prepareCameraJpeg((original, true))!)!;
    expect(mirrored.getPixel(3, 10).b, greaterThan(180));
    expect(mirrored.getPixel(36, 10).r, greaterThan(180));
    expect(mirrored.width, 40);
    expect(mirrored.height, 20);
  });
  test('incoming anonymous Hearts never display a name before reveal', () {
    final thread = <String,dynamic>{'side':'incoming','revealed':false,'person':{'name':'Example'}};
    expect(heartDisplayName(thread), 'Anonymous sender');
    thread['revealed']=true;
    expect(heartDisplayName(thread), 'Example');
    thread['side']='sent';
    thread['revealed']=false;
    expect(heartDisplayName(thread), 'Example');
  });
}
