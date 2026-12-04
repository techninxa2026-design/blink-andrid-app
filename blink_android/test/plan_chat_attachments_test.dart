import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blink_android/widgets/plan_chat_attachments.dart';
import 'package:blink_android/widgets/blink_chat_ui.dart';
void main(){
  test('file sizes render correctly',(){
    expect(planFileSize(1024),'1.0 KB');
    expect(planFileSize(1048576),'1.0 MB');
  });
  testWidgets('private plan file renders and opens on tap',(tester)async{
    var opens=0,sends=0,attaches=0;
    final controller=TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[
      BlinkChatBubble(mine:false,child:PlanChatAttachment(message:const {'id':'doc','attachmentName':'agenda.pdf','attachmentSize':1024,'attachmentMime':'application/octet-stream'},
        base:'/irl/plans/test',bearer:'test',onOpen:()=>opens++)),
      BlinkChatComposer(controller:controller,onSend:()=>sends++,onAttach:()=>attaches++,pending:true),
    ]))));
    await tester.tap(find.text('agenda.pdf'));expect(opens,1);
    await tester.tap(find.byTooltip('Attach photo or file'));expect(attaches,1);
    await tester.tap(find.byTooltip('Send message'));expect(sends,1);
    expect(tester.takeException(),isNull);
  });
}
