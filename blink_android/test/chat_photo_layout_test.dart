import 'dart:typed_data';
import 'dart:convert';
import 'package:blink_android/core/theme.dart';
import 'package:blink_android/widgets/blink_chat_ui.dart';
import 'package:blink_android/widgets/blink_image_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for(final theme in [blinkTheme(),blinkDarkTheme()]){
    testWidgets('chat layout remains usable on narrow phone ${theme.brightness}',(tester)async{
      tester.view.physicalSize=const Size(280,640);
      tester.view.devicePixelRatio=1;
      addTearDown((){tester.view.resetPhysicalSize();tester.view.resetDevicePixelRatio();});
      final text=TextEditingController();
      addTearDown(text.dispose);
      int sent=0;
      await tester.pumpWidget(MaterialApp(theme:theme,home:Scaffold(body:Column(children:[
        const BlinkChatBubble(mine:false,child:Text('A message from another person')),
        const BlinkChatBubble(mine:true,child:Text('My reply')),
        const Spacer(),
        BlinkChatComposer(controller:text,onSend:()=>sent++,onAttach:(){},onVoice:(){}),
      ]))));
      expect(tester.takeException(),isNull);
      await tester.enterText(find.byType(TextField),'Hello');
      await tester.pump();
      await tester.tap(find.byTooltip('Send message'));
      expect(sent,1);
      expect(tester.takeException(),isNull);
    });
  }
  testWidgets('photo tap opens a dismissible zoomable viewer',(tester)async{
    final data=Uint8List.fromList(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jf2cAAAAASUVORK5CYII='));
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:BlinkZoomImage(
      image:MemoryImage(data),width:100,height:100,fit:BoxFit.cover)))));
    await tester.tap(find.byType(BlinkZoomImage));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer),findsOneWidget);
    await tester.tap(find.byTooltip('Close photo'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer),findsNothing);
    expect(tester.takeException(),isNull);
  });
}
