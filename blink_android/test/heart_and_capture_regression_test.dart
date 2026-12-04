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
