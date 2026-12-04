import 'package:blink_android/core/theme.dart';
import 'package:blink_android/widgets/inbox_people_tile.dart';
import 'package:blink_android/widgets/blink_reaction_dock.dart';
import 'package:blink_android/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final theme in [blinkTheme(), blinkDarkTheme()]) {
    for (final scale in [1.0, 1.6, 2.0]) {
      testWidgets('Inbox names and status fit at ${theme.brightness} scale $scale', (tester) async {
        await tester.pumpWidget(MaterialApp(theme:theme,
          home: MediaQuery(data:MediaQueryData(textScaler:TextScaler.linear(scale)),
            child:Scaffold(body:Builder(builder:(context)=>SizedBox(
              height:BlinkInboxPeopleTile.heightFor(context),
              child:ListView(scrollDirection:Axis.horizontal,children:const [
                SizedBox(width:79,child:BlinkInboxPeopleTile(label:'New chat',avatar:SizedBox(width:60,height:60))),
                SizedBox(width:80,child:BlinkInboxPeopleTile(label:'VeryLongFriendName',status:'Offline',avatar:SizedBox(width:62,height:65))),
              ]),
            ))))));
        expect(find.text('New chat'),findsOneWidget);
        expect(find.text('Offline'),findsOneWidget);
        expect(tester.takeException(),isNull);
        final text=tester.widget<Text>(find.text('Offline'));
        expect(text.style!.color,theme.colorScheme.onSurfaceVariant);
      });
    }
  }

  testWidgets('Moment dock opens on tap without submitting and supports hold-slide', (tester) async {
    String? chosen;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(
      child:BlinkReactionDock(reactions:const ['👍','❤️','🥰','😂','😮','😢','😡'],
        onSelected:(emoji)=>chosen=emoji,
        child:const SizedBox(width:60,height:50,child:Icon(Icons.thumb_up_outlined))),
    ))));
    await tester.tap(find.byIcon(Icons.thumb_up_outlined));
    await tester.pumpAndSettle();
    expect(chosen,isNull);
    expect(find.text('❤️'),findsOneWidget);
    await tester.tap(find.text('😡'));
    await tester.pumpAndSettle();
    expect(chosen,'😡');
    final gesture=await tester.startGesture(tester.getCenter(find.byIcon(Icons.thumb_up_outlined)));
    await tester.pump(const Duration(milliseconds:700));
    expect(find.text('❤️'),findsOneWidget);
    await gesture.moveTo(tester.getCenter(find.text('❤️')));
    await tester.pump(const Duration(milliseconds:100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(chosen,'❤️');
    expect(tester.takeException(),isNull);
  });

  testWidgets('shared form dialog uses dark surface with readable foreground', (tester) async {
    final theme=blinkDarkTheme();
    await tester.pumpWidget(MaterialApp(theme:theme,home:Scaffold(body:Builder(builder:(ctx)=>
      TextButton(onPressed:()=>showDialog<void>(context:ctx,builder:(_)=>const BlinkFormDialog(
        title:'Test form',subtitle:'Readable text',content:TextField(),actions:[])),
        child:const Text('Open'))))));
    await tester.tap(find.text('Open'));await tester.pumpAndSettle();
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,theme.colorScheme.surface);
    expect(tester.takeException(),isNull);
  });
}
