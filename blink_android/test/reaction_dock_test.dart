import 'package:blink_android/widgets/blink_reaction_dock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in <double>[280, 320, 390]) {
    testWidgets('tap reaction dock remains usable at ${width.toInt()}px',
      (tester) async {
        tester.view.physicalSize = Size(width, 620);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        String? selected;
        await tester.pumpWidget(MaterialApp(home: Scaffold(
          body: Center(child: BlinkReactionDock(
            onSelected: (value) => selected = value,
            child: const SizedBox(width: 50, height: 50,
              child: Icon(Icons.favorite_border_rounded)),
          )),
        )));
        await tester.tap(find.byIcon(Icons.favorite_border_rounded));
        await tester.pumpAndSettle();
        expect(find.text('❤️'), findsOneWidget);
        expect(find.text('😂'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('😂'));
        await tester.pumpAndSettle();
        expect(selected, '😂');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('hold, slide to emoji, release selects reaction',
    (tester) async {
      tester.view.physicalSize = const Size(360, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      String? selected;
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: Center(child: BlinkReactionDock(
          onSelected: (value) => selected = value,
          child: const SizedBox(width: 50, height: 50,
            child: Icon(Icons.favorite_border_rounded)),
        )),
      )));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.favorite_border_rounded)));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('🔥'), findsOneWidget);
      await gesture.moveTo(tester.getCenter(find.text('🔥')));
      await tester.pump(const Duration(milliseconds: 80));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected, '🔥');
      expect(tester.takeException(), isNull);
    });

  testWidgets('fast hold, slide, highlight and release selects exactly once', (tester) async {
    final chosen = <String>[];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(
      child:BlinkReactionDock(reactions:blinkSocialReactions,
        onSelected:chosen.add,child:const SizedBox(width:60,height:50,
          child:Icon(Icons.thumb_up_outlined))),
    ))));
    final gesture=await tester.startGesture(tester.getCenter(find.byIcon(Icons.thumb_up_outlined)));
    await tester.pump(const Duration(milliseconds:240));
    await tester.pump(const Duration(milliseconds:240));
    expect(find.text('❤️'),findsOneWidget);
    expect(chosen,isEmpty);
    await gesture.moveTo(tester.getCenter(find.text('❤️')));
    await tester.pump(const Duration(milliseconds:160));
    expect(find.text('Love'),findsOneWidget);
    await gesture.moveTo(tester.getCenter(find.text('😂')));
    await tester.pump(const Duration(milliseconds:160));
    expect(find.text('Haha'),findsOneWidget);
    expect(chosen,isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(chosen,['😂']);
    expect(find.byKey(const ValueKey('blink-reaction-dismiss')),findsNothing);
    expect(tester.takeException(),isNull);
  });

  testWidgets('slide away cancels without sending a reaction', (tester) async {
    final chosen=<String>[];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(
      child:BlinkReactionDock(reactions:blinkSocialReactions,onSelected:chosen.add,
        child:const SizedBox(width:60,height:50,child:Icon(Icons.thumb_up_outlined))),
    ))));
    final gesture=await tester.startGesture(tester.getCenter(find.byIcon(Icons.thumb_up_outlined)));
    await tester.pump(const Duration(milliseconds:500));
    await tester.pump(const Duration(milliseconds:250));
    await gesture.moveTo(tester.getCenter(find.text('❤️')));
    await tester.pump(const Duration(milliseconds:160));
    await gesture.moveTo(const Offset(10,10));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(chosen,isEmpty);
    expect(find.byKey(const ValueKey('blink-reaction-dismiss')),findsNothing);
  });
}
