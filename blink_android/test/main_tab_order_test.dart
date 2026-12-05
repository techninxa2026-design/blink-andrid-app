import 'package:blink_android/main.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
  test('swipe order matches bottom destinations; capture stays explicit',(){
    expect(BlinkApp.mainTabs,['/home','/reels','/inbox','/explore']);
    expect(BlinkApp.mainTabs.contains('/capture'),isFalse);
  });
}
