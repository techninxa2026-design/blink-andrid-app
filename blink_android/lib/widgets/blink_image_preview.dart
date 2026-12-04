import 'package:flutter/material.dart';

Future<void> showBlinkImage(BuildContext context, ImageProvider image) =>
  showDialog<void>(context: context, barrierColor: Colors.black87,
    builder: (ctx) => Dialog.fullscreen(backgroundColor:Colors.black,
      child:SafeArea(child:Stack(children:[
        Positioned.fill(child:InteractiveViewer(minScale:1,maxScale:5,
          child:Center(child:Image(image:image,fit:BoxFit.contain,
            errorBuilder:(_,__,___)=>const Text('Image unavailable',style:TextStyle(color:Colors.white)))))),
        Positioned(top:8,right:8,child:IconButton(tooltip:'Close photo',
          onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close,color:Colors.white))),
      ]))));

class BlinkZoomImage extends StatelessWidget {
  const BlinkZoomImage({super.key,required this.image,this.width,this.height,this.fit,this.errorBuilder});
  BlinkZoomImage.network(String url,{super.key,Map<String,String>? headers,this.width,this.height,this.fit,this.errorBuilder})
    : image=NetworkImage(url,headers:headers);
  final ImageProvider image;
  final double? width,height;
  final BoxFit? fit;
  final ImageErrorWidgetBuilder? errorBuilder;
  @override Widget build(BuildContext context)=>GestureDetector(
    behavior:HitTestBehavior.opaque,onTap:()=>showBlinkImage(context,image),
    child:Image(image:image,width:width,height:height,fit:fit,errorBuilder:errorBuilder));
}
