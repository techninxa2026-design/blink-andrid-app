import 'package:flutter/material.dart';
import '../core/live_api.dart';
import '../core/theme.dart';

/// Home prioritizes real community activity, not decorative promotional cards.
class BlinkCompactHomeHeader extends StatelessWidget {
  const BlinkCompactHomeHeader({
    super.key, required this.showCheckins, required this.checkins,
    required this.viewerId, required this.mine, required this.loading,
    required this.onCreate, required this.onReels, required this.onNote,
    required this.onCheckin, required this.onRefresh, required this.onFeedChanged,
  });
  final bool showCheckins;
  final List<dynamic> checkins;
  final String viewerId;
  final bool mine, loading;
  final VoidCallback onCreate, onReels, onNote, onRefresh;
  final ValueChanged<bool> onCheckin;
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
              Expanded(child: _QuickAction(icon:Icons.edit_note_rounded,label:'Check-in',onTap:onNote)),
            ],
          ])),
        ),
        if(showCheckins)...[
          const SizedBox(height:12),
          Row(children:[
            Expanded(child:Text('Check-ins',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800))),
            TextButton.icon(onPressed:onNote,icon:const Icon(Icons.add,size:17),
              label:const Text('Write note'),style:TextButton.styleFrom(foregroundColor:colors.primary,
                padding:const EdgeInsets.symmetric(horizontal:8))),
          ]),
          if(checkins.isEmpty)
            Padding(padding:const EdgeInsets.fromLTRB(3,1,3,9),child:Text(
              loading?'Loading community updates…':'No active check-ins yet.',
              style:TextStyle(color:colors.onSurfaceVariant,fontSize:12))),
          // Every check-in returned by the authorized server is shown directly.
          for(final raw in checkins)
            _checkin(context,obj(raw)),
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

  Widget _checkin(BuildContext context, Map<String,dynamic> item) {
    final colors=Theme.of(context).colorScheme;
    final own=viewerId.isNotEmpty && field(item,'userId')==viewerId;
    final note=field(item,'note');
    return Padding(padding:const EdgeInsets.only(bottom:6),child:Material(
      color:colors.surface,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13),
        side:BorderSide(color:colors.outlineVariant)),
      child:InkWell(borderRadius:BorderRadius.circular(13),onTap:()=>onCheckin(own),
        child:Padding(padding:const EdgeInsets.symmetric(horizontal:10,vertical:9),
          child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            liveAvatar(item['user'],radius:19),
            const SizedBox(width:9),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(own?'You':field(item['user'],'name','Blink friend'),
                style:TextStyle(fontWeight:FontWeight.w800,fontSize:12.5,color:colors.onSurface)),
              const SizedBox(height:3),
              Text('${field(item,'emoji')} ${field(item,'status')}'.trim(),
                style:TextStyle(fontWeight:FontWeight.w500,color:colors.onSurface,fontSize:13)),
              if(note.isNotEmpty)...[
                const SizedBox(height:3),
                Text(note,style:TextStyle(fontSize:12,color:colors.onSurfaceVariant)),
              ],
            ])),
            Icon(Icons.chevron_right_rounded,color:colors.onSurfaceVariant,size:19),
          ]),
        ),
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
