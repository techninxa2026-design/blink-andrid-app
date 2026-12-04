import 'dart:async';
import 'package:flutter/material.dart';
import '../core/live_api.dart';
import '../core/foreground_sync.dart';

class BlinkNotificationBell extends StatefulWidget {
  const BlinkNotificationBell({super.key});
  @override State<BlinkNotificationBell> createState()=>_BellState();
}
class _BellState extends State<BlinkNotificationBell> with ForegroundSync<BlinkNotificationBell> {
  int count=0;
  int generation=0;
  @override int get syncIntervalSeconds=>6;
  @override void initState(){super.initState();unawaited(refreshFromServer());}
  @override Future<void> refreshFromServer()async{
    final request=++generation;
    try{
      final data=obj(await LiveApi.call('GET','/notifications/unread'));
      if(mounted&&request==generation)setState(()=>count=(data['unreadCount'] as num?)?.toInt()??0);
    }catch(_){}
  }
  @override Widget build(BuildContext context)=>IconButton(tooltip:count>0?'Notifications, $count unread':'Notifications',
    onPressed:()async{await Navigator.of(context).pushNamed('/notifications');if(mounted)await refreshFromServer();},
    icon:Badge(isLabelVisible:count>0,label:Text(count>99?'99+':'$count'),child:const Icon(Icons.notifications_none_rounded,size:23)));
}
