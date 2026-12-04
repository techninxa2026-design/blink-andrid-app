import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../widgets/blink_chat_ui.dart';
import '../widgets/blink_image_preview.dart';
import '../core/foreground_sync.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../widgets/ui.dart';
import '../widgets/blink_motion.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../core/blink_auth_api.dart';
import '../core/live_api.dart';
import '../core/theme.dart';

const _exchangeKinds = <String>['OFFER', 'REQUEST', 'ADVICE', 'COLLABORATION'];
const _exchangeCurrencies = <String>['BDT','USD','EUR','GBP','INR','AED','SAR','CAD','AUD','SGD'];

Future<dynamic> _exchangeMultipart(String method, String path,
    Map<String, String> values, List<XFile> images) async {
  final token = await BlinkAuthApi.getToken();
  if (token == null || token.isEmpty) throw const LiveApiError('Please sign in again.');
  final request = http.MultipartRequest(method, Uri.parse(LiveApi.root + path));
  request.headers['Authorization'] = 'Bearer $token';
  request.fields.addAll(values);
  for (final image in images.take(4)) {
    final name = image.name.toLowerCase();
    final subtype = name.endsWith('.png') ? 'png' : name.endsWith('.webp') ? 'webp' : 'jpeg';
    request.files.add(await http.MultipartFile.fromPath('files', image.path,
        contentType: MediaType('image', subtype)));
  }
  final stream = await request.send().timeout(const Duration(minutes: 3));
  final response = await http.Response.fromStream(stream);
  dynamic data;
  try { data = jsonDecode(response.body); } catch (_) { data = null; }
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw LiveApiError(data is Map
        ? (data['message'] is List ? (data['message'] as List).join(', ') : (data['message'] ?? 'Save failed').toString())
        : 'Save failed (HTTP ' + response.statusCode.toString() + ')');
  }
  return data;
}

class FullExchangeScreen extends StatefulWidget {
  const FullExchangeScreen({super.key});
  @override State<FullExchangeScreen> createState() => _FullExchangeScreenState();
}
class _FullExchangeScreenState extends State<FullExchangeScreen> with ForegroundSync<FullExchangeScreen> {
  int _syncLoadGeneration = 0;
  @override
  Future<void> refreshFromServer() => _load(silent: true);
  final search = TextEditingController();
  String kind = '', error = '', userId = '';
  bool mine = false, loading = true;
  int page = 1, pages = 1;
  List<dynamic> posts = [];
  @override void initState() { super.initState(); _load(); }
  @override void dispose() { search.dispose(); super.dispose(); }

  Future<void> _load({int? next, bool silent = false}) async {
    final request = ++_syncLoadGeneration;
    if (next != null) page = next;
    if (!silent) setState(() { loading = true; error = ''; });
    try {
      final params = <String, String>{'page': '$page'};
      if (search.text.trim().isNotEmpty) params['search'] = search.text.trim();
      if (kind.isNotEmpty) params['kind'] = kind;
      if (mine) params['mine'] = 'true';
      final response = obj(await LiveApi.call('GET',
          '/Exchange?' + Uri(queryParameters: params).query));
      final user = await BlinkAuthApi.cachedUser();
      if (!mounted || request != _syncLoadGeneration) return;
      setState(() {
        userId = field(user, 'id');
        posts = arr(response['items']);
        error = '';
        pages = int.tryParse(field(response, 'pages', '1')) ?? 1;
        loading = false;
      });
    } catch (e) { if (mounted && request == _syncLoadGeneration) setState(() { loading = false; error = e.toString(); }); }
  }

  Future<void> _openEditor([Map<String, dynamic>? post]) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => FullExchangeEditor(post: post)));
    if (changed == true) _load(next: 1);
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const BlinkBrandedTitle('Blink Exchange'), actions: [
      IconButton(tooltip: 'Create an Exchange post', icon: const Icon(Icons.add_circle_outline),
          onPressed: () => _openEditor()),
    ]),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Column(children: [
        TextField(controller: search, textInputAction: TextInputAction.search,
          decoration: InputDecoration(hintText: 'Search services, skills and requests',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward),
              onPressed: () => _load(next: 1))),
          onSubmitted: (_) => _load(next: 1)),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, constraints) {
          final categories = DropdownButtonFormField<String>(
            key: ValueKey(kind),
            initialValue: kind,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Service type'),
            items: [const DropdownMenuItem(value: '', child: Text('All types')),
              ..._exchangeKinds.map((k) => DropdownMenuItem(value: k,
                child: Text(k, overflow: TextOverflow.ellipsis)))],
            onChanged: (v) { kind = v ?? ''; _load(next: 1); },
          );
          final own = FilterChip(label: const Text('My posts'), selected: mine,
            selectedColor: BlinkColors.orangeSoft,
            onSelected: (v) { mine = v; _load(next: 1); });
          if (constraints.maxWidth < 380) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              categories,
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: own),
            ]);
          }
          return Row(children: [
            Expanded(child: categories),
            const SizedBox(width: 10),
            own,
          ]);
        }),
      ])),
      Expanded(child: loading ? const Center(child: CircularProgressIndicator(color: BlinkColors.orange))
        : error.isNotEmpty ? liveError(error, () => _load())
        : RefreshIndicator(onRefresh: _load, child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          children: [
            const BlinkFeatureHero(
              eyebrow:'SKILLS · SERVICES · POSSIBILITIES',
              title:'Make a better exchange.',
              subtitle:'Connect over real skills, negotiate privately and discover your next collaboration.',
              icon:Icons.handshake_rounded,
              mood:BlinkMood.exchange,
              margin:EdgeInsets.fromLTRB(0,0,0,18),
            ),
            BlinkSectionBand(
              eyebrow: 'LIVE EXCHANGE BOARD',
              title: mine ? 'Your posts' : 'Explore opportunities',
              subtitle: posts.length.toString() + ' posts in this view',
              mood: BlinkMood.exchange,
              icon: Icons.swap_horiz_rounded,
              padding: const EdgeInsets.fromLTRB(3, 0, 3, 13)),
            if (posts.isEmpty) BlinkExperienceState(
              title: 'No opportunities found',
              subtitle: 'Try another filter, or publish an offer of your own.',
              icon: Icons.handshake_outlined,
              mood: BlinkMood.exchange,
              action: () => _openEditor(),
              actionLabel: 'Create Exchange post'),
            ...posts.map((raw) {
              final p = obj(raw), own = field(p, 'authorId') == userId;
              return BlinkProListCard(
                icon:own ? Icons.workspace_premium_rounded : Icons.handshake_rounded,
                eyebrow:own ? 'YOUR EXCHANGE POST' : 'BLINK EXCHANGE',
                title:field(p,'title'),
                subtitle:field(p,'description'),
                badges:[
                  BlinkInfoPill(field(p,'kind','OFFER'),icon:Icons.swap_horiz_rounded,
                    highlight:true),
                  BlinkInfoPill(field(p,'status','OPEN'),
                    icon:Icons.circle_outlined),
                  if(field(p['author'],'name').isNotEmpty)
                    BlinkInfoPill(field(p['author'],'name'),
                      icon:Icons.account_circle_outlined),
                ],
                trailing:own ? IconButton(
                  tooltip:'Edit my post',icon:const Icon(Icons.edit_outlined,
                    color:BlinkColors.orangeDark),onPressed:()=>_openEditor(p)) : null,
                footer:const Row(mainAxisAlignment:MainAxisAlignment.end,children:[
                  Text('Open negotiation',style:TextStyle(
                    color:BlinkColors.orangeDark,fontWeight:FontWeight.w800)),
                  SizedBox(width:6),Icon(Icons.arrow_forward_rounded,
                    color:BlinkColors.orangeDark,size:18),
                ]),
                onTap:()=>Navigator.push(context,MaterialPageRoute<void>(
                  builder:(_)=>FullExchangeDetail(id:field(p,'id')))).then((_){_load();}),
              );
            }),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(onPressed: page > 1 ? () => _load(next: page - 1) : null,
                icon: const Icon(Icons.chevron_left)),
              Text('Page $page / $pages'),
              IconButton(onPressed: page < pages ? () => _load(next: page + 1) : null,
                icon: const Icon(Icons.chevron_right)),
            ]),
          ],
        ))),
    ]),
  );
}

class FullExchangeEditor extends StatefulWidget {
  const FullExchangeEditor({super.key, this.post});
  final Map<String, dynamic>? post;
  @override State<FullExchangeEditor> createState() => _FullExchangeEditorState();
}
class _FullExchangeEditorState extends State<FullExchangeEditor> {
  late final title = TextEditingController(text: field(widget.post, 'title'));
  late final description = TextEditingController(text: field(widget.post, 'description'));
  late String kind = field(widget.post, 'kind', 'OFFER');
  late String status = field(widget.post, 'status', 'OPEN');
  List<XFile> images = [];
  bool busy = false;
  @override void dispose() { title.dispose(); description.dispose(); super.dispose(); }

  Future<void> _pick() async {
    try {
      final selected = await ImagePicker().pickMultiImage(imageQuality: 80, maxWidth: 1600);
      if (selected.length > 4 && mounted) liveNotice(context, 'Maximum 4 images; first four selected.');
      if (mounted) setState(() => images = selected.take(4).toList());
    } catch (e) { if (mounted) liveNotice(context, 'Could not choose images: $e'); }
  }

  Future<void> _save() async {
    if (busy) return;
    if (title.text.trim().length < 6 || description.text.trim().length < 20) {
      liveNotice(context, 'Title needs 6 characters and description needs 20 characters.');
      return;
    }
    setState(() => busy = true);
    try {
      final id = field(widget.post, 'id');
      await _exchangeMultipart(id.isEmpty ? 'POST' : 'PATCH',
        id.isEmpty ? '/Exchange' : '/Exchange/' + Uri.encodeComponent(id), {
          'title': title.text.trim(),
          'description': description.text.trim(),
          'kind': kind,
          if (id.isNotEmpty) 'status': status,
        }, images);
      if (mounted) Navigator.pop(context, true);
    } catch (e) { if (mounted) liveNotice(context, e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => BlinkCreateLayout(
    title: widget.post == null ? 'Create Exchange Post' : 'Edit Exchange Post',
    subtitle: 'Describe your offer clearly so the right people can respond.',
    icon: Icons.swap_horiz_rounded,
    busy: busy,
    primaryLabel: busy ? 'Saving Exchange...' : 'Save Exchange Post',
    onSubmit: _save,
    content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BlinkFormSection(
        heading: 'Post details',
        helper: 'A short title and useful details help others understand the exchange.',
        children: [
          TextField(
            controller: title,
            maxLength: 140,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Post title', hintText: 'What are you offering or looking for?',
              prefixIcon: Icon(Icons.title_rounded)),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: description,
            minLines: 4, maxLines: 8, maxLength: 5000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Description', alignLabelWithHint: true,
              hintText: 'Explain what you offer or need...'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: kind, isExpanded: true,
            decoration: const InputDecoration(labelText: 'Exchange type'),
            items: _exchangeKinds.map((k) =>
              DropdownMenuItem(value: k, child: Text(k,
                overflow: TextOverflow.ellipsis))).toList(),
            onChanged: busy ? null : (v) {
              if (v != null) setState(() => kind = v);
            },
          ),
          if (widget.post != null) ...[
            const SizedBox(height: 15),
            DropdownButtonFormField<String>(
              initialValue: status, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Post status'),
              items: ['OPEN', 'CLOSED'].map((k) =>
                DropdownMenuItem(value: k, child: Text(k))).toList(),
              onChanged: busy ? null : (v) {
                if (v != null) setState(() => status = v);
              },
            ),
          ],
        ],
      ),
      const SizedBox(height: 16),
      BlinkFormSection(
        heading: 'Photos',
        helper: 'Attach up to 4 images. Clear photos help people understand your post.',
        children: [
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: busy ? null : _pick,
            label: Text('Choose photos (${images.length}/4)'),
          )),
          if (images.isNotEmpty) ...[
            const SizedBox(height: 9),
            ...images.map((im) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.image_outlined, color: BlinkColors.orange),
              title: Text(im.name, maxLines: 1,
                overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                tooltip: 'Remove photo',
                icon: const Icon(Icons.close_rounded),
                onPressed: busy ? null : () => setState(() => images.remove(im)),
              ),
            )),
          ],
          if (widget.post != null) const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Choosing new photos will replace existing images.',
              style: TextStyle(fontSize: 12, color: BlinkColors.muted)),
          ),
        ],
      ),
    ]),
  );
}

class FullExchangeDetail extends StatefulWidget {
  const FullExchangeDetail({super.key, required this.id});
  final String id;
  @override State<FullExchangeDetail> createState() => _FullExchangeDetailState();
}
class _FullExchangeDetailState extends State<FullExchangeDetail> with ForegroundSync<FullExchangeDetail> {
  int _syncLoadGeneration = 0;
  @override
  Future<void> refreshFromServer() => _load();
  Map<String, dynamic> post = {};
  List<dynamic> threads = [];
  String myId = '', error = '';
  bool loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final request = ++_syncLoadGeneration;
    try {
      final data = obj(await LiveApi.call('GET', '/Exchange/' + Uri.encodeComponent(widget.id)));
      final user = await BlinkAuthApi.cachedUser();
      final currentId = field(user, 'id');
      List<dynamic> rows = [];
      if (field(data, 'authorId') == currentId) {
        rows = arr(await LiveApi.call('GET', '/Exchange/' + Uri.encodeComponent(widget.id) + '/chats'));
      }
      if (mounted && request == _syncLoadGeneration) setState(() {
        post = data; myId = currentId; threads = rows; loading = false; error = '';
      });
    } catch (e) { if (mounted && request == _syncLoadGeneration) setState(() { loading = false; error = e.toString(); }); }
  }
  Future<void> _delete() async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Delete this Exchange post?'),
      content: const Text('The post, conversations and offers may be removed permanently.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete'))],
    ));
    if (yes != true) return;
    try {
      await LiveApi.call('DELETE', '/Exchange/' + Uri.encodeComponent(widget.id));
      if (mounted) Navigator.pop(context);
    } catch (e) { if (mounted) liveNotice(context, e.toString()); }
  }
  Future<void> _startChat() async {
    try {
      final base = '/Exchange/' + Uri.encodeComponent(widget.id) + '/chats';
      var result = obj(await LiveApi.call('GET', base + '/mine'));
      var id = field(result, 'threadId');
      if (id.isEmpty) {
        result = obj(await LiveApi.call('POST', base));
        id = field(result, 'threadId');
      }
      if (id.isEmpty) throw const LiveApiError('Could not start negotiation.');
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute<void>(
        builder: (_) => FullExchangeThread(postId: widget.id, threadId: id,
          owner: false, title: field(post, 'title'))));
    } catch (e) { if (mounted) liveNotice(context, e.toString()); }
  }
  Future<void> _respond() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Reply to Exchange post'),
      content: TextField(controller: controller, maxLines: 4,
        decoration: const InputDecoration(labelText: 'Your response')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: const Text('Send'))]));
    controller.dispose();
    if (text == null || text.isEmpty) return;
    try {
      await LiveApi.call('POST', '/Exchange/' + Uri.encodeComponent(widget.id) + '/responses',
        {'message': text});
      _load();
    } catch (e) { if (mounted) liveNotice(context, e.toString()); }
  }
  Future<void> _ack(String id) async {
    try {
      await LiveApi.call('PATCH', '/Exchange/' + Uri.encodeComponent(widget.id) +
          '/responses/' + Uri.encodeComponent(id) + '/acknowledge');
      _load();
    } catch (e) { if (mounted) liveNotice(context, e.toString()); }
  }
  @override Widget build(BuildContext context) {
    final owner = myId.isNotEmpty && field(post, 'authorId') == myId;
    return Scaffold(appBar: AppBar(title: const BlinkBrandedTitle('Exchange Details'), actions: [
      if (owner) IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () async {
        final changed = await Navigator.push<bool>(context,
          MaterialPageRoute(builder: (_) => FullExchangeEditor(post: post)));
        if (changed == true) _load();
      }),
      if (owner) IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
    ]), body: loading ? const Center(child: CircularProgressIndicator())
      : error.isNotEmpty ? liveError(error, _load)
      : RefreshIndicator(onRefresh: _load, child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          BlinkFeatureHero(
            eyebrow:'BLINK EXCHANGE · DISCOVER',
            title:field(post,'title'),
            subtitle:'A space for skills, ideas and honest collaboration.',
            icon:Icons.handshake_rounded,
            mood:BlinkMood.exchange,
            margin:const EdgeInsets.fromLTRB(0,0,0,15),
          ),
          Wrap(spacing:8,runSpacing:8,children:[
            BlinkInfoPill(field(post,'kind','Service'),
              icon:Icons.swap_horiz_rounded,highlight:true),
            BlinkInfoPill(field(post,'status','OPEN'),
              icon:Icons.verified_outlined),
            BlinkInfoPill(field(post['author'],'name','Blink member'),
              icon:Icons.account_circle_outlined),
          ]),
          const SizedBox(height:16),
          BlinkProCard(
            mood:BlinkMood.exchange,
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('ABOUT THIS EXCHANGE',style:TextStyle(
                fontSize:10,letterSpacing:1.2,fontWeight:FontWeight.w900,
                color:BlinkColors.orangeDark)),
              const SizedBox(height:10),
              Text(field(post,'description'),
                style:TextStyle(color:Theme.of(context).colorScheme.onSurface,height:1.55)),
            ]),
          ),
          if (arr(post['media']).isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(height: 150, child: ListView(scrollDirection: Axis.horizontal, children: [
              ...arr(post['media']).map((m) => Padding(padding: const EdgeInsets.only(right: 9),
                child: ClipRRect(borderRadius: BorderRadius.circular(12),
                  child: BlinkZoomImage.network(LiveApi.root + '/Exchange/media/' +
                    Uri.encodeComponent(field(m, 'id')),
                    width: 170, height: 150, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(width: 170,
                      child: Icon(Icons.broken_image_outlined)))))) ,
            ])),
          ],
          const SizedBox(height: 18),
          if (!owner) ...[
            FilledButton.icon(onPressed: _startChat, icon: const Icon(Icons.forum_outlined),
              label: const Text('Open private negotiation')),
            OutlinedButton.icon(onPressed: _respond, icon: const Icon(Icons.reply_outlined),
              label: const Text('Send public response')),
          ],
          if (owner) ...[
            Text('Interested people (' + threads.length.toString() + ')',
              style: Theme.of(context).textTheme.titleLarge),
            ...threads.map((r) => BlinkProListCard(
              icon:Icons.forum_outlined,
              eyebrow:'PRIVATE NEGOTIATION',
              title:field(r['requester'],'name','Interested user'),
              subtitle:field(r,'updatedAt'),
              mood:BlinkMood.exchange,
              onTap:()=>Navigator.push(context,MaterialPageRoute<void>(
                builder:(_)=>FullExchangeThread(postId:widget.id,
                  threadId:field(r,'id'),title:field(post,'title'),owner:true))),
            )),
          ],
          const Divider(height: 32),
          Text('Responses', style: Theme.of(context).textTheme.titleLarge),
          ...arr(post['responses']).map((r) {
            final response = obj(r);
            return BlinkProListCard(
              icon:Icons.mode_comment_outlined,
              eyebrow:'PUBLIC RESPONSE',
              title:field(response['author'],'name','Blink member'),
              subtitle:field(response,'message'),
              mood:BlinkMood.exchange,
              trailing:owner&&response['acknowledgedAt']==null
                ?IconButton(tooltip:'Acknowledge response',
                  onPressed:()=>_ack(field(response,'id')),
                  icon:const Icon(Icons.done_all,color:BlinkColors.orange))
                :null,
            );
          }),
        ],
      )),
    );
  }
}

class FullExchangeThread extends StatefulWidget {
  const FullExchangeThread({super.key, required this.postId, required this.threadId,
    required this.owner, required this.title});
  final String postId, threadId, title;
  final bool owner;
  @override State<FullExchangeThread> createState() => _FullExchangeThreadState();
}
class _FullExchangeThreadState extends State<FullExchangeThread> with ForegroundSync<FullExchangeThread> {
  int _syncLoadGeneration = 0;
  @override
  Future<void> refreshFromServer() => _load();
  final text = TextEditingController();
  List<dynamic> messages = [];
  Map<String, dynamic> offer = {};
  bool loading = true, busy = false;
  String error = '';
  String myId = '', bearer = '';
  XFile? attachment;
  String get base => '/Exchange/' + Uri.encodeComponent(widget.postId) +
    '/chats/' + Uri.encodeComponent(widget.threadId);
  @override void initState() { super.initState(); _load(); }
  @override void dispose() { text.dispose(); super.dispose(); }
  Future<void> _load() async {
    final request = ++_syncLoadGeneration;
    try {
      final results = await Future.wait([
        LiveApi.call('GET', base + '/messages'),
        LiveApi.call('GET', base + '/offer'),
        BlinkAuthApi.cachedUser(),
        BlinkAuthApi.getToken(),
      ]);
      if (mounted && request == _syncLoadGeneration) setState(() {
        messages = arr(results[0]);
        offer = obj(results[1]);
        myId = field(results[2], 'id');
        bearer = results[3]?.toString() ?? '';
        loading = false; error = '';
      });
    } catch (e) { if (mounted && request == _syncLoadGeneration) setState(() { loading = false; error = e.toString(); }); }
  }
  Future<void> _pickAttachment() async {
    final choice=await showModalBottomSheet<String>(context:context,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
      ListTile(leading:const Icon(Icons.photo_library_outlined),title:const Text('Photo'),onTap:()=>Navigator.pop(ctx,'photo')),
      ListTile(leading:const Icon(Icons.camera_alt_outlined),title:const Text('Camera'),onTap:()=>Navigator.pop(ctx,'camera')),
      ListTile(leading:const Icon(Icons.attach_file),title:const Text('File'),onTap:()=>Navigator.pop(ctx,'file')),
    ])));
    if(choice==null||!mounted)return;
    try {
      XFile? picked;
      if(choice=='file'){
        final result=await FilePicker.platform.pickFiles(allowMultiple:false);
        final file=result?.files.single;
        if(file?.path!=null)picked=XFile(file!.path!,name:file.name);
      } else {picked=await ImagePicker().pickImage(source:choice=='camera'?ImageSource.camera:ImageSource.gallery);}
      if(picked==null||!mounted)return;
      if(await picked.length()>10*1024*1024)throw const LiveApiError('Choose a file up to 10 MB.');
      if(mounted)setState(()=>attachment=picked);
    }catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Future<void> _send() async {
    final draft=text.text.trim(), file=attachment;
    if(busy||(draft.isEmpty&&file==null))return;
    setState(()=>busy=true);
    try{
      if(file==null){await LiveApi.call('POST',base+'/messages',{'text':draft});}
      else{
        final token=await BlinkAuthApi.getToken();
        if(token==null||token.isEmpty)throw const LiveApiError('Please sign in again.');
        final req=http.MultipartRequest('POST',Uri.parse(LiveApi.root+base+'/attachments'));
        req.headers['Authorization']='Bearer $token';
        req.fields['text']=draft;
        req.files.add(await http.MultipartFile.fromPath('file',file.path,filename:file.name));
        final res=await http.Response.fromStream(await req.send().timeout(const Duration(minutes:2)));
        if(res.statusCode<200||res.statusCode>=300)throw LiveApiError('Attachment upload failed (HTTP ${res.statusCode}).');
      }
      if(!mounted)return;
      if(text.text.trim()==draft)text.clear();
      setState(()=>attachment=null);
      await _load();
    }catch(e){if(mounted)liveNotice(context,e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _openFile(Map<String,dynamic> m) async {
    try {
      final token=await BlinkAuthApi.getToken();
      if(token==null||token.isEmpty)throw const LiveApiError('Please sign in again.');
      final res=await http.get(Uri.parse(LiveApi.root+base+'/attachments/'+Uri.encodeComponent(field(m,'id'))),
        headers:{'Authorization':'Bearer $token'}).timeout(const Duration(seconds:45));
      if(res.statusCode!=200)throw const LiveApiError('Attachment unavailable.');
      final name=field(m,'attachmentName','Attachment').replaceAll(RegExp(r'[^a-zA-Z0-9._ -]'),'_');
      final dir=await Directory.systemTemp.createTemp('blink_exchange_');
      final file=File('${dir.path}/${name.isEmpty||name=='.'||name=='..'?'Attachment':name}');
      await file.writeAsBytes(res.bodyBytes);
      if(mounted)await SharePlus.instance.share(ShareParams(files:[XFile(file.path)],title:'Exchange attachment'));
    }catch(e){if(mounted)liveNotice(context,e.toString());}
  }
  Widget _message(Map<String,dynamic> m) {
    final own=field(m,'senderId')==myId, name=field(m,'attachmentName'), mime=field(m,'attachmentMime');
    final url=LiveApi.root+base+'/attachments/'+Uri.encodeComponent(field(m,'id'));
    return BlinkChatBubble(mine:own,sender:field(m['sender'],'name','Member'),
      time:blinkChatTime(context,field(m,'createdAt')),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        if(name.isNotEmpty)
          if(mime.startsWith('image/')) ClipRRect(borderRadius:BorderRadius.circular(12),
            child:BlinkZoomImage.network(url,headers:{'Authorization':'Bearer $bearer'},width:220,height:165,fit:BoxFit.cover,
              errorBuilder:(_,__,___)=>const Text('Photo unavailable')))
          else TextButton.icon(onPressed:()=>_openFile(m),icon:const Icon(Icons.insert_drive_file_outlined),
            label:Text(name,maxLines:2,overflow:TextOverflow.ellipsis)),
        if(field(m,'text').isNotEmpty)Padding(padding:EdgeInsets.only(top:name.isEmpty?0:5),child:Text(field(m,'text'))),
      ]));
  }
  Future<void> _propose() async {
    final amount = TextEditingController(text: field(offer, 'amount'));
    String currency = field(offer, 'currency', 'BDT');
    final data = await showDialog<Map<String, String>>(context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => BlinkFormDialog(
        title: 'Private price offer',
        subtitle: 'Only this conversation can see your price proposal.',
        icon: Icons.local_offer_outlined,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => update(() {}),
            decoration: const InputDecoration(labelText: 'Amount',prefixIcon: Icon(Icons.payments_outlined))),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(initialValue: currency, isExpanded: true,
            decoration: const InputDecoration(labelText: 'Currency'),
            items: _exchangeCurrencies.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) { if (v != null) update(() => currency = v); }),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: double.tryParse(amount.text.trim()) == null ||
            (double.tryParse(amount.text.trim()) ?? 0) <= 0 ? null : () => Navigator.pop(ctx,
            {'amount': amount.text.trim(), 'currency': currency}),
            child: const Text('Send offer')),
        ],
      )));
    amount.dispose();
    if (data == null) return;
    try {
      await LiveApi.call(offer.isEmpty ? 'POST' : 'PATCH', base + '/offer', data);
      await _load();
    } catch (e) { if (mounted) liveNotice(context, e.toString()); }
  }
  Future<void> _decide(String decision) async {
    try {
      await LiveApi.call('POST', base + '/offer/' + decision);
      await _load();
    } catch (e) { if (mounted) liveNotice(context, e.toString()); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: BlinkBrandedTitle(widget.title)),
    body: Column(children: [
      if (offer.isNotEmpty) Card(margin: const EdgeInsets.all(10), child: Padding(
        padding: const EdgeInsets.all(12), child: Column(children: [
          const Text('PRIVATE PRICE OFFER', style: TextStyle(color: BlinkColors.orange,
            fontWeight: FontWeight.w800)),
          Text(field(offer, 'currency') + ' ' + field(offer, 'amount'),
            style: Theme.of(context).textTheme.titleLarge),
          Text('Status: ' + field(offer, 'status')),
          if (widget.owner && field(offer, 'status') == 'PENDING')
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              TextButton(onPressed: () => _decide('accept'), child: const Text('Accept')),
              TextButton(onPressed: () => _decide('decline'), child: const Text('Decline')),
            ]),
        ]),
      )),
      if (error.isNotEmpty) liveError(error, _load),
      Expanded(child:loading?const Center(child:CircularProgressIndicator()):RefreshIndicator(onRefresh:_load,
        child:ListView.builder(reverse:true,padding:const EdgeInsets.symmetric(vertical:10),
          physics:const AlwaysScrollableScrollPhysics(),itemCount:messages.isEmpty?1:messages.length,
          itemBuilder:(_,i)=>messages.isEmpty?const Center(child:Padding(padding:EdgeInsets.all(24),child:Text('Start a private conversation.'))):
            _message(obj(messages[messages.length-1-i]))))),
      if (!widget.owner) Padding(padding: const EdgeInsets.symmetric(horizontal: 12),
        child: OutlinedButton.icon(onPressed: _propose,
          icon: const Icon(Icons.payments_outlined),
          label: Text(offer.isEmpty ? 'Make a price offer' : 'Update price offer'))),
      if(attachment!=null)ListTile(dense:true,leading:const Icon(Icons.attach_file),
        title:Text(attachment!.name,maxLines:1,overflow:TextOverflow.ellipsis),
        trailing:IconButton(tooltip:'Remove attachment',onPressed:busy?null:()=>setState(()=>attachment=null),icon:const Icon(Icons.close))),
      BlinkChatComposer(controller:text,onSend:_send,onAttach:_pickAttachment,busy:busy,pending:attachment!=null),
    ]),
  );
}
