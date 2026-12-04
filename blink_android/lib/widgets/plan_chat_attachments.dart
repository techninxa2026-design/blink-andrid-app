import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../core/blink_auth_api.dart';
import '../core/live_api.dart';
import 'blink_image_preview.dart';

const planAttachmentLimit = 10 * 1024 * 1024;

Future<XFile?> pickPlanAttachment(BuildContext context) async {
  final choice = await showModalBottomSheet<String>(context:context,
    showDragHandle:true,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
      ListTile(leading:const Icon(Icons.photo_library_outlined),title:const Text('Photo from gallery'),onTap:()=>Navigator.pop(ctx,'photo')),
      ListTile(leading:const Icon(Icons.camera_alt_outlined),title:const Text('Take a photo'),onTap:()=>Navigator.pop(ctx,'camera')),
      ListTile(leading:const Icon(Icons.video_library_outlined),title:const Text('Video from gallery'),onTap:()=>Navigator.pop(ctx,'video')),
      ListTile(leading:const Icon(Icons.attach_file),title:const Text('File or document'),onTap:()=>Navigator.pop(ctx,'file')),
      const Padding(padding:EdgeInsets.all(12),child:Text('Up to 10 MB per attachment')),
    ])));
  if(choice==null || !context.mounted)return null;
  XFile? picked;
  final picker=ImagePicker();
  if(choice=='file'){
    final result=await FilePicker.pickFiles();
    final file=result.isEmpty?null:result.first;
    if(file?.path!=null)picked=XFile(file!.path!,name:file.name);
  }else if(choice=='video'){
    picked=await picker.pickVideo(source:ImageSource.gallery);
  }else{
    picked=await picker.pickImage(source:choice=='camera'?ImageSource.camera:ImageSource.gallery,imageQuality:85);
  }
  if(picked==null)return null;
  final length=await picked.length();
  if(length==0 || length>planAttachmentLimit)throw const LiveApiError('Choose a non-empty file up to 10 MB.');
  return picked;
}

Future<void> sendPlanAttachment(String base, XFile file, String caption) async {
  final token=await BlinkAuthApi.getToken();
  if(token==null||token.isEmpty)throw const LiveApiError('Please sign in again.');
  final req=http.MultipartRequest('POST',Uri.parse(LiveApi.root+base+'/attachments'));
  req.headers['Authorization']='Bearer $token';
  req.fields['text']=caption;
  req.files.add(await http.MultipartFile.fromPath('file',file.path,filename:file.name));
  final res=await http.Response.fromStream(await req.send().timeout(const Duration(minutes:2))).timeout(const Duration(minutes:2));
  if(res.statusCode<200||res.statusCode>=300)throw LiveApiError('Could not send attachment (HTTP ${res.statusCode}).');
}

Future<void> openPlanAttachment(BuildContext context,String base,Map<String,dynamic> m) async {
  final token=await BlinkAuthApi.getToken();
  if(token==null||token.isEmpty)throw const LiveApiError('Please sign in again.');
  final res=await http.get(Uri.parse(LiveApi.root+base+'/attachments/'+Uri.encodeComponent(field(m,'id'))),
    headers:{'Authorization':'Bearer $token'}).timeout(const Duration(seconds:45));
  if(res.statusCode!=200)throw const LiveApiError('Attachment unavailable or access revoked.');
  if(!context.mounted)return;
  final name=field(m,'attachmentName','Attachment').replaceAll(RegExp(r'[\\/\x00-\x1f\x7f]'),'_');
  final dir=await Directory.systemTemp.createTemp('blink_plan_');
  final file=File('${dir.path}/${name.isEmpty||name=='.'||name=='..'?'Attachment':name}');
  await file.writeAsBytes(res.bodyBytes);
  if(context.mounted)await SharePlus.instance.share(ShareParams(files:[XFile(file.path)],title:'Plan attachment'));
}

String planFileSize(dynamic size) {
  final n=int.tryParse(size?.toString()??'')??0;
  if(n>=1024*1024)return '${(n/(1024*1024)).toStringAsFixed(1)} MB';
  if(n>=1024)return '${(n/1024).toStringAsFixed(1)} KB';
  return '$n B';
}
class PlanChatAttachment extends StatelessWidget {
  const PlanChatAttachment({super.key,required this.message,required this.base,required this.bearer,required this.onOpen});
  final Map<String,dynamic> message;
  final String base,bearer;
  final VoidCallback onOpen;
  @override Widget build(BuildContext context){
    final name=field(message,'attachmentName'),mime=field(message,'attachmentMime');
    final scheme=Theme.of(context).colorScheme;
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(mime.startsWith('image/'))ClipRRect(borderRadius:BorderRadius.circular(12),
        child:BlinkZoomImage.network(LiveApi.root+base+'/attachments/'+Uri.encodeComponent(field(message,'id')),
          headers:{'Authorization':'Bearer $bearer'},width:220,height:165,fit:BoxFit.cover,
          errorBuilder:(_,__,___)=>const Padding(padding:EdgeInsets.all(8),child:Text('Photo unavailable')))),
      InkWell(onTap:onOpen,borderRadius:BorderRadius.circular(10),child:Padding(
        padding:const EdgeInsets.symmetric(vertical:7),
        child:Row(mainAxisSize:MainAxisSize.min,children:[
          Icon(mime.startsWith('image/')?Icons.download_outlined:Icons.insert_drive_file_outlined,color:scheme.primary),
          const SizedBox(width:8),
          Flexible(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(name,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),
            Text(planFileSize(message['attachmentSize']),style:TextStyle(fontSize:11,color:scheme.onSurfaceVariant)),
          ])),
          const SizedBox(width:6),
          Icon(Icons.chevron_right,size:18,color:scheme.onSurfaceVariant),
        ]),
      )),
    ]);
  }
}
