import 'package:flutter/material.dart';
import '../core/live_api.dart';
import '../core/theme.dart';

/// Home prioritizes real community activity, not decorative promotional cards.
class BlinkCompactHomeHeader extends StatelessWidget {
  const BlinkCompactHomeHeader({
    super.key, required this.showCheckins, required this.checkins,
    required this.viewerId, required this.mine, required this.loading,
    required this.onCreate, required this.onReels, required this.onCreateCheckin,
    required this.onCheckin, required this.onRefresh, required this.onFeedChanged,
    this.viewerProfile = const {}, this.presence = const {},
  });
  final bool showCheckins;
  final List<dynamic> checkins;
  final String viewerId;
  final bool mine, loading;
  final VoidCallback onCreate, onReels, onCreateCheckin, onRefresh;
  final Map<String,dynamic> viewerProfile;
  final Map<String,bool> presence;
  final ValueChanged<Map<String,dynamic>> onCheckin;
  final ValueChanged<int> onFeedChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children:[
        Material(
          key: const ValueKey('blink-home-quick-actions'),
          color: colors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: colors.outlineVariant)),
          child: Padding(padding: const EdgeInsets.all(9), child: Row(children:[
            Expanded(child: _QuickAction(icon:Icons.add_a_photo_outlined,label:'Create',onTap:onCreate,primary:true)),
            const SizedBox(width:6),
            Expanded(child: _QuickAction(icon:Icons.video_library_outlined,label:'Reels',onTap:onReels)),
            if(showCheckins)...[
              const SizedBox(width:6),
              Expanded(child: _QuickAction(icon:Icons.edit_note_rounded,label:'Check-in',onTap:onCreateCheckin)),
            ],
          ])),
        ),
        if(showCheckins)...[
          const SizedBox(height:12),
          Row(children:[
            Expanded(child:Text('Check-ins',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))),
            TextButton.icon(onPressed:onCreateCheckin,icon:const Icon(Icons.add,size:17),
              label:const Text('Create Check-in'),style:TextButton.styleFrom(foregroundColor:colors.primary,
                padding:const EdgeInsets.symmetric(horizontal:8))),
          ]),
          _checkinStrip(context),
          const SizedBox(height:10),
        ],
        Row(children:[
          Expanded(child:Text(mine?'My Moments':'Moments',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),
          IconButton(tooltip:'Refresh Moments',onPressed:onRefresh,icon:Icon(Icons.refresh_rounded,color:colors.primary)),
        ]),
        const SizedBox(height:3),
        Material(color:colors.surface,shape:RoundedRectangleBorder(
          borderRadius:BorderRadius.circular(13),side:BorderSide(color:colors.outlineVariant)),
          child:Padding(padding:const EdgeInsets.all(4),child:Row(children:[
            for(int i=0;i<2;i++) Expanded(child:Semantics(selected:mine==(i==1),button:true,
              child:InkWell(borderRadius:BorderRadius.circular(10),onTap:()=>onFeedChanged(i),
                child:AnimatedContainer(duration:const Duration(milliseconds:170),
                  padding:const EdgeInsets.symmetric(horizontal:5,vertical:10),
                  decoration:BoxDecoration(color:mine==(i==1)?blinkTint(context):Colors.transparent,
                    borderRadius:BorderRadius.circular(10)),
                  child:Text(i==0?'Public Moments':'My Moments',textAlign:TextAlign.center,
                    style:TextStyle(color:mine==(i==1)?colors.primary:colors.onSurfaceVariant,
                      fontSize:12,fontWeight:FontWeight.w700)),
                ),
              ),
            )),
          ]))),
      ]),
    );
  }

  Widget _checkinStrip(BuildContext context) {
    final items = checkins.map(obj).toList();
    final id = viewerId.isNotEmpty ? viewerId : field(viewerProfile,'id');
    final owns = items.where((item)=>id.isNotEmpty && field(item,'userId')==id).toList();
    final others = items.where((item)=>id.isEmpty || field(item,'userId')!=id).toList();
    final scale = MediaQuery.textScalerOf(context);
    final height = 89 + scale.scale(12)*2.7 + scale.scale(11)*1.6;
    return SizedBox(
      height: height,
      child: ListView(
        key:const ValueKey('blink-home-checkin-strip'),
        scrollDirection:Axis.horizontal,
        padding:const EdgeInsets.symmetric(horizontal:2),
        children:[
          if(owns.isEmpty)
            _CheckinBubble(user:viewerProfile, status:'Your Check-in', name:'You',
              own:true, create:true, onTap:onCreateCheckin),
          for(final item in [...owns,...others])
            _CheckinBubble(
              user:obj(item['user']), status:field(item,'status'), note:field(item,'note'),
              emoji:field(item,'emoji'), name:field(item,'userId')==id?'You':field(item['user'],'name','Blink friend'),
              own:field(item,'userId')==id, online:presence[field(item,'userId')]==true,
              onTap:()=>onCheckin(item)),
        ],
      ),
    );
  }
}

/// Real account photo with a reliable initials fallback for absent/broken images.
class BlinkHomeAvatar extends StatelessWidget {
  const BlinkHomeAvatar({super.key, required this.user, required this.size});
  final Map<String,dynamic> user;
  final double size;
  @override Widget build(BuildContext context) {
    final colors=Theme.of(context).colorScheme;
    final key=field(user,'avatarKey');
    final name=field(user,'name').trim();
    final fallback=ColoredBox(color:blinkTint(context),child:Center(child:name.isEmpty
      ? Icon(Icons.person_outline_rounded,color:colors.primary,size:size*.53)
      : Text(name.characters.first.toUpperCase(),style:TextStyle(color:colors.primary,fontSize:size*.39,fontWeight:FontWeight.w800))));
    return SizedBox.square(dimension:size, child:ClipOval(child:key.isEmpty?fallback:
      Image.network(LiveApi.url(key),key:ValueKey(key),fit:BoxFit.cover,
        errorBuilder:(_,__,___)=>fallback)));
  }
}

class _CheckinBubble extends StatelessWidget {
  const _CheckinBubble({required this.user, required this.status, required this.name,
    required this.onTap, this.note='',this.emoji='',this.own=false,this.create=false,this.online=false});
  final Map<String,dynamic> user;
  final String status,name,note,emoji;
  final VoidCallback onTap;
  final bool own,create,online;
  @override Widget build(BuildContext context) {
    final colors=Theme.of(context).colorScheme;
    final scale=MediaQuery.textScalerOf(context);
    final bubbleHeight=scale.scale(12)*2.6+12;
    final message=create?'Create Check-in':note.isNotEmpty?note:status;
    return SizedBox(width:103,child:Semantics(button:true,label:'$name: $status $note',
      child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(16),
        child:Column(children:[
          SizedBox(height:bubbleHeight+60, width:99,child:Stack(clipBehavior:Clip.none,
            alignment:Alignment.topCenter,children:[
              Positioned(top:bubbleHeight-7,child:Stack(clipBehavior:Clip.none,children:[
                Container(padding:const EdgeInsets.all(2),decoration:BoxDecoration(
                  shape:BoxShape.circle,border:Border.all(color:own?colors.primary:colors.outlineVariant)),
                  child:BlinkHomeAvatar(user:user,size:60)),
                if(create || online) Positioned(right:0,bottom:1,child:Container(
                  width:create?21:15,height:create?21:15,
                  decoration:BoxDecoration(shape:BoxShape.circle,
                    color:create?colors.primary:const Color(0xFF25B768),
                    border:Border.all(color:Theme.of(context).scaffoldBackgroundColor,width:2)),
                  child:create?Icon(Icons.add,color:colors.onPrimary,size:15):null)),
              ])),
              Positioned(top:0,left:1,right:1,child:Container(
                key:ValueKey('checkin-bubble-$name'),
                height:bubbleHeight,
                padding:const EdgeInsets.symmetric(horizontal:6,vertical:4),
                alignment:Alignment.center,
                decoration:BoxDecoration(color:colors.surfaceContainerHighest,
                  border:Border.all(color:colors.outlineVariant),
                  borderRadius:BorderRadius.circular(14)),
                child:Text(message,maxLines:2,overflow:TextOverflow.ellipsis,
                  textAlign:TextAlign.center,style:TextStyle(fontSize:12,height:1.15,
                    color:colors.onSurface,fontWeight:FontWeight.w600)),
              )),
              if(!create && emoji.isNotEmpty) Positioned(top:bubbleHeight+32,left:10,
                child:IgnorePointer(child:Container(padding:const EdgeInsets.all(2),
                  decoration:BoxDecoration(color:colors.surface,shape:BoxShape.circle),
                  child:Text(emoji,style:const TextStyle(fontSize:13))))),
            ],
          )),
          const SizedBox(height:4),
          Text(name,maxLines:1,overflow:TextOverflow.ellipsis,
            style:TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:colors.onSurface)),
        ]),
      ),
    ));
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon,required this.label,required this.onTap,this.primary=false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;
  @override Widget build(BuildContext context) {
    final scheme=Theme.of(context).colorScheme;
    return Material(color:primary?blinkTint(context):scheme.surfaceContainerHighest,
      borderRadius:BorderRadius.circular(11),
      child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(11),
        child:Padding(padding:const EdgeInsets.symmetric(horizontal:4,vertical:8),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            Icon(icon,size:22,color:primary?scheme.primary:scheme.onSurfaceVariant),
            const SizedBox(height:4),
            Text(label,textAlign:TextAlign.center,style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,
              color:primary?scheme.primary:scheme.onSurface)),
          ]),
        ),
      ),
    );
  }
}
