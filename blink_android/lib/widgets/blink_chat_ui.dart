import 'package:flutter/material.dart';
import '../core/theme.dart';

class BlinkChatBubble extends StatelessWidget {
  const BlinkChatBubble({super.key,required this.mine,required this.child,this.sender='',this.time='',this.onLongPress,this.trailing});
  final bool mine;
  final Widget child;
  final String sender,time;
  final VoidCallback? onLongPress;
  final Widget? trailing;
  @override Widget build(BuildContext context) {
    final c=Theme.of(context).colorScheme;
    return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,
      child:GestureDetector(onLongPress:onLongPress,child:Container(
        margin:const EdgeInsets.symmetric(horizontal:12,vertical:3),
        constraints:BoxConstraints(maxWidth:MediaQuery.sizeOf(context).width*.82),
        padding:const EdgeInsets.fromLTRB(13,10,13,8),
        decoration:BoxDecoration(color:mine?blinkTint(context):c.surfaceContainerHighest,
          borderRadius:BorderRadius.only(topLeft:const Radius.circular(19),topRight:const Radius.circular(19),
            bottomLeft:Radius.circular(mine?19:5),bottomRight:Radius.circular(mine?5:19))),
        child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          if(!mine && sender.isNotEmpty)Padding(padding:const EdgeInsets.only(bottom:4),
            child:Text(sender,style:TextStyle(color:c.primary,fontSize:11.5,fontWeight:FontWeight.w700))),
          DefaultTextStyle.merge(style:TextStyle(fontSize:14.5,height:1.35,color:c.onSurface),child:child),
          if(time.isNotEmpty||trailing!=null)Padding(padding:const EdgeInsets.only(top:3),child:Row(mainAxisSize:MainAxisSize.min,children:[
            if(time.isNotEmpty)Text(time,style:TextStyle(fontSize:10,color:c.onSurfaceVariant)),
            if(trailing!=null)...[const SizedBox(width:4),trailing!],
          ])),
        ]),
      )),
    );
  }
}
String blinkChatTime(BuildContext context,String raw) {
  final date=DateTime.tryParse(raw)?.toLocal();
  return date==null?'':TimeOfDay.fromDateTime(date).format(context);
}
class BlinkChatComposer extends StatelessWidget {
  const BlinkChatComposer({super.key,required this.controller,required this.onSend,this.onAttach,this.onVoice,this.busy=false,this.pending=false,this.maxLength=2000});
  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback? onAttach,onVoice;
  final bool busy,pending;
  final int maxLength;
  @override Widget build(BuildContext context) {
    final c=Theme.of(context).colorScheme;
    return SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(8,5,8,8),
      child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
        if(onAttach!=null)IconButton(tooltip:'Attach photo or file',onPressed:busy?null:onAttach,icon:Icon(Icons.add_circle_outline,color:c.primary)),
        if(onVoice!=null)IconButton(tooltip:'Voice message',onPressed:busy?null:onVoice,icon:Icon(Icons.mic_none_rounded,color:c.primary)),
        Expanded(child:TextField(controller:controller,minLines:1,maxLines:4,maxLength:maxLength,
          textCapitalization:TextCapitalization.sentences,
          decoration:InputDecoration(hintText:'Message…',counterText:'',isDense:true,filled:true,fillColor:c.surfaceContainerHighest,
            contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:13),
            border:OutlineInputBorder(borderRadius:BorderRadius.circular(24),borderSide:BorderSide.none),
            enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(24),borderSide:BorderSide.none)))),
        const SizedBox(width:6),
        ValueListenableBuilder<TextEditingValue>(valueListenable:controller,builder:(_,v,__)=>IconButton.filled(
          tooltip:'Send message',onPressed:busy||(!pending&&v.text.trim().isEmpty)?null:onSend,
          icon:busy?const SizedBox.square(dimension:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send_rounded))),
      ]),
    ));
  }
}
