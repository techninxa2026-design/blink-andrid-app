import 'dart:typed_data';
import 'package:blink_android/widgets/floating_checkin_message.dart';
import 'package:blink_android/core/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

double _contrast(Color a, Color b) {
  final x=a.computeLuminance(), y=b.computeLuminance();
  return x>y?(x+.05)/(y+.05):(y+.05)/(x+.05);
}
void main() {
  test('photo accents follow distinct dominant colours and ignore transparency', () {
    final blue=checkinPhotoAccent(Uint8List.fromList([25, 80, 220, 255, 30, 90, 230, 255, 255, 0, 0, 0]));
    final red=checkinPhotoAccent(Uint8List.fromList([230, 40, 30, 255, 220, 45, 35, 255]));
    expect(blue!.b,greaterThan(blue.r));
    expect(red!.r,greaterThan(red.b));
    expect(checkinPhotoAccent(Uint8List.fromList([255,255,255,0])),isNull);
  });

  testWidgets('bubble gently floats while text stays visible', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(
      child: SizedBox(width:95,child:BlinkFloatingCheckinMessage(message:'Hello!',height:44)),
    ))));
    final target=find.byKey(const ValueKey('checkin-float-transform'));
    final before=tester.widget<Transform>(target).transform.getTranslation().y;
    await tester.pump(const Duration(milliseconds:850));
    final after=tester.widget<Transform>(target).transform.getTranslation().y;
    expect(after,isNot(closeTo(before,.01)));
    expect(find.text('Hello!'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for(final theme in [blinkTheme(),blinkDarkTheme()]) {
    testWidgets('photo accent and reduced motion in ${theme.brightness}',(tester)async{
      final image=img.Image(width:24,height:24);
      img.fill(image,color:img.ColorRgb8(20,90,225));
      final provider=MemoryImage(img.encodePng(image));
      await tester.pumpWidget(MaterialApp(theme:theme,home:MediaQuery(
        data:const MediaQueryData(disableAnimations:true),
        child:Scaffold(body:Center(child:SizedBox(width:100,
          child:BlinkFloatingCheckinMessage(message:'A real check-in',height:44,avatar:provider)))))));
      // Native image decoding and the raster sample complete outside fake time.
      for(var i=0;i<30;i++) {
        await tester.runAsync(() async { await Future<void>.delayed(const Duration(milliseconds:50)); });
        await tester.pump();
        final d=tester.widget<Container>(find.byKey(const ValueKey('checkin-glowing-surface'))).decoration! as BoxDecoration;
        final color=d.boxShadow!.first.color;
        if(color.b>color.r)break;
      }
      await tester.pumpAndSettle();
      final container=tester.widget<Container>(find.byKey(const ValueKey('checkin-glowing-surface')));
      final decoration=container.decoration! as BoxDecoration;
      final tone=decoration.boxShadow!.first.color;
      expect(tone.b,greaterThan(tone.r));
      final text=tester.widget<Text>(find.text('A real check-in'));
      final gradient=decoration.gradient! as LinearGradient;
      for(final color in gradient.colors) {
        expect(_contrast(text.style!.color!,color),greaterThanOrEqualTo(4.5));
      }
      final target=find.byKey(const ValueKey('checkin-float-transform'));
      expect(tester.widget<Transform>(target).transform.getTranslation().y,0);
      await tester.pump(const Duration(seconds:1));
      expect(tester.widget<Transform>(target).transform.getTranslation().y,0);
      expect(tester.takeException(),isNull);
    });
  }
}
