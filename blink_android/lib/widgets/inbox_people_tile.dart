import 'package:flutter/material.dart';

/// Height follows the actual two text lines, including Android font scaling.
class BlinkInboxPeopleTile extends StatelessWidget {
  const BlinkInboxPeopleTile({super.key, required this.avatar,
    required this.label, this.status});
  final Widget avatar;
  final String label;
  final String? status;

  static double heightFor(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    return 65 + 8 + scale.scale(12) * 1.5 + scale.scale(10) * 1.5 + 9;
  }

  @override Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(mainAxisAlignment: MainAxisAlignment.start, children:[
      SizedBox(height:65, child: Center(child:avatar)),
      const SizedBox(height:5),
      Text(label,maxLines:1,overflow:TextOverflow.ellipsis,
        textAlign:TextAlign.center,style:TextStyle(fontSize:12,height:1.25,
          color:scheme.onSurface,fontWeight:FontWeight.w700)),
      if(status!=null) Text(status!,maxLines:1,overflow:TextOverflow.ellipsis,
        style:TextStyle(fontSize:10,height:1.25,color:scheme.onSurfaceVariant)),
    ]);
  }
}
