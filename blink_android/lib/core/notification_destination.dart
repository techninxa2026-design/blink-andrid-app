import 'package:flutter/material.dart';
import 'live_api.dart';
import 'blink_auth_api.dart';
import 'blink_home_api.dart';
import '../screens/blink_moment_story_gallery.dart';
import '../screens/live_activities.dart';
import '../screens/full_irl.dart';
import '../screens/full_exchange.dart';
import '../screens/live_business.dart';
import '../screens/task_reviews.dart';
import '../widgets/checkin_detail.dart';

/// Only known destinations are accepted. Server authorization remains
/// authoritative for every private resource, even for old notifications.
Future<void> openBlinkNotification(BuildContext context, Map<String,dynamic> item) async {
  final target=field(item,'target'),id=field(item,'entityId'),secondary=field(item,'secondaryId');
  final navigator=Navigator.of(context);
  Future<void> named(String route,[Object? args])async{await navigator.pushNamed(route,arguments:args);}
  Future<void> screen(Widget page)async{await navigator.push(MaterialPageRoute<void>(builder:(_)=>page));}
  if(id.isEmpty){
    await named(const {'friend-requests':'/people/requests','friends':'/people/friends','inbox':'/inbox','business':'/business','meetings':'/business/meetings','secrets':'/secrets','moment':'/moments','reel':'/reels','irl':'/irl','exchange':'/exchange','task':'/tasks','checkins':'/checkins'}[target]??'/explore');
    return;
  }
  switch(target){
    case 'chat': await named('/chat',{'id':id,'title':'Conversation'});break;
    case 'heart': await screen(LiveHeartThreadScreen(id:id));break;
    case 'reel': await named('/reel/view',id);break;
    case 'moment':
      final data=obj(await LiveApi.call('GET','/moments/'+Uri.encodeComponent(id)+'/detail'));
      final viewer=await BlinkAuthApi.cachedUser();
      if(context.mounted)await screen(BlinkMomentViewer(moments:[BlinkMoment.fromJson(data)],viewerId:field(viewer,'id')));
      break;
    case 'exchange': await named('/exchange/detail',id);break;
    case 'exchange-chat':
      final post=obj(await LiveApi.call('GET','/Exchange/'+Uri.encodeComponent(id)));
      final viewer=await BlinkAuthApi.cachedUser();
      if(context.mounted)await screen(FullExchangeThread(postId:id,threadId:secondary,owner:field(post,'authorId')==field(viewer,'id'),title:field(post,'title','Exchange chat')));
      break;
    case 'irl-chat': await screen(LiveIrlChatScreen(planId:id,title:'Private plan chat'));break;
    case 'irl': await screen(FullIrlScreen(initialPlanId:id));break;
    case 'task': await named('/task/detail',id);break;
    case 'task-reviews': await screen(FullTaskReviews(taskId:id));break;
    case 'business-chat': await screen(LiveBusinessChat(connectionId:id,name:'Business conversation'));break;
    case 'checkins':
      final items=arr(await LiveApi.call('GET','/checkins'));
      final viewer=await BlinkAuthApi.cachedUser();
      final match=items.where((x)=>field(x,'userId')==id);
      if(context.mounted){if(match.isEmpty){await named('/checkins');}else{await showBlinkCheckin(context,obj(match.first),field(viewer,'id'));}}
      break;
    case 'secrets': await screen(LiveSecretsScreen(initialSecretId:id));break;
    default: await named(const {'friends':'/people/friends','friend-requests':'/people/requests','inbox':'/inbox','business':'/business','meetings':'/business/meetings'}[target]??'/explore');
  }
}
