import '../core/foreground_sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/ui.dart';
import '../widgets/blink_motion.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/blink_auth_api.dart';
import '../core/live_api.dart';
import '../core/theme.dart';
import 'live_activities.dart' show LiveIrlChatScreen;

const _irlCategories=['All','Hangout','Sports','Gaming','Food','Shopping','Other'];

class FullIrlScreen extends StatefulWidget{
  const FullIrlScreen({super.key,this.initialPlanId});
  final String? initialPlanId;
  @override State<FullIrlScreen> createState()=>_IrlState();
}
class _IrlState extends State<FullIrlScreen> with ForegroundSync<FullIrlScreen> {
  int _syncLoadGeneration = 0;
  @override
  Future<void> refreshFromServer() => _load();
  List<dynamic> plans=[];String error='',myId='',filter='All';
  bool mine=false,loading=true;
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    final request = ++_syncLoadGeneration;
    try{
      final user=await BlinkAuthApi.cachedUser();
      final rows=arr(await LiveApi.call('GET','/irl/plans'));
      if (mounted && request == _syncLoadGeneration)setState((){plans=rows;myId=field(user,'id');error='';loading=false;});
    }catch(e){if (mounted && request == _syncLoadGeneration)setState((){error=e.toString();loading=false;});}
  }
  Future<void> _create() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final place = TextEditingController();
    String category = 'Hangout';
    var start = DateTime.now().add(const Duration(days: 1));
    final form = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => BlinkFormDialog(
          title: 'Create IRL Plan',
          subtitle: 'Invite your friends to meet and make real memories.',
          icon: Icons.event_available_outlined,
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: title, maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              onChanged: (_) => update(() {}),
              decoration: const InputDecoration(labelText: 'Plan title',
                hintText: 'What are you planning?'),
            ),
            const SizedBox(height: 9),
            TextField(
              controller: description, maxLines: 3, maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Details', alignLabelWithHint: true),
            ),
            const SizedBox(height: 9),
            TextField(
              controller: place, maxLength: 180,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              onChanged: (_) => update(() {}),
              decoration: const InputDecoration(
                labelText: 'Meeting location',
                prefixIcon: Icon(Icons.place_outlined)),
            ),
            const SizedBox(height: 9),
            DropdownButtonFormField<String>(
              initialValue: category, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category'),
              items: _irlCategories.skip(1).map((c) =>
                DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) {
                if (v != null) update(() => category = v);
              },
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text('Starts: ${start.toLocal().toString().substring(0, 16)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: ctx, initialDate: start,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)));
                  if (date == null || !ctx.mounted) return;
                  final time = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay.fromDateTime(start));
                  if (time != null) update(() => start =
                    DateTime(date.year, date.month, date.day,
                      time.hour, time.minute));
                },
              ),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
            FilledButton(
              onPressed: title.text.trim().isEmpty ||
                  place.text.trim().isEmpty
                ? null
                : () => Navigator.pop(ctx, <String, dynamic>{
                    'title': title.text.trim(),
                    'description': description.text.trim(),
                    'place': place.text.trim(),
                    'category': category,
                    'startsAt': start.toUtc().toIso8601String(),
                  }),
              child: const Text('Create plan'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    description.dispose();
    place.dispose();
    if (form == null) return;
    try {
      await LiveApi.call('POST', '/irl/plans', form);
      _load();
    } catch (error) {
      if (mounted) liveNotice(context, error.toString());
    }
  }

  Future<void> _interest(String id,bool withdrawn)async{
    final controller=TextEditingController();
    String? reply;
    if(!withdrawn){
      reply=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Reply to IRL invitation'),content:TextField(
          controller:controller,maxLength:500,maxLines:3,
          decoration:const InputDecoration(labelText:'Interest message (optional)')),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),
            child:const Text('Interested'))]));
    }
    controller.dispose();if(!withdrawn&&reply==null)return;
    try{
      await LiveApi.call(withdrawn?'DELETE':'POST',
        '/irl/plans/'+Uri.encodeComponent(id)+'/interest',
        withdrawn?null:{'reply':reply??''});
      _load();
    }catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Future<void> _delete(String id)async{
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Delete your IRL plan?'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
    if(yes!=true)return;
    try{await LiveApi.call('DELETE','/irl/plans/'+Uri.encodeComponent(id));_load();}
    catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Future<void> _setLocation(String id,Map<String,dynamic> plan) async {
    final place = TextEditingController(text: field(plan,'place'));
    final url = TextEditingController(text: field(plan,'meetupUrl'));
    final data = await showDialog<Map<String,String>>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: const Text('Meetup location'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: place, maxLength: 180, onChanged: (_) => update(() {}),
            decoration: const InputDecoration(labelText: 'Place name', prefixIcon: Icon(Icons.place_outlined))),
          TextField(controller: url, keyboardType: TextInputType.url, onChanged: (_) => update(() {}),
            decoration: InputDecoration(labelText: 'Google Maps link', hintText: 'https://maps.app.goo.gl/...',
              suffixIcon: IconButton(tooltip: 'Paste link', icon: const Icon(Icons.content_paste),
                onPressed: () async {
                  final clip = await Clipboard.getData(Clipboard.kTextPlain);
                  if (ctx.mounted && clip?.text != null) update(() => url.text = clip!.text!.trim());
                }))),
          TextButton.icon(icon: const Icon(Icons.map_outlined), label: const Text('Find on Google Maps'),
            onPressed: () => _openMaps(Uri.https('www.google.com', '/maps/search/', {
              'api': '1', 'query': place.text.trim().isEmpty ? 'nearby' : place.text.trim(),
            }).toString())),
          TextButton(onPressed: place.text.trim().isEmpty ? null : () => update(() {
            url.text = Uri.https('www.google.com', '/maps/search/', {'api':'1','query':place.text.trim()}).toString();
          }), child: const Text('Use place search link')),
          const Text('For an exact pin, paste the link shared from Google Maps. Only approved attendees can see the link.'),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: place.text.trim().isEmpty || url.text.trim().isEmpty ? null : () =>
            Navigator.pop(ctx, {'place':place.text.trim(),'meetupUrl':url.text.trim()}),
            child: const Text('Save location')),
        ],
      )));
    place.dispose(); url.dispose();
    if (data == null || !mounted) return;
    try {
      await LiveApi.call('PATCH','/irl/plans/'+Uri.encodeComponent(id)+'/location',data);
      await _load();
      if (mounted) liveNotice(context,'Meetup location saved.');
    } catch(e) { if(mounted) liveNotice(context,e.toString()); }
  }
  Future<void> _invite(String planId,String userId)async{
    try{
      await LiveApi.call('POST','/irl/plans/'+Uri.encodeComponent(planId)+
        '/invitations',{'recipientId':userId});
      _load();
    }catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Future<void> _removeParticipant(String planId,String userId)async{
    try{
      await LiveApi.call('DELETE','/irl/plans/'+Uri.encodeComponent(planId)+
        '/participants/'+Uri.encodeComponent(userId));
      _load();
    }catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Future<void> _openMaps(String link)async{
    try{
      final uri=Uri.tryParse(link);
      if(uri==null||uri.scheme!='https')throw const LiveApiError('Invalid Maps link.');
      if(!await launchUrl(uri,mode:LaunchMode.externalApplication)){
        throw const LiveApiError('No Maps app could open this location.');
      }
    }catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  @override Widget build(BuildContext context){
    final visible=plans.where((raw){
      final p=obj(raw);
      return (widget.initialPlanId==null||field(p,'id')==widget.initialPlanId)&&(!mine||field(p,'creatorId')==myId)&&
        (filter=='All'||field(p,'category')==filter);
    }).toList();
    return Scaffold(appBar:AppBar(title:const BlinkBrandedTitle('Blink IRL'),actions:[
      IconButton(onPressed:_create,tooltip:'Create IRL plan',
        icon:const Icon(Icons.add_circle_outline))]),
      body:loading?const Center(child:CircularProgressIndicator(color:BlinkColors.orange))
        :error.isNotEmpty?liveError(error,_load)
        :RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(12),children:[
const BlinkFeatureHero(eyebrow:'GO OFFLINE · STAY CLOSE',title:'Plans worth showing up for.',subtitle:'Turn online connections into real memories. Discover a plan or create your own.',icon:Icons.explore_rounded,mood:BlinkMood.adventure,margin:EdgeInsets.fromLTRB(0,0,0,18)),
          LayoutBuilder(builder:(context,constraints) {
            final category = DropdownButtonFormField<String>(
              key: ValueKey(filter),
              initialValue: filter,
              isExpanded: true,
              decoration: const InputDecoration(labelText:'Category'),
              items: _irlCategories.map((c) =>
                DropdownMenuItem(value:c,child:Text(c,
                  overflow:TextOverflow.ellipsis))).toList(),
              onChanged:(v){if(v!=null)setState(()=>filter=v);},
            );
            final own = FilterChip(label:const Text('My plans'),selected:mine,
              selectedColor:BlinkColors.orangeSoft,
              onSelected:(v)=>setState(()=>mine=v));
            if (constraints.maxWidth < 380) {
              return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                category,
                const SizedBox(height:8),
                Align(alignment:Alignment.centerLeft,child:own),
              ]);
            }
            return Row(children:[
              Expanded(child:category),
              const SizedBox(width:10),
              own,
            ]);
          }),
          BlinkSectionBand(
            eyebrow: 'MAKE REAL MEMORIES',
            title: mine ? 'Your plans' : 'Meetups to explore',
            subtitle: visible.length.toString() + ' plans in this category',
            mood: BlinkMood.adventure,
            icon: Icons.people_outline_rounded,
            padding: const EdgeInsets.fromLTRB(1, 6, 1, 14)),
          if(visible.isEmpty)
            BlinkExperienceState(
              title: 'No plans in this category',
              subtitle: 'Change your filters or bring people together.',
              icon: Icons.explore_rounded,
              mood: BlinkMood.adventure,
              action: _create,
              actionLabel: 'Create IRL plan'),
          ...visible.map((raw){
            final plan=obj(raw),id=field(plan,'id');
            final owner=field(plan,'creatorId')==myId;
            final interested=arr(plan['interests']).any((i)=>field(i,'userId')==myId);
            return BlinkProCard(mood:BlinkMood.adventure,child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[
                  Container(width:49,height:49,decoration:BoxDecoration(
                    color:BlinkColors.orangeSoft,
                    borderRadius:BorderRadius.circular(15)),
                    child:const Icon(Icons.groups_2_outlined,color:BlinkColors.orangeDark,size:26)),
                  const SizedBox(width:12),
                  Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Text(owner?'YOUR IRL PLAN':'YOUR CIRCLE · IRL',
                      style:const TextStyle(fontSize:10,fontWeight:FontWeight.w900,
                        letterSpacing:1,color:BlinkColors.orangeDark)),
                    const SizedBox(height:4),
                    Text(field(plan,'title'),maxLines:2,overflow:TextOverflow.ellipsis,
                      style:Theme.of(context).textTheme.titleLarge),
                  ])),
                ]),
                const SizedBox(height:13),
                Wrap(spacing:7,runSpacing:7,children:[
                  BlinkInfoPill(field(plan,'category','Hangout'),
                    icon:Icons.category_outlined,highlight:true),
                  if(field(plan,'place').isNotEmpty)
                    BlinkInfoPill(field(plan,'place'),icon:Icons.location_on_outlined),
                  BlinkInfoPill(field(plan,'startsAt'),icon:Icons.event_outlined),
                ]),
                if(field(plan,'description').isNotEmpty)...[
                  const SizedBox(height:12),
                  Text(field(plan,'description'),maxLines:4,
                    overflow:TextOverflow.ellipsis,
                    style:TextStyle(height:1.5,color:Theme.of(context).colorScheme.onSurface)),
                ],
                const SizedBox(height:10),
                if(field(plan,'meetupUrl').isNotEmpty)
                  TextButton.icon(onPressed:()=>_openMaps(field(plan,'meetupUrl')),
                    icon:const Icon(Icons.location_on_outlined),label:const Text('Google Maps location')),
                Wrap(spacing:8,children:[
                  if(!owner)TextButton(onPressed:()=>_interest(id,interested),
                    child:Text(interested?'Withdraw interest':'Interested')),
                  TextButton(onPressed:()=>Navigator.push<void>(context,MaterialPageRoute(
                    builder:(_)=>LiveIrlChatScreen(planId:id,title:field(plan,'title')))),
                    child:const Text('Private plan chat')),
                  if(owner)...[
                    TextButton(onPressed:()=>_setLocation(id,plan),child:const Text('Set location')),
                    TextButton(onPressed:()=>_delete(id),child:const Text('Delete')),
                  ],
                ]),
                if(owner&&arr(plan['interests']).isNotEmpty)...[
                  const Divider(),
                  const Text('Interested friends',style:TextStyle(fontWeight:FontWeight.w800)),
                  ...arr(plan['interests']).map((rawInterest){
                    final i=obj(rawInterest),userId=field(i,'userId');
                    final invited=arr(plan['invitations']).any((x)=>field(x,'recipientId')==userId);
                    return ListTile(title:Text(field(i['user'],'name','Friend')),
                      subtitle:Text(field(i,'reply')),
                      trailing:invited
                        ?IconButton(tooltip:'Remove participant',onPressed:()=>
                            _removeParticipant(id,userId),
                          icon:const Icon(Icons.person_remove_outlined))
                        :TextButton(onPressed:()=>_invite(id,userId),child:const Text('Invite')));
                  }),
                ],
              ]));
          }),
        ])),
    );
  }
}
