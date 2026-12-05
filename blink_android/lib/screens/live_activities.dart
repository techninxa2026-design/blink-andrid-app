import 'package:image_picker/image_picker.dart';
import '../widgets/plan_chat_attachments.dart';
import '../widgets/blink_chat_ui.dart';
import 'dart:async';
import 'live_people.dart' show LivePublicProfileScreen;
import '../core/foreground_sync.dart';
import 'package:flutter/material.dart';
import '../core/blink_auth_api.dart';
import '../core/live_api.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import '../widgets/blink_motion.dart';
import '../widgets/checkin_detail.dart';

/// Native Check-Ins: the same API contract, emoji choices and privacy as Blink web.
class LiveCheckinsScreen extends StatefulWidget {
  const LiveCheckinsScreen({super.key, this.openComposer = false});
  final bool openComposer;

  @override
  State<LiveCheckinsScreen> createState() => _CheckinsState();
}

class _CheckinsState extends State<LiveCheckinsScreen> with ForegroundSync<LiveCheckinsScreen> {
  int _syncGeneration = 0;
  @override
  Future<void> refreshFromServer() async { if (!busy && !loading) await _load(silent: true); }
  List<dynamic> items = [];
  Map<String, dynamic> mine = {};
  String? error;
  String myUserId = '';
  bool loading = true;
  bool busy = false;
  bool initialComposerOpened = false;
  String tab = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }


  bool _active(dynamic value) {
    final expires = field(value, 'expiresAt');
    return expires.isEmpty ||
        (DateTime.tryParse(expires)?.isAfter(DateTime.now()) ?? false);
  }

  Future<void> _load({bool silent = false}) async {
    final request = ++_syncGeneration;
    if (!silent && mounted) setState(() => loading = true);
    try {
      final result = await Future.wait([
        LiveApi.call('GET', '/checkins'),
        LiveApi.call('GET', '/checkins/mine'),
        BlinkAuthApi.cachedUser(),
      ]);
      if (!mounted || request != _syncGeneration) return;
      final own = obj(result[1]);
      final user = obj(result[2]);
      setState(() {
        items = arr(result[0]).where(_active).toList();
        mine = _active(own) ? own : {};
        myUserId = field(user, 'id', field(own, 'userId'));
        error = null;
        loading = false;
      });
      if (widget.openComposer && !initialComposerOpened) {
        initialComposerOpened = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _compose();
        });
      }
    } catch (e) {
      if (mounted && request == _syncGeneration) setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  String _duration(dynamic value) {
    final expire = DateTime.tryParse(field(value, 'expiresAt'));
    if (expire == null) return 'Until removed';
    final remaining = expire.difference(DateTime.now());
    if (remaining.isNegative) return 'Expired';
    if (remaining.inHours > 0) {
      return remaining.inHours.toString() + 'h ' +
          (remaining.inMinutes % 60).toString() + 'm left';
    }
    return (remaining.inMinutes + 1).toString() + 'm left';
  }

  Future<void> _compose() async {
    if (busy) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _CheckinEditor(existing: mine)),
    );
    if (saved == true) await _load();
  }

  Future<void> _remove() async {
    final id = field(mine, 'id');
    if (id.isEmpty || busy) return;
    final confirm = await showDialog<bool>(context: context, builder: (ctx) =>
      AlertDialog(
        title: const Text('Remove your Check-In?'),
        content: const Text('Your friends will no longer see this update.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => busy = true);
    try {
      await LiveApi.call('DELETE', '/checkins/' + Uri.encodeComponent(id));
      await _load(silent: true);
      if (mounted) liveNotice(context, 'Check-In removed.');
    } catch (e) {
      if (mounted) liveNotice(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _openCheckin(Map<String, dynamic> checkin) async {
    if (field(checkin, 'userId') == myUserId) {
      await _compose();
      return;
    }
    await showBlinkCheckin(context, checkin, myUserId);
  }

  Widget _tile(Map<String, dynamic> item, {bool own = false}) {
    final user = obj(item['user']);
    return BlinkProCard(
      onTap:()=>_openCheckin(item),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 52, height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: BlinkColors.orangeSoft,
                borderRadius: BorderRadius.circular(16)),
              child: Text(field(item, 'emoji', '🧡'), style: const TextStyle(fontSize: 27))),
            const SizedBox(width: 13),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(own ? 'Your active Check-In' : field(user, 'name', 'Blink friend'),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(_duration(item), style: const TextStyle(color: BlinkColors.orangeDark,
                fontSize: 11, fontWeight: FontWeight.w600)),
            ])),
            if (own) PopupMenuButton<String>(
              onSelected: (v) => v == 'edit' ? _compose() : _remove(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit Check-In')),
                PopupMenuItem(value: 'remove', child: Text('Remove Check-In')),
              ],
            ) else const Icon(Icons.chevron_right_rounded, color: BlinkColors.muted),
          ]),
          const SizedBox(height: 11),
          Text(field(item, 'status'), style: const TextStyle(
            fontWeight: FontWeight.w800, fontSize: 17)),
          if (field(item, 'note').isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(field(item, 'note'), style: const TextStyle(
              color: BlinkColors.muted, fontSize: 13, height: 1.5))),
          if (!own) Padding(padding: const EdgeInsets.only(top: 11),
            child: Row(children: [
              const Icon(Icons.lock_outline_rounded, size: 15, color: BlinkColors.muted),
              const SizedBox(width: 5),
              const Text('Friends only', style: TextStyle(fontSize: 11,
                color: BlinkColors.muted)),
              const Spacer(),
              const Text('React or reply', style: TextStyle(fontWeight: FontWeight.w700,
                color: BlinkColors.orange, fontSize: 12)),
              const Icon(Icons.arrow_forward_ios, size: 12, color: BlinkColors.orange),
            ])),
        ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = items.where((raw) {
      if (!_active(raw)) return false;
      final own = field(raw, 'userId') == myUserId;
      return tab == 'all' || (tab == 'mine' ? own : !own);
    }).map(obj).toList();
    return Scaffold(
      appBar: AppBar(
        title: const BlinkLogo(),
        actions: [
          IconButton(onPressed: () => _load(), tooltip: 'Refresh Check-Ins',
            icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: loading ? const Center(child: CircularProgressIndicator()) :
        error != null ? liveError(error, () => _load()) :
        RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 90),
            physics: const AlwaysScrollableScrollPhysics(), children: [
            const BlinkFeatureHero(
              eyebrow:'A LITTLE UPDATE. A LOT OF CONNECTION.',
              title:'Check-Ins 🧡',
              subtitle:'Say how you feel, share the moment, and stay closer to your people.',
              icon:Icons.waving_hand_rounded,
              mood:BlinkMood.community,
              margin:EdgeInsets.fromLTRB(0,0,0,18),
            ),
            if (mine.isNotEmpty) _tile(mine, own: true)
            else SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _compose, icon: const Icon(Icons.add_circle_outline),
              label: const Text('Create Check-In'))),
            const SizedBox(height: 10),
            BlinkSectionBand(
              eyebrow: 'LIVE FROM YOUR CIRCLE',
              title: "Friends' updates",
              subtitle: 'Only you and your friends can see these.',
              icon: Icons.auto_awesome_outlined,
              mood: BlinkMood.community,
              trailing: IconButton(
                onPressed: () => _load(),
                tooltip: 'Refresh friends updates',
                icon: const Icon(Icons.refresh_rounded)),
              padding: const EdgeInsets.fromLTRB(0, 10, 0, 12),
            ),
            BlinkAdaptiveSegments<String>(
              segments: const [
                ButtonSegment(value: 'all', label: Text('All')),
                ButtonSegment(value: 'friends', label: Text('Friends')),
                ButtonSegment(value: 'mine', label: Text('Mine')),
              ],
              selected: {tab},
              onChanged: (value) => setState(() => tab = value.first),
            ),
            const SizedBox(height: 14),
            if (visible.isEmpty)
              BlinkExperienceState(
                title: 'No active Check-Ins here',
                subtitle: tab == 'friends'
                  ? 'Your friends can share what they are doing.'
                  : 'Start the conversation with a fresh Check-In.',
                icon: Icons.waving_hand_rounded,
                mood: BlinkMood.community,
                action: _compose,
                actionLabel: 'Create Check-In',
              ),
            ...visible.map((item) => _tile(item, own: field(item, 'userId') == myUserId)),
          ]),
        ),
      floatingActionButton: loading || error != null || mine.isNotEmpty
        ? null : FloatingActionButton.extended(
            onPressed: _compose, icon: const Icon(Icons.add),
            label: const Text('Check-In'), backgroundColor: BlinkColors.orange,
            foregroundColor: Colors.white),
    );
  }
}

class _CheckinEditor extends StatefulWidget {
  const _CheckinEditor({required this.existing});
  final Map<String, dynamic> existing;
  @override State<_CheckinEditor> createState() => _CheckinEditorState();
}

class _CheckinEditorState extends State<_CheckinEditor> {
  static const emojis = ['🧡','❤️','😊','🥹','🔥','✨','🌿','😴','🎉','💪','🫶','😂'];
  late final TextEditingController status;
  late final TextEditingController note;
  late String emoji;
  late String duration;
  bool submitting = false;
  String? error;

  @override
  void initState() {
    super.initState();
    status = TextEditingController(text: field(widget.existing, 'status'));
    note = TextEditingController(text: field(widget.existing, 'note'));
    emoji = field(widget.existing, 'emoji', '🧡');
    duration = field(widget.existing, 'duration', '24h');
    if (!['24h', '48h', 'until_removed'].contains(duration)) duration = '24h';
  }
  @override void dispose() { status.dispose(); note.dispose(); super.dispose(); }

  Future<void> _publish() async {
    if (submitting || status.text.trim().isEmpty) return;
    setState(() { submitting = true; error = null; });
    try {
      final id = field(widget.existing, 'id');
      await LiveApi.call(id.isEmpty ? 'POST' : 'PATCH',
        id.isEmpty ? '/checkins' : '/checkins/' + Uri.encodeComponent(id), {
          'emoji': emoji, 'status': status.text.trim(), 'note': note.text.trim(),
          'duration': duration,
        });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.existing.isNotEmpty;
    return BlinkCreateLayout(
      title: edit ? 'Edit Check-In' : 'New Check-In',
      subtitle: 'Share a little about your day with your Blink friends.',
      icon: Icons.waving_hand_outlined,
      busy: submitting,
      primaryLabel: submitting ? 'Saving...' :
          edit ? 'Save Check-In' : 'Publish Check-In',
      onSubmit: status.text.trim().isEmpty ? null : _publish,
      content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        BlinkFormSection(
          heading: 'Your update',
          helper: 'A simple status helps your friends know how you feel.',
          children: [
            TextField(
              controller: status,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'What is on your mind?',
                hintText: 'Write a short status...',
              ),
            ),
            const SizedBox(height: 12),
            const Text('How are you feeling?',
              style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 9, children: emojis.map((choice) =>
              InkWell(
                onTap: submitting ? null : () => setState(() => emoji = choice),
                borderRadius: BorderRadius.circular(14),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 49, height: 49,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: emoji == choice
                        ? blinkTint(context) : Theme.of(context).colorScheme.surface,
                    border: Border.all(
                      color: emoji == choice
                          ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant,
                      width: emoji == choice ? 2 : 1),
                    borderRadius: BorderRadius.circular(14)),
                  child: Text(choice, style: const TextStyle(fontSize: 25)),
                ),
              ),
            ).toList()),
            const SizedBox(height: 18),
            TextField(
              controller: note, maxLength: 280, maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'A little more (optional)',
                alignLabelWithHint: true,
                hintText: 'Tell your friends a little more...',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        BlinkFormSection(
          heading: 'Visibility',
          helper: 'Choose how long your friends can see this Check-In.',
          children: [
            DropdownButtonFormField<String>(
              initialValue: duration, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Visible for'),
              items: const [
                DropdownMenuItem(value: '24h', child: Text('24 hours')),
                DropdownMenuItem(value: '48h', child: Text('48 hours')),
                DropdownMenuItem(value: 'until_removed',
                  child: Text('Until I remove it')),
              ],
              onChanged: submitting ? null : (value) {
                if (value != null) setState(() => duration = value);
              },
            ),
            const SizedBox(height: 12),
            const Row(children: [
              Icon(Icons.lock_outline, color: BlinkColors.orange, size: 18),
              SizedBox(width: 8),
              Expanded(child: Text(
                'Visible to your Blink friends only.',
                style: TextStyle(color: BlinkColors.muted, fontSize: 12))),
            ]),
          ],
        ),
        if (error != null) Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: const TextStyle(color: Colors.red)),
        ),
      ]),
    );
  }
}


class LiveSecretsScreen extends StatefulWidget{
  const LiveSecretsScreen({super.key,this.initialSecretId});
  final String? initialSecretId;
  @override State<LiveSecretsScreen> createState()=>_SecretsState();
}
class _SecretsState extends State<LiveSecretsScreen> with ForegroundSync<LiveSecretsScreen> {
  int _syncLoadGeneration = 0;
  @override
  Future<void> refreshFromServer() => _load();
  List<dynamic> secrets=[];String? error;bool loading=true;
  int? points; int? reward;
  String filter='all';
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    final request = ++_syncLoadGeneration;
    try{
      final results=await Future.wait<dynamic>([
        LiveApi.call('GET','/secrets'),
        LiveApi.call('GET','/secrets/points'),
      ]);
      final rows=arr(results[0]);
      final balance=obj(results[1]);
      if (mounted && request == _syncLoadGeneration)setState((){
        secrets=widget.initialSecretId==null?rows:rows.where((x)=>field(x,'id')==widget.initialSecretId).toList();
        points=(balance['points'] as num?)?.toInt();
        reward=(balance['correctGuessReward'] as num?)?.toInt();
        error=null;loading=false;
      });
    }catch(e){if (mounted && request == _syncLoadGeneration)setState((){error=e.toString();loading=false;});}
  }
  Future<void> _create([Map<String,dynamic>? existing])async{
    final edit=existing!=null;
    final prompt=TextEditingController(text:field(existing,'prompt'));
    final options=TextEditingController(text:arr(existing == null ? null : existing['options']).join('\n'));
    int correct=existing != null && existing['correctIndex'] is int
      ?existing['correctIndex'] as int:0;
    bool anonymous=field(existing,'visibility','ANONYMOUS')!='NAMED';
    int hours=24;
    bool changeRevealTime=false;
    final data=await showDialog<Map<String,dynamic>>(context:context,
      builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>BlinkFormDialog(
        title:edit?'Edit Blink Secret':'Create Blink Secret',
        subtitle:'Ask a question with a timed answer reveal.',
        icon:Icons.help_outline_rounded,
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          TextField(controller:prompt,maxLength:500,maxLines:3,
            textCapitalization:TextCapitalization.sentences,
            decoration:const InputDecoration(labelText:'Your question',alignLabelWithHint:true)),
          const SizedBox(height:12),
          TextField(controller:options,maxLines:5,
            decoration:const InputDecoration(labelText:'Answer options (2–5, one per line)',alignLabelWithHint:true)),
          const SizedBox(height:12),
          DropdownButtonFormField<int>(initialValue:correct,isExpanded:true,
            decoration:const InputDecoration(labelText:'Correct answer position'),
            items:List.generate(5,(i)=>DropdownMenuItem(value:i,
              child:Text('Option '+(i+1).toString()))),
            onChanged:(v){if(v!=null)update(()=>correct=v);}),
          SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Anonymous Secret'),value:anonymous,
            activeTrackColor:BlinkColors.orange,
            onChanged:(v)=>update(()=>anonymous=v)),
          if(edit)SwitchListTile(
            contentPadding:EdgeInsets.zero,
            title:const Text('Change answer reveal time'),
            subtitle:const Text('Reschedule from now, where the server allows editing.'),
            value:changeRevealTime,
            activeTrackColor:BlinkColors.orange,
            onChanged:(v)=>update(()=>changeRevealTime=v)),
          if(!edit||changeRevealTime)DropdownButtonFormField<int>(initialValue:hours,isExpanded:true,
            decoration:const InputDecoration(labelText:'Reveal answers after'),
            items:const [
              DropdownMenuItem(value:1,child:Text('1 hour')),
              DropdownMenuItem(value:24,child:Text('24 hours')),
              DropdownMenuItem(value:48,child:Text('48 hours')),
              DropdownMenuItem(value:72,child:Text('72 hours')),
              DropdownMenuItem(value:168,child:Text('7 days')),
            ],onChanged:(v){if(v!=null)update(()=>hours=v);}),
          if(edit&&!changeRevealTime)const Text('The existing reveal time is preserved.',
            style:TextStyle(fontSize:12,color:BlinkColors.muted)),
        ])),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
          FilledButton(onPressed:(){
            final opts=options.text.split('\n').map((x)=>x.trim())
              .where((x)=>x.isNotEmpty).toList();
            if(prompt.text.trim().length<5||opts.length<2||opts.length>5||
              correct>=opts.length){
              liveNotice(ctx,'Enter a valid question, 2–5 answers and the correct position.');
              return;
            }
            Navigator.pop(ctx,{
              'prompt':prompt.text.trim(),'options':opts,'correctIndex':correct,
              'visibility':anonymous?'ANONYMOUS':'NAMED',
              if(!edit||changeRevealTime)'revealAt':DateTime.now().toUtc()
                .add(Duration(hours:hours)).toIso8601String(),
            });
          },child:Text(edit?'Save':'Publish')),
        ],
      )));
    prompt.dispose();options.dispose();
    if(data==null)return;
    try{
      await LiveApi.call(edit?'PATCH':'POST',
        edit?'/secrets/'+Uri.encodeComponent(field(existing,'id')):'/secrets',data);
      await _load();
    }catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Future<void> _act(String path,Map<String,dynamic> data)async{
    try{await LiveApi.call('POST',path,data);await _load();}
    catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  @override Widget build(BuildContext context){
    final visible=secrets.where((raw){
      final s=obj(raw);
      return filter=='all'||(filter=='mine'&&s['isMine']==true)||
        (filter=='answered'&&s['myGuess']!=null);
    }).toList();
    return Scaffold(appBar:AppBar(title:const BlinkBrandedTitle('Blink Secrets'),actions:[
      IconButton(onPressed:()=>_create(),tooltip:'Create Secret',
        icon:const Icon(Icons.add_circle_outline)),
    ]),body:loading?const Center(child:CircularProgressIndicator(color:BlinkColors.orange))
      :error!=null?liveError(error,_load)
      :RefreshIndicator(onRefresh:_load,child:ListView(
        padding:const EdgeInsets.all(12),children:[
          const BlinkFeatureHero(
            eyebrow:'ANONYMOUS · CURIOUS · HUMAN',
            title:'Share a secret. Reveal a surprise.',
            subtitle:'Ask what matters, guess the answers, and let the truth unfold.',
            icon:Icons.lock_open_rounded,
            mood:BlinkMood.studio,
            margin:EdgeInsets.fromLTRB(0,0,0,18),
          ),
          if(points!=null)BlinkProCard(child:Column(
            crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[
              const Icon(Icons.stars_rounded,color:BlinkColors.orange,size:28),
              const SizedBox(width:12),
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('$points BP',style:Theme.of(context).textTheme.titleLarge),
                const Text('Your verified Blink Points',style:TextStyle(color:BlinkColors.muted)),
              ])),
            ]),
            if(reward!=null)Padding(
              padding:const EdgeInsets.only(top:12),
              child:Wrap(children:[BlinkInfoPill('+$reward BP per correct guess',
                icon:Icons.verified_rounded,highlight:true)])),
          ])),
          const SizedBox(height:12),
          BlinkAdaptiveSegments<String>(segments:const [
            ButtonSegment(value:'all',label:Text('Explore')),
            ButtonSegment(value:'mine',label:Text('My Secrets')),
            ButtonSegment(value:'answered',label:Text('Answered')),
          ],selected:{filter},onChanged:(values)=>
            setState(()=>filter=values.first)),
          const SizedBox(height:12),
          const BlinkSectionBand(
            title: 'Stories worth guessing',
            eyebrow: 'ANONYMOUS STORIES',
            subtitle: 'Explore prompts, guess and uncover answers.',
            icon: Icons.auto_awesome_rounded,
            mood: BlinkMood.studio,
            padding: EdgeInsets.fromLTRB(3, 3, 3, 13),
          ),
          if(visible.isEmpty)BlinkExperienceState(
            title: 'No secrets to show',
            subtitle: 'Create a question or explore another category.',
            icon: Icons.lock_open_rounded,
            action: () => _create(),
            actionLabel: 'Create a Secret',
          ),
          ...visible.map((raw){
            final item=obj(raw),id=field(item,'id'),selected=item['myGuess'];
            final choices=arr(item['options']),reveal=item['revealed']==true;
            final own=item['isMine']==true;
            return BlinkProCard(child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[
                  Container(width:45,height:45,decoration:BoxDecoration(
                    color:BlinkColors.orangeSoft,borderRadius:BorderRadius.circular(14)),
                    child:const Icon(Icons.lock_open_outlined,color:BlinkColors.orangeDark)),
                  const SizedBox(width:11),
                  Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Text('BLINK SECRET · '+(own?'YOUR QUESTION':'DISCOVER'),
                      style:const TextStyle(fontSize:10,letterSpacing:.7,
                        color:BlinkColors.orangeDark,fontWeight:FontWeight.w800)),
                    const SizedBox(height:4),
                    Text(field(item,'prompt'),maxLines:5,overflow:TextOverflow.ellipsis,
                      style:Theme.of(context).textTheme.titleMedium),
                  ])),
                  if(item['canEdit']==true)IconButton(
                    tooltip:'Edit your Secret',icon:const Icon(Icons.edit_outlined,
                      color:BlinkColors.orange),onPressed:()=>_create(item)),
                ]),
                const SizedBox(height:12),
                Wrap(spacing:7,runSpacing:7,children:[
                  BlinkInfoPill(own?'Your Secret':field(item['author'],'name','Anonymous'),
                    icon:Icons.person_outline_rounded,highlight:true),
                  BlinkInfoPill(reveal?'Revealed':'Reveal scheduled',
                    icon:Icons.schedule_outlined),
                ]),
                const SizedBox(height:10),
                ...choices.asMap().entries.map((entry)=>RadioListTile<int>(
                  title:Text(entry.value.toString()),
                  value:entry.key,groupValue:selected is int?selected:null,
                  onChanged:own||selected!=null||reveal?null:(index){
                    if(index!=null)_act('/secrets/'+Uri.encodeComponent(id)+'/guess',
                      {'selectedIndex':index});
                  })),
                if(reveal||own)Text('Correct answer: '+
                  (item['correctIndex'] is int
                    ?'Option '+((item['correctIndex'] as int)+1).toString()
                    :'Pending'),
                  style:const TextStyle(fontWeight:FontWeight.w700)),
                if(!reveal)Text('Reveals: '+field(item,'revealAt')),
                Wrap(spacing:7,children:['🧡','❤️','😮','😂','👏'].map((emoji)=>TextButton(
                  onPressed:()=>_act('/secrets/'+Uri.encodeComponent(id)+'/react',
                    {'emoji':emoji}),child:Text(emoji))).toList()),
                Text(field(item,'guessCount','0')+' guesses · Earned '+
                  field(item,'myReward','0')+' BP'),
              ]));
          }),
        ])),
    );
  }
}

String heartDisplayName(Map<String,dynamic> heart) {
  if (heart['side'] == 'incoming' && heart['revealed'] != true) return 'Anonymous sender';
  return field(heart['person'], 'name', 'Blink member');
}

class LiveHeartsScreen extends StatefulWidget {
  const LiveHeartsScreen({super.key});
  @override State<LiveHeartsScreen> createState() => _HeartsState();
}
class _HeartsState extends State<LiveHeartsScreen> with ForegroundSync<LiveHeartsScreen> {
  int _generation = 0;
  List<dynamic> threads = [];
  String? error;
  bool loading = true;
  @override bool get syncOnHeartEvents => true;
  @override int get syncIntervalSeconds => 2;
  @override Future<void> refreshFromServer() => _load();
  @override void initState(){super.initState(); _load();}
  Future<void> _load() async {
    final request = ++_generation;
    try {
      final result = await Future.wait([LiveApi.call('GET','/hearts/incoming'), LiveApi.call('GET','/hearts/sent')]);
      final rows = [...arr(result[0]), ...arr(result[1])];
      rows.sort((a,b) => field(b,'updatedAt').compareTo(field(a,'updatedAt')));
      if(mounted && request == _generation) setState(() {threads=rows; loading=false; error=null;});
    } catch(e) {
      if(mounted && request == _generation) setState(() {if(threads.isEmpty) error=e.toString(); loading=false;});
    }
  }
  Future<void> _send() async {
    final id = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const _HeartComposer()));
    if (!mounted || id == null) return;
    await _load();
    if (!mounted) return;
    await _open(id);
  }
  Future<void> _open(String id) async {
    if (id.isEmpty) return;
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => LiveHeartThreadScreen(id:id)));
    if(mounted) await _load();
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const BlinkBrandedTitle('Hearts'), actions: [
      IconButton(tooltip:'New Heart', onPressed:_send, icon:const Icon(Icons.edit_outlined)),
    ]),
    body: RefreshIndicator(onRefresh:_load, child: ListView(
      physics:const AlwaysScrollableScrollPhysics(),
      padding:const EdgeInsets.fromLTRB(16,12,16,90), children:[
        Container(padding:const EdgeInsets.all(12),
          decoration:BoxDecoration(color:blinkTint(context),borderRadius:BorderRadius.circular(16)),
          child:Row(children:[
            const Icon(Icons.favorite_rounded,color:BlinkColors.orange,size:26),
            const SizedBox(width:12),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('Messages with meaning',style:Theme.of(context).textTheme.titleMedium),
              const Text('Private until you choose to reveal.',style:TextStyle(fontSize:12)),
            ])),
          ])),
        const SizedBox(height:16),
        Text('Conversations',style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:8),
        if(loading) const Center(child:Padding(padding:EdgeInsets.all(24),child:CircularProgressIndicator())),
        if(error != null) liveError(error,_load),
        if(!loading && error==null && threads.isEmpty)
          const Padding(padding:EdgeInsets.all(20),child:Text('No Hearts yet. Start a private conversation.',textAlign:TextAlign.center)),
        ...threads.map((raw) {
          final h=obj(raw), messages=arr(obj(raw)['messages']);
          final last=messages.isEmpty? <String,dynamic>{}:obj(messages.last);
          final incoming=h['side']=='incoming';
          final status=field(h,'status','PENDING');
          final name=heartDisplayName(h);
          return ListTile(
            contentPadding:const EdgeInsets.symmetric(vertical:5,horizontal:0),
            leading:incoming && h['revealed']!=true
              ? const CircleAvatar(backgroundColor:BlinkColors.orangeSoft,child:Icon(Icons.favorite_border,color:BlinkColors.orange))
              :liveAvatar(h['person']),
            title:Text(name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),
            subtitle:Text((last['fromMe']==true?'You: ':'')+field(last,'text','Private Heart'),maxLines:2,overflow:TextOverflow.ellipsis),
            trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[
              Text(incoming?'Received':'Sent',style:const TextStyle(fontSize:10,color:BlinkColors.muted)),
              Text(status=='ACCEPTED'?(h['revealed']==true?'Revealed':'Accepted'):status=='DECLINED'?'Declined':'Pending',
                style:const TextStyle(fontSize:11,color:BlinkColors.orangeDark,fontWeight:FontWeight.w700)),
            ]),
            onTap:()=>_open(field(h,'id')),
          );
        }),
      ])),
    floatingActionButton:FloatingActionButton.extended(onPressed:_send,icon:const Icon(Icons.favorite_border),label:const Text('Send Heart')),
  );
}

class _HeartComposer extends StatefulWidget {
  const _HeartComposer();
  @override State<_HeartComposer> createState()=>_HeartComposerState();
}
class _HeartComposerState extends State<_HeartComposer> {
  final search=TextEditingController(), message=TextEditingController();
  Timer? _debounce;
  int _generation=0;
  List<dynamic> found=[];
  Map<String,dynamic>? selected;
  bool searching=false,sending=false;
  String? error;
  @override void dispose(){_debounce?.cancel();search.dispose();message.dispose();super.dispose();}
  void _search(String value) {
    _debounce?.cancel();
    final request=++_generation;
    setState(() {found=[]; error=null; searching=value.trim().length>=2;});
    if(value.trim().length<2)return;
    _debounce=Timer(const Duration(milliseconds:350),() async{
      try{
        final rows=arr(await LiveApi.call('GET','/hearts/people?search='+Uri.encodeQueryComponent(value.trim())));
        if(mounted&&request==_generation)setState((){found=rows;searching=false;});
      }catch(e){if(mounted&&request==_generation)setState((){error=e.toString();searching=false;});}
    });
  }
  Future<void> _send() async {
    if(sending||selected==null||message.text.trim().isEmpty)return;
    setState(()=>sending=true);
    try{
      final data=obj(await LiveApi.call('POST','/hearts',{'receiverId':field(selected,'id'),'text':message.text.trim()}));
      if(mounted)Navigator.pop(context,field(data,'id'));
    }catch(e){if(mounted)setState((){error=e.toString();sending=false;});}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('New Heart')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(18),children:[
      const Text('To',style:TextStyle(fontWeight:FontWeight.w700,fontSize:16)),
      const SizedBox(height:8),
      if(selected==null)...[
        TextField(controller:search,onChanged:_search,decoration:const InputDecoration(hintText:'Search a Blink member',prefixIcon:Icon(Icons.search))),
        if(searching)const LinearProgressIndicator(),
        if(!searching&&search.text.trim().length>=2&&found.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('No matching members.')),
        ...found.map((raw)=>ListTile(leading:liveAvatar(raw),title:Text(field(raw,'name')),trailing:const Icon(Icons.chevron_right),
          onTap:()=>setState(()=>selected=obj(raw)))),
      ]else ListTile(contentPadding:EdgeInsets.zero,leading:liveAvatar(selected),title:Text(field(selected,'name')),
        trailing:IconButton(tooltip:'Change recipient',onPressed:()=>setState(()=>selected=null),icon:const Icon(Icons.close))),
      const SizedBox(height:20),
      const Text('Your message',style:TextStyle(fontWeight:FontWeight.w700,fontSize:16)),
      const SizedBox(height:8),
      TextField(controller:message,onChanged:(_)=>setState((){}),maxLength:2000,minLines:5,maxLines:9,
        textCapitalization:TextCapitalization.sentences,decoration:const InputDecoration(hintText:'Write something from the heart...',alignLabelWithHint:true)),
      const ListTile(contentPadding:EdgeInsets.zero,leading:Icon(Icons.lock_outline),title:Text('Sent anonymously'),subtitle:Text('Only you can reveal your identity after acceptance.')),
      if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:12),
      FilledButton.icon(onPressed:sending||selected==null||message.text.trim().isEmpty?null:_send,
        icon:const Icon(Icons.favorite_border),label:Text(sending?'Sending…':'Send anonymously')),
    ])),
  );
}

class LiveHeartThreadScreen extends StatefulWidget {
  final String id;
  const LiveHeartThreadScreen({super.key,required this.id});
  @override State<LiveHeartThreadScreen> createState()=>_HeartThreadState();
}
class _HeartThreadState extends State<LiveHeartThreadScreen> with ForegroundSync<LiveHeartThreadScreen> {
  int _generation=0;
  final message=TextEditingController();
  Map<String,dynamic> data={};
  String? error;
  bool busy=false;
  @override bool get syncOnHeartEvents=>true;
  @override int get syncIntervalSeconds=>2;
  @override Future<void> refreshFromServer() async {if(!busy)await _load();}
  @override void initState(){super.initState();_load();}
  @override void dispose(){message.dispose();super.dispose();}
  String get _path=>'/hearts/'+Uri.encodeComponent(widget.id);
  Future<void> _load() async {
    final request=++_generation;
    try{
      final value=obj(await LiveApi.call('GET',_path));
      if(mounted&&request==_generation)setState((){data=value;error=null;});
    }catch(e){if(mounted&&request==_generation&&data.isEmpty)setState(()=>error=e.toString());}
  }
  Future<bool> _action(String suffix,[Map<String,dynamic>? body])async{
    if(busy)return false;
    setState(()=>busy=true);
    ++_generation;
    try{await LiveApi.call('POST','$_path/$suffix',body);await _load();return true;}
    catch(e){if(mounted)liveNotice(context,e.toString());return false;}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _confirm(String action)async{
    final reveal=action=='reveal';
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(reveal?'Reveal your identity?':'Block this sender?'),
      content:Text(reveal?'Your name, photo and profile will become permanently visible to this recipient. This cannot be undone.':'They will no longer be able to send you Hearts.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(reveal?'Reveal me':'Block'))]));
    if(yes==true&&mounted)await _action(action);
  }
  Future<void> _deleteHeart(Map<String,dynamic> item) async {
    if (busy || item['fromMe'] != true) return;
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Delete this Heart?'),
      content:const Text('This message will be removed for both people. The remaining conversation stays.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
    if(yes!=true||!mounted)return;
    setState(()=>busy=true);++_generation;
    try{await LiveApi.call('DELETE','$_path/messages/'+Uri.encodeComponent(field(item,'id')));await _load();}
    catch(e){if(mounted)liveNotice(context,e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _messageOptions(Map<String,dynamic> item)async{
    final choice=await showModalBottomSheet<String>(context:context,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
      ListTile(leading:const Icon(Icons.edit_outlined),title:const Text('Edit Heart'),onTap:()=>Navigator.pop(ctx,'edit')),
      ListTile(leading:const Icon(Icons.delete_outline),title:const Text('Delete Heart'),onTap:()=>Navigator.pop(ctx,'delete')),
    ])));
    if(!mounted)return;
    if(choice=='edit')await _editMessage(item);
    if(choice=='delete')await _deleteHeart(item);
  }
  Future<void> _clearChat()async{
    if(busy||data.isEmpty)return;
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Clear conversation?'),content:const Text('Your history will be hidden for you only. The other participant keeps their messages.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Clear chat'))]));
    if(yes!=true||!mounted)return;
    setState(()=>busy=true);++_generation;
    try{await LiveApi.call('DELETE',_path);if(mounted)Navigator.pop(context);}
    catch(e){if(mounted)liveNotice(context,e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _editMessage(dynamic raw)async{
    final item=obj(raw),id=field(raw,'id');
    if(id.isEmpty||item['fromMe']!=true||busy)return;
    final controller=TextEditingController(text:field(item,'text'));
    final edited=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Edit message'),content:TextField(controller:controller,maxLength:2000,maxLines:4),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:const Text('Save'))]));
    controller.dispose();
    if(edited==null||edited.isEmpty||!mounted)return;
    setState(()=>busy=true);++_generation;
    try{await LiveApi.call('PATCH','$_path/messages/'+Uri.encodeComponent(id),{'text':edited});await _load();}
    catch(e){if(mounted)liveNotice(context,e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context){
    final incoming=data['side']=='incoming', accepted=data['status']=='ACCEPTED', revealed=data['revealed']==true;
    final blocked=data['blockedByMe']==true;
    final name=heartDisplayName(data), person=obj(data['person']);
    final canProfile=(!incoming||revealed)&&field(person,'id').isNotEmpty;
    final messages=arr(data['messages']);
    return Scaffold(appBar:AppBar(title:InkWell(onTap:canProfile?()=>Navigator.push(context,MaterialPageRoute<void>(
      builder:(_)=>LivePublicProfileScreen(userId:field(person,'id')))):null,
      child:Row(children:[
        if(canProfile)liveAvatar(person,radius:17) else const CircleAvatar(radius:17,child:Icon(Icons.favorite_border,size:19)),
        const SizedBox(width:9),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(data.isEmpty?'Heart conversation':name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:16)),
          Text(revealed?'Identity revealed':incoming?'Anonymous sender':'Your identity is private',style:const TextStyle(fontSize:11,color:BlinkColors.muted)),
        ])),
      ])),actions:[
        if(data.isNotEmpty)IconButton(tooltip:'Clear conversation for me',onPressed:busy?null:_clearChat,icon:const Icon(Icons.delete_sweep_outlined)),
        if(incoming&&!blocked)IconButton(tooltip:'Block sender',onPressed:busy?null:()=>_confirm('block'),icon:const Icon(Icons.block_outlined)),
      ]),
      body:Column(children:[
        if(error!=null)liveError(error,_load),
        if(data.isEmpty&&error==null)const LinearProgressIndicator(),
        if(incoming&&data['status']=='PENDING'&&!blocked)Padding(padding:const EdgeInsets.all(12),child:Column(children:[
          const Text('Accept this Heart to reply privately.'),
          Row(children:[
            Expanded(child:OutlinedButton(onPressed:busy?null:()=>_action('respond',{'status':'DECLINED'}),child:const Text('Decline'))),
            const SizedBox(width:8),
            Expanded(child:FilledButton(onPressed:busy?null:()=>_action('respond',{'status':'ACCEPTED'}),child:const Text('Accept'))),
          ]),
        ])),
        if(!incoming&&accepted&&!revealed)TextButton.icon(onPressed:busy?null:()=>_confirm('reveal'),
          icon:const Icon(Icons.visibility_outlined),label:const Text('Reveal my Blink identity')),
        if(blocked)const Padding(padding:EdgeInsets.all(12),child:Text('Sender blocked.')),
        Expanded(child:ListView.builder(reverse:true,padding:const EdgeInsets.all(12),itemCount:messages.length,itemBuilder:(_,i){
          final item=obj(messages[messages.length-1-i]),mine=item['fromMe']==true;
          return BlinkChatBubble(mine:mine,onLongPress:mine?()=>_messageOptions(item):null,
            time:blinkChatTime(context,field(item,'createdAt')),child:Column(mainAxisSize:MainAxisSize.min,
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(field(item,'text')),
                if(item['editedAt']!=null)const Text('Edited',style:TextStyle(fontSize:10)),
              ]));
        })),
        if(data.isNotEmpty&&!blocked&&(!incoming||accepted))
          BlinkChatComposer(controller:message,busy:busy,onSend:()async{
            final text=message.text.trim();
            if(text.isNotEmpty&&await _action('messages',{'text':text})&&mounted&&message.text.trim()==text)message.clear();
          }),
      ]));
  }
}

class LiveIrlScreen extends StatefulWidget{
  const LiveIrlScreen({super.key});
  @override State<LiveIrlScreen> createState()=>_IrlState();
}
class _IrlState extends State<LiveIrlScreen>{
  List<dynamic> plans=[];String? error;bool loading=true;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{try{final r=arr(await LiveApi.call('GET','/irl/plans'));
      if(mounted)setState((){plans=r;error=null;loading=false;});}
    catch(e){if(mounted)setState((){error=e.toString();loading=false;});}}
  Future<void> _create()async{
    final title=TextEditingController(),desc=TextEditingController(),place=TextEditingController();
    var start=DateTime.now().add(const Duration(days:1));var category='Hangout';
    final data=await showDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
      title:const Text('Create IRL plan'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:title,decoration:const InputDecoration(labelText:'Title')),
        TextField(controller:desc,decoration:const InputDecoration(labelText:'Description')),
        TextField(controller:place,decoration:const InputDecoration(labelText:'Place')),
        DropdownButton<String>(value:category,isExpanded:true,items:['Hangout','Sports','Gaming','Food','Shopping','Other']
          .map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)update(()=>category=v);}),
        TextButton.icon(icon:const Icon(Icons.event),label:Text('Starts: ${start.toLocal()}'),
          onPressed:()async{final d=await showDatePicker(context:ctx,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)),initialDate:start);
            if(d==null||!ctx.mounted)return;
            final t=await showTimePicker(context:ctx,initialTime:TimeOfDay.fromDateTime(start));
            if(t!=null)update(()=>start=DateTime(d.year,d.month,d.day,t.hour,t.minute));}),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,{'title':title.text,'category':category,
          'description':desc.text,'place':place.text,'startsAt':start.toUtc().toIso8601String()}),
          child:const Text('Create'))],
    )));
    title.dispose();desc.dispose();place.dispose();
    if(data==null)return;
    try{await LiveApi.call('POST','/irl/plans',data);await _load();}
    catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Future<void> _interest(String id)async{
    try{await LiveApi.call('POST','/irl/plans/$id/interest',{'reply':'Interested in joining'});await _load();}
    catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const BlinkBrandedTitle('IRL Plans'),actions:[
      IconButton(tooltip:'Create plan',onPressed:_create,icon:const Icon(Icons.add))]),
    body:loading?const Center(child:CircularProgressIndicator()):error!=null?liveError(error,_load):
      RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(12),children:[
        if(plans.isEmpty)const ListTile(title:Text('No plans from your Blink friends yet.')),
        ...plans.map((p){final plan=obj(p);final id=field(plan,'id');
          return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(field(plan,'title'),style:Theme.of(context).textTheme.titleMedium),
            Text(field(plan,'category')+' · '+field(plan,'place')),
            Text(field(plan,'description')),
            Text('Starts: ${field(plan,'startsAt')}'),
            Wrap(children:[
              TextButton(onPressed:()=>_interest(id),child:const Text('Interested')),
              TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute<void>(
                builder:(_)=>LiveIrlChatScreen(planId:id,title:field(plan,'title')))),
                child:const Text('Plan chat')),
            ]),
          ])));
        }),
      ])),
  );
}

class LiveIrlChatScreen extends StatefulWidget{
  final String planId,title;
  const LiveIrlChatScreen({super.key,required this.planId,required this.title});
  @override State<LiveIrlChatScreen> createState()=>_IrlChatState();
}
class _IrlChatState extends State<LiveIrlChatScreen> with ForegroundSync<LiveIrlChatScreen> {
  int _syncLoadGeneration=0;
  final text=TextEditingController();
  List<dynamic> messages=[];
  String? error;
  String myId='',bearer='';
  bool busy=false,loading=true,authorized=false,picking=false,opening=false;
  XFile? attachment;
  String get base=>'/irl/plans/'+Uri.encodeComponent(widget.planId);
  @override Future<void> refreshFromServer()=>_load();
  @override void initState(){super.initState();_load();}
  @override void dispose(){text.dispose();super.dispose();}
  Future<void> _load() async {
    final request=++_syncLoadGeneration;
    try{
      final data=obj(await LiveApi.call('GET',base+'/messages'));
      final user=await BlinkAuthApi.cachedUser();
      final token=await BlinkAuthApi.getToken();
      if(mounted&&request==_syncLoadGeneration)setState((){
        messages=arr(data['messages']);myId=field(user,'id');bearer=token??'';
        error=null;loading=false;authorized=true;
      });
    }catch(e){
      if(mounted&&request==_syncLoadGeneration)setState((){
        error=e.toString();loading=false;authorized=false;messages=[];bearer='';
      });
    }
  }
  Future<void> _pick()async{
    if(busy||picking||!authorized)return;
    setState(()=>picking=true);
    try{
      final picked=await pickPlanAttachment(context);
      if(mounted&&picked!=null)setState(()=>attachment=picked);
    }catch(e){if(mounted)liveNotice(context,e.toString());}
    finally{if(mounted)setState(()=>picking=false);}
  }
  Future<void> _send()async{
    final draft=text.text.trim(),file=attachment;
    if(busy||picking||!authorized||(draft.isEmpty&&file==null))return;
    setState(()=>busy=true);
    try{
      if(file==null)await LiveApi.call('POST',base+'/messages',{'text':draft});
      else await sendPlanAttachment(base,file,draft);
      if(!mounted)return;
      if(text.text.trim()==draft)text.clear();
      setState(()=>attachment=null);
      await _load();
    }catch(e){if(mounted)liveNotice(context,e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _open(Map<String,dynamic> m)async{
    if(opening||!authorized)return;
    opening=true;
    try{await openPlanAttachment(context,base,m);}
    catch(e){if(mounted)liveNotice(context,e.toString());}
    finally{opening=false;}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
      Text(widget.title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),
      Text('Private plan chat',style:TextStyle(fontSize:11,color:Theme.of(context).colorScheme.onSurfaceVariant)),
    ])),
    body:Column(children:[
      Expanded(child:loading?const Center(child:CircularProgressIndicator()):error!=null?liveError(error,_load):
        RefreshIndicator(onRefresh:_load,child:ListView.builder(reverse:true,
          physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.symmetric(vertical:10),
          itemCount:messages.isEmpty?1:messages.length,itemBuilder:(_,i){
            if(messages.isEmpty)return const Center(child:Text('Start the plan conversation.'));
            final m=obj(messages[messages.length-1-i]),hasFile=field(m,'attachmentName').isNotEmpty;
            return BlinkChatBubble(mine:myId.isNotEmpty&&field(m,'senderId')==myId,
              sender:field(m['sender'],'name','Blink member'),time:blinkChatTime(context,field(m,'createdAt')),
              child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
                if(hasFile)PlanChatAttachment(message:m,base:base,bearer:bearer,onOpen:()=>_open(m)),
                if(field(m,'text').isNotEmpty)Text(field(m,'text')),
              ]));
          }))),
      if(authorized&&attachment!=null)ListTile(dense:true,leading:const Icon(Icons.attach_file),
        title:Text(attachment!.name,maxLines:1,overflow:TextOverflow.ellipsis),
        subtitle:const Text('Ready to send'),
        trailing:IconButton(tooltip:'Remove attachment',onPressed:busy?null:()=>setState(()=>attachment=null),icon:const Icon(Icons.close))),
      if(authorized)BlinkChatComposer(controller:text,onSend:_send,onAttach:_pick,busy:busy||picking,pending:attachment!=null),
    ]),
  );
}
