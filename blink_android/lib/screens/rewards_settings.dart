import '../core/notification_destination.dart';
import '../core/foreground_sync.dart';
import 'package:flutter/material.dart';

import '../core/blink_auth_api.dart';
import '../core/theme.dart';
import '../core/nav.dart';
import '../core/live_api.dart';
import '../widgets/ui.dart';
import '../widgets/blink_motion.dart';

/// BP Wallet reflects the real MySQL user.blinkPoints balance.
/// The API does not yet expose a transaction ledger, so never invent one.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletState();
}
class _WalletState extends State<WalletScreen> with ForegroundSync<WalletScreen> {
  int _syncLoadGeneration = 0;
  @override
  Future<void> refreshFromServer() => _load();
  String? balance;
  String? error;
  bool loading = true;
  bool historyAvailable = false;
  List<Map<String,dynamic>> history = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final request = ++_syncLoadGeneration;
    try {
      final profile = obj(await LiveApi.call('GET', '/profile/me'));
      // Older servers may not yet have the authenticated reward-history
      // endpoint. Never hide the real balance if that optional call fails.
      List<Map<String,dynamic>> received = [];
      bool available = false;
      try {
        final result = obj(await LiveApi.call('GET', '/profile/me/bp-activity'));
        received = arr(result['items']).map((x) => obj(x)).toList();
        available = true;
      } catch (exception) {
        debugPrint('Blink BP reward activity unavailable: $exception');
      }
      if (!mounted || request != _syncLoadGeneration) return;
      setState(() {
        balance = profile['blinkPoints']?.toString();
        history = received;
        historyAvailable = available;
        error = null;
        loading = false;
      });
    } catch (e) {
      if (mounted && request == _syncLoadGeneration) setState(() { error = '$e'; loading = false; });
    }
  }
  @override
  Widget build(BuildContext context) => BlinkScreen(
    title: 'BP Wallet',
    active: 'explore',
    child: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const BlinkSectionBand(
            eyebrow: 'REAL REWARDS',
            title: 'Your Blink Points',
            subtitle: 'Rewards earned through real Blink activity',
            mood: BlinkMood.rewards,
            icon: Icons.workspace_premium_rounded,
            padding: EdgeInsets.fromLTRB(0, 1, 0, 14)),
          BlinkReveal(child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,end: Alignment.bottomRight,
                colors:[Color(0xFF2D2018),Color(0xFF8F521A),Color(0xFFEFAB42)]),
              borderRadius: BorderRadius.circular(27),
              boxShadow: const [BoxShadow(color: Color(0x55D98738),
                blurRadius: 28,offset: Offset(0, 12))],
            ),
            child: Stack(children: [
              Positioned(right:-55,top:-69,
                child:Container(width:185,height:185,
                  decoration:BoxDecoration(shape:BoxShape.circle,
                    border:Border.all(color:Color(0x40FFFFFF),width:33)))),
              Positioned(right:17,bottom:15,
                child:Icon(Icons.stars_rounded,color:Color(0x70FFFFFF),size:82)),
              Padding(padding:const EdgeInsets.all(23),
                child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  const Text('✦  YOUR BLINK REWARDS',style:TextStyle(
                    fontSize:10,color:Color(0xFFFFE0AC),
                    letterSpacing:1.4,fontWeight:FontWeight.w900)),
                  const SizedBox(height:24),
                  const Text('Available balance',style:TextStyle(
                    color:Colors.white70,fontSize:13)),
                  const SizedBox(height:7),
                  if (loading || balance == null ||
                      double.tryParse(balance!) == null)
                    Text(loading ? 'Loading…' : 'Unavailable',
                      style: const TextStyle(color: Colors.white,
                        fontSize: 30, fontWeight: FontWeight.w900))
                  else
                    TweenAnimationBuilder<double>(
                      duration: BlinkMotion.duration(context, ms: 740),
                      curve: Curves.easeOutCubic,
                      tween: Tween(begin: 0, end: double.parse(balance!)),
                      builder: (_, value, __) => Text(
                        value.toStringAsFixed(0) + ' BP',
                        style: const TextStyle(color: Colors.white,
                          fontSize: 38, fontWeight: FontWeight.w900,
                          letterSpacing: -1.1))),

                  const SizedBox(height:25),
                  const Text('Earned through your real Blink activity',
                    style:TextStyle(color:Colors.white70,fontSize:11)),
                ]),
              ),
            ]),
          )),
          if (error != null) liveError(error, _load),
          if (!loading && balance == null && error == null)
            const ListTile(title: Text('Balance not available'),
              subtitle: Text('Update and restart your Blink NestJS server to enable this wallet balance.')),
          const SizedBox(height: 20),
          const BlinkProListCard(
            icon: Icons.verified_user_outlined,
            eyebrow: 'YOUR REWARDS',
            title: 'Verified Blink Points',
            subtitle: 'Your BP balance is stored on your Blink account and confirmed by the server.',
            badges: [BlinkInfoPill('Account secured',icon:Icons.verified_outlined,highlight:true)],
          ),
          BlinkProListCard(
            icon: Icons.receipt_long_outlined,
            eyebrow: 'REWARDS ACTIVITY',
            title: 'Recorded Blink rewards',
            subtitle: !historyAvailable
              ? 'Reward activity is not supported by the connected server yet.'
              : history.isEmpty
                ? 'No recorded reward events yet.'
                : 'Actual approved task rewards, correct Secret guesses and Moment BP gifts.',
          ),
          if(historyAvailable)...history.map((item) {
            final amount = num.tryParse(field(item, 'amount', '0')) ?? 0;
            final date = DateTime.tryParse(field(item,'createdAt'));
            final when = date == null ? '' :
              '${date.toLocal().year}-${date.toLocal().month.toString().padLeft(2, '0')}-${date.toLocal().day.toString().padLeft(2, '0')}';
            return BlinkProListCard(
              icon:Icons.stars_outlined,
              eyebrow: field(item,'type').replaceAll('_',' '),
              title:field(item,'description','Blink reward'),
              subtitle:when,
              badges:[BlinkInfoPill('+${amount.toStringAsFixed(amount%1==0?0:2)} BP',
                icon:Icons.verified_outlined,highlight:true)],
            );
          }),
        ],
      ),
    ),
  );
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) => BlinkScreen(
    title: 'Settings',
    active: 'people',
    child: ScreenList(
      children: [
        const SizedBox(height: 9),
        const BlinkFeatureHero(
          eyebrow:'YOUR ACCOUNT. YOUR SPACE.',
          title:'Make Blink your own.',
          subtitle:'Your identity, preferences, and the tools that matter to you.',
          icon:Icons.tune_rounded,mood:BlinkMood.studio,
          margin:EdgeInsets.fromLTRB(0,0,0,18),
        ),
        const BlinkSectionBand(
          eyebrow: 'PROFILE & IDENTITY',
          title: 'Your Blink account',
          subtitle: 'Manage the way people see and reach you',
          mood: BlinkMood.community,
          icon: Icons.account_circle_outlined,
          padding: EdgeInsets.fromLTRB(0, 2, 0, 14)),
        BlinkProListCard(
          icon:Icons.account_circle_rounded,
          eyebrow:'YOUR PROFILE',
          title:'My Blink account',
          subtitle:'Edit who you are and how you show up on Blink.',
          onTap:()=>go(context,'/profile'),
        ),
        const BlinkSectionBand(
          eyebrow: 'APP PREFERENCES',
          title: 'Controls & settings',
          subtitle: 'Account tools, notifications and privacy actions',
          mood: BlinkMood.studio,
          icon: Icons.tune_rounded,
          padding: EdgeInsets.fromLTRB(0, 12, 0, 14)),
        BlinkPanel(
          child: Column(
            children: [
              BlinkOptionRow(
                icon: Icons.manage_accounts_outlined,
                text: 'Edit profile',
                onTap: () => go(context, '/profile/edit'),
              ),
              const Divider(),
              BlinkOptionRow(
                icon: Icons.business_center_outlined,
                text: 'Business profile',
                onTap: () => go(context, '/business/profile'),
              ),
              const Divider(),
              BlinkOptionRow(
                icon: Icons.dashboard_outlined,
                text: 'Creator dashboard',
                onTap: () => go(context, '/creator'),
              ),
              const Divider(),
              BlinkOptionRow(
                icon: Icons.notifications_none_rounded,
                text: 'Notifications',
                onTap: () => go(context, '/notifications'),
              ),
              const Divider(),
              BlinkOptionRow(
                icon: Icons.palette_outlined,
                text: 'Theme and appearance',
                onTap: () => go(context, '/appearance'),
              ),
              const Divider(),
          BlinkOptionRow(
            icon: Icons.logout_rounded,
            text: 'Log Out',
            onTap: () async {
              try {
                await BlinkAuthApi.logout();

                if (!context.mounted) return;

                go(
                  context,
                  '/login',
                  replace: true,
                );
              } catch (_) {
                if (!context.mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Unable to clear the session. Please try again.',
                    ),
                  ),
                );
              }
            },
          ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Durable authenticated notification history from the server.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override State<NotificationsScreen> createState()=>_NotificationsState();
}
class _NotificationsState extends State<NotificationsScreen> with ForegroundSync<NotificationsScreen> {
  int generation=0,unread=0;
  bool loading=true,moreBusy=false,opening=false,onlyUnread=false;
  String? error,cursor;
  List<Map<String,dynamic>> items=[];
  @override void initState(){super.initState();_load();}
  @override Future<void> refreshFromServer()=>_load();
  Future<void> _load({bool more=false})async{
    if(more&&moreBusy)return;
    final request=++generation;
    if(more)setState(()=>moreBusy=true);
    try{
      final data=obj(await LiveApi.call('GET','/notifications'+(more&&cursor!=null?'?before='+Uri.encodeComponent(cursor!):'')));
      if(!mounted||request!=generation)return;
      final rows=arr(data['items']).map(obj).toList();
      setState((){
        if(more){items=[...items,...rows.where((x)=>!items.any((y)=>field(x,'id')==field(y,'id')))];cursor=data['nextCursor']?.toString();}
        else if(items.length>100){final ids=rows.map((x)=>field(x,'id')).toSet();items=[...rows,...items.where((x)=>!ids.contains(field(x,'id')))];}
        else{items=rows;cursor=data['nextCursor']?.toString();}
        unread=(data['unreadCount'] as num?)?.toInt()??0;error=null;loading=false;moreBusy=false;
      });
    }catch(e){if(mounted&&request==generation)setState((){error=e.toString();loading=false;moreBusy=false;});}
  }
  Future<void> _readAll()async{
    try{await LiveApi.call('PATCH','/notifications/read-all');if(mounted)await _load();}
    catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Future<void> _open(Map<String,dynamic> item)async{
    if(opening)return;opening=true;
    try{
      if(item['readAt']==null){
        await LiveApi.call('PATCH','/notifications/'+Uri.encodeComponent(field(item,'id'))+'/read');
        if(mounted)setState(()=>item['readAt']=DateTime.now().toIso8601String());
      }
      if(mounted)await openBlinkNotification(context,item);
    }catch(e){if(mounted)liveNotice(context,'This update may no longer be available. $e');}
    finally{opening=false;if(mounted)await _load();}
  }
  IconData _icon(String type)=>switch(type){
    'friends'=>Icons.person_add_alt_1_rounded,'inbox'=>Icons.chat_bubble_outline_rounded,
    'moments'=>Icons.photo_library_outlined,'reels'=>Icons.smart_display_outlined,
    'hearts'=>Icons.favorite_border_rounded,'irl'=>Icons.event_available_outlined,
    'exchange'=>Icons.swap_horiz_rounded,'secrets'=>Icons.quiz_outlined,'checkins'=>Icons.waving_hand_outlined,
    'business'=>Icons.business_center_outlined,'meeting'=>Icons.event_outlined,'tasks'=>Icons.task_alt_outlined,
    _=>Icons.notifications_none_rounded,
  };
  @override Widget build(BuildContext context){
    final colors=Theme.of(context).colorScheme;
    final visible=items.where((x)=>!onlyUnread||x['readAt']==null).toList();
    return Scaffold(appBar:AppBar(title:const Text('Notifications'),actions:[
      TextButton(onPressed:unread>0?_readAll:null,child:const Text('Mark all read')),
    ]),body:loading?const Center(child:CircularProgressIndicator()):error!=null&&items.isEmpty?liveError(error,_load):
      RefreshIndicator(onRefresh:_load,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(12),children:[
        Row(children:[Expanded(child:Text('$unread unread',style:Theme.of(context).textTheme.titleMedium)),
          FilterChip(label:const Text('Unread only'),selected:onlyUnread,onSelected:(v)=>setState(()=>onlyUnread=v))]),
        if(error!=null)Text(error!,style:TextStyle(color:colors.error)),
        if(visible.isEmpty)const Padding(padding:EdgeInsets.all(32),child:Center(child:Text('All caught up'))),
        for(final item in visible)Padding(padding:const EdgeInsets.only(bottom:5),child:Material(
          color:item['readAt']==null?blinkTint(context):colors.surface,
          borderRadius:BorderRadius.circular(14),child:ListTile(
            onTap:()=>_open(item),leading:CircleAvatar(backgroundColor:colors.surfaceContainerHighest,
              child:Icon(_icon(field(item,'category')),color:colors.primary)),
            title:Text(field(item,'title'),style:TextStyle(fontWeight:item['readAt']==null?FontWeight.w800:FontWeight.w500)),
            subtitle:Text(field(item,'detail')+'\n'+_time(field(item,'createdAt')),style:TextStyle(color:colors.onSurfaceVariant,fontSize:12)),
            isThreeLine:true,trailing:item['readAt']==null?Icon(Icons.circle,size:9,color:colors.primary):const Icon(Icons.chevron_right_rounded),
          ))),
        if(cursor!=null)TextButton(onPressed:moreBusy?null:()=>_load(more:true),child:Text(moreBusy?'Loading…':'Load older notifications')),
      ])));
  }
  String _time(String raw){
    final date=DateTime.tryParse(raw)?.toLocal();if(date==null)return '';
    final ago=DateTime.now().difference(date);
    if(ago.inMinutes<1)return 'Just now';
    if(ago.inHours<1)return '${ago.inMinutes}m ago';
    if(ago.inDays<1)return '${ago.inHours}h ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}

/// Matches Web's saved light/dark appearance while keeping Blink Orange.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: blinkAppearance,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const BlinkBrandedTitle('Appearance')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const BlinkFeatureHero(
          eyebrow:'THE COLOR OF BLINK',
          title:'Bold. Warm. Yours.',
          subtitle:'The same Blink Orange identity, now in day and night.',
          icon:Icons.palette_rounded,mood:BlinkMood.studio,
          margin:EdgeInsets.fromLTRB(0,0,0,18),
        ),
        BlinkProListCard(
          icon:blinkAppearance.isDark ? Icons.dark_mode_rounded
              : Icons.light_mode_rounded,
          eyebrow:'CURRENT APPEARANCE',
          title:blinkAppearance.isDark ? 'Blink Orange · Dark'
              : 'Blink Orange · Light',
          subtitle:'Your choice is saved on this device.',
          badges:const [BlinkInfoPill('ACTIVE',
            icon:Icons.check_circle_outline,highlight:true)],
        ),
        const SizedBox(height:16),
        SegmentedButton<ThemeMode>(
          showSelectedIcon:true,
          segments:const [
            ButtonSegment(value:ThemeMode.light,
              icon:Icon(Icons.light_mode_outlined),label:Text('Light')),
            ButtonSegment(value:ThemeMode.dark,
              icon:Icon(Icons.dark_mode_outlined),label:Text('Dark')),
          ],
          selected:{blinkAppearance.mode},
          onSelectionChanged:(values) =>
            blinkAppearance.choose(values.first),
        ),
      ]),
    ),
  );
}
