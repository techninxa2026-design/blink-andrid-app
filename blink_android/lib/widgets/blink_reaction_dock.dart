import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const blinkSocialReactions = ['👍', '❤️', '🥰', '😂', '😮', '😢', '😡'];
const blinkReactionNames = {
  '👍':'Like','❤️':'Love','🥰':'Care','😂':'Haha','😮':'Wow',
  '😢':'Sad','😡':'Angry','remove':'Remove reaction',
};

/// One uninterrupted gesture: hold, slide, release. A quick tap also
/// opens the tray without sending a reaction. The same component is used
/// by Moments and Reels.
class BlinkReactionDock extends StatefulWidget {
  const BlinkReactionDock({
    super.key, required this.child, required this.onSelected,
    this.reactions = const ['❤️', '🧡', '😂', '😮', '🔥', '👏'],
    this.currentReaction, this.enabled = true, this.allowRemove = false,
  });
  final Widget child;
  final ValueChanged<String> onSelected;
  final List<String> reactions;
  final String? currentReaction;
  final bool enabled;
  final bool allowRemove;
  @override State<BlinkReactionDock> createState() => _BlinkReactionDockState();
}

class _BlinkReactionDockState extends State<BlinkReactionDock> {
  OverlayEntry? _entry;
  OverlayEntry? _flight;
  RenderBox? _overlayBox;
  Rect? _barRect;
  Offset? _targetCenter;
  List<String> _choices = [];
  int _highlighted = -1;
  bool _dragging = false;
  bool _moved = false;
  bool _reducedMotion = false;

  @override void dispose() {
    _hide();
    _hideFlight();
    super.dispose();
  }

  void _hide() {
    final entry = _entry;
    _entry = null;
    entry?.remove();
    entry?.dispose();
    _barRect = null;
    _overlayBox = null;
    _highlighted = -1;
    _dragging = false;
    _moved = false;
  }

  void _hideFlight() {
    final flight = _flight;
    _flight = null;
    flight?.remove();
    flight?.dispose();
  }

  Offset _cellCenter(Rect rect, int index, int count) =>
    Offset(rect.left + 8 + (rect.width - 16) * (index + .5) / count, rect.center.dy);

  void _choose(int index) {
    if (!mounted || !widget.enabled || index < 0 || index >= _choices.length) {
      _hide();
      return;
    }
    final emoji = _choices[index];
    final rect = _barRect;
    final target = _targetCenter;
    final overlay = Overlay.of(context);
    final origin = rect == null ? target : _cellCenter(rect, index, _choices.length);
    final isRemoval = emoji == 'remove' || emoji == widget.currentReaction;
    _hide();
    HapticFeedback.mediumImpact();
    if (!isRemoval && !_reducedMotion && origin != null && target != null) {
      _hideFlight();
      late final OverlayEntry flight;
      flight = OverlayEntry(builder: (_) => Positioned.fill(child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 320),
          onEnd: () { if (_flight == flight) _hideFlight(); },
          builder: (_, value, child) {
            final t = Curves.easeInOutCubic.transform(value);
            final p = Offset.lerp(origin, target, t)! -
                Offset(0, math.sin(math.pi * t) * 24);
            return Stack(children: [
              Positioned(left:p.dx-23, top:p.dy-23, width:46,height:46,
                child: Opacity(opacity: (1 - math.max(0.0, t - .8) * 5).clamp(0.0, 1.0).toDouble(),
                  child: Transform.scale(scale: 1 + .28 * math.sin(math.pi*t),child:child))),
            ]);
          },
          child: Material(type:MaterialType.transparency,child:Center(
            child:Text(emoji,style:const TextStyle(fontSize:35)))),
        ),
      )));
      _flight = flight;
      overlay.insert(flight);
    }
    widget.onSelected(emoji);
  }

  void _open({required bool dragging}) {
    if (!mounted || !widget.enabled || _entry != null) return;
    final overlay = Overlay.of(context);
    final overlayBox = overlay.context.findRenderObject();
    final target = context.findRenderObject();
    if (overlayBox is! RenderBox || target is! RenderBox ||
        !overlayBox.hasSize || !target.hasSize) return;
    _choices = [
      ...widget.reactions,
      if (widget.allowRemove && (widget.currentReaction?.isNotEmpty ?? false)) 'remove',
    ];
    if (_choices.isEmpty) return;
    final origin = overlayBox.globalToLocal(target.localToGlobal(Offset.zero));
    final size = overlayBox.size;
    final safe = MediaQuery.paddingOf(context);
    final width = math.min(size.width - safe.left - safe.right - 16, _choices.length * 50.0 + 16);
    if (width <= 16) return;
    const height = 66.0;
    final left = (origin.dx + target.size.width/2 - width/2).clamp(
      safe.left + 8, math.max(safe.left+8, size.width-safe.right-width-8)).toDouble();
    final above = origin.dy - height - 10;
    final top = (above >= safe.top + 36 ? above : origin.dy + target.size.height + 9)
      .clamp(safe.top + 6, math.max(safe.top + 6, size.height-safe.bottom-height-6)).toDouble();
    final rect = Rect.fromLTWH(left, top, width, height);
    _barRect = rect;
    _overlayBox = overlayBox;
    _targetCenter = origin + target.size.center(Offset.zero);
    _highlighted = -1;
    _dragging = dragging;
    _moved = false;
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    final choices = List<String>.of(_choices);
    final selected = widget.currentReaction;
    final labelAbove = rect.top >= safe.top + 34;
    HapticFeedback.selectionClick();
    _entry = OverlayEntry(builder: (_) => Stack(
      fit: StackFit.expand, clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: ModalBarrier(
          key: const ValueKey('blink-reaction-dismiss'),
          color: Colors.transparent, dismissible:true, onDismiss:_hide,
          semanticsLabel: 'Dismiss reactions',
        )),
        Positioned(left:rect.left, top:rect.top, width:rect.width,height:rect.height,
          child: TweenAnimationBuilder<double>(
            tween:Tween(begin:0,end:1),
            duration: _reducedMotion ? Duration.zero : const Duration(milliseconds:230),
            curve: Curves.easeOutCubic,
            builder:(_, value, child) => Opacity(
              opacity: value.clamp(0.0,1.0).toDouble(),
              child:Transform.translate(offset:Offset(0,(1-value)*10),
                child:Transform.scale(scale:.88+.12*value,child:child))),
            child: Material(type:MaterialType.transparency,child:Container(
              padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
              decoration:BoxDecoration(
                color:scheme.surface,borderRadius:BorderRadius.circular(36),
                border:Border.all(color:scheme.outlineVariant),
                boxShadow:const [BoxShadow(color:Color(0x40000000),blurRadius:20,offset:Offset(0,7))],
              ),
              child:Row(children:[
                for(int i=0;i<choices.length;i++)
                  Expanded(child:GestureDetector(
                    behavior:HitTestBehavior.opaque,
                    onTap:()=>_choose(i),
                    child:Semantics(button:true,selected:choices[i]==selected,
                      label:blinkReactionNames[choices[i]] ?? 'React ${choices[i]}',
                      child:TweenAnimationBuilder<double>(
                        key:ValueKey('reaction-${choices[i]}'),
                        tween:Tween(end:i==_highlighted?1.0:0.0),
                        duration:_reducedMotion?Duration.zero:const Duration(milliseconds:135),
                        curve:Curves.easeOutCubic,
                        builder:(_, lift, child)=>Transform.translate(
                          offset:Offset(0,-lift*13),
                          child:Transform.scale(scale:1+lift*.38,child:child)),
                        child:Center(child:Container(
                          padding:const EdgeInsets.all(2),
                          decoration:BoxDecoration(shape:BoxShape.circle,
                            color:i==_highlighted?scheme.primary.withValues(alpha:.13):Colors.transparent,
                            border:choices[i]==selected?Border.all(color:scheme.primary,width:1.6):null),
                          child:Text(choices[i]=='remove'?'✕':choices[i],
                            textAlign:TextAlign.center,
                            textScaler:TextScaler.noScaling,
                            style:TextStyle(fontSize:choices[i]=='remove'?20:
                              math.min(31.0,(rect.width-16)/choices.length*.77),
                              color:scheme.onSurface)),
                        )),
                      ),
                    ),
                  )),
              ]),
            )),
          ),
        ),
        Positioned(left:(_targetCenter!.dx-8).clamp(rect.left+14,rect.right-30).toDouble(),
          top:rect.top < _targetCenter!.dy ? rect.bottom-6 : rect.top-10,
          child:IgnorePointer(child:Transform.rotate(angle:math.pi/4,
            child:Container(width:13,height:13,decoration:BoxDecoration(color:scheme.surface,
              border:Border.all(color:scheme.outlineVariant))))),
        ),
        if (_highlighted >= 0) Positioned(
          left: (_cellCenter(rect,_highlighted,choices.length).dx-44)
              .clamp(safe.left+4,math.max(safe.left+4,size.width-safe.right-92)).toDouble(),
          top:labelAbove?rect.top-34:rect.bottom+4,
          width:88,
          child:IgnorePointer(child:Material(type:MaterialType.transparency,
            child:Center(child:Container(
              padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
              decoration:BoxDecoration(color:scheme.inverseSurface,borderRadius:BorderRadius.circular(12)),
              child:Text(blinkReactionNames[choices[_highlighted]] ?? choices[_highlighted],
                maxLines:1,overflow:TextOverflow.ellipsis,
                style:TextStyle(color:scheme.onInverseSurface,fontSize:11,fontWeight:FontWeight.w700)),
            )),
          )),
        ),
      ],
    ));
    overlay.insert(_entry!);
  }

  int _indexAt(Offset global) {
    final rect = _barRect;
    final box = _overlayBox;
    if (rect == null || box == null || _choices.isEmpty) return -1;
    final p = box.globalToLocal(global);
    // Small vertical tolerance makes the raised, enlarged emoji easy to hit.
    if (!Rect.fromLTRB(rect.left-8,rect.top-22,rect.right+8,rect.bottom+8).contains(p)) return -1;
    return ((p.dx-rect.left-8)/((rect.width-16)/_choices.length))
      .floor().clamp(0,_choices.length-1);
  }

  void _move(LongPressMoveUpdateDetails details) {
    if (!_dragging || _entry == null) return;
    _moved = true;
    final next = _indexAt(details.globalPosition);
    if (next == _highlighted) return;
    _highlighted = next;
    if (next >= 0) HapticFeedback.selectionClick();
    _entry?.markNeedsBuild();
  }

  void _end(LongPressEndDetails details) {
    if (!_dragging || _entry == null) return;
    final index = _indexAt(details.globalPosition);
    if (_moved && index >= 0) {
      _choose(index);
    } else if (_moved) {
      _hide(); // Sliding away cancels; no accidental reaction.
    } else {
      _dragging = false; // Keep open for users who prefer tapping an emoji.
    }
  }

  @override Widget build(BuildContext context) => RawGestureDetector(
    behavior:HitTestBehavior.opaque,
    gestures: widget.enabled ? <Type,GestureRecognizerFactory>{
      TapGestureRecognizer:GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        ()=>TapGestureRecognizer(debugOwner:this),
        (recognizer)=>recognizer.onTap=()=>_open(dragging:false)),
      LongPressGestureRecognizer:GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
        ()=>LongPressGestureRecognizer(duration:const Duration(milliseconds:220),debugOwner:this),
        (recognizer) {
          recognizer.onLongPressStart=(_)=>_open(dragging:true);
          recognizer.onLongPressMoveUpdate=_move;
          recognizer.onLongPressEnd=_end;
          recognizer.onLongPressCancel=(){ if (_dragging) _hide(); };
        }),
    } : <Type,GestureRecognizerFactory>{},
    child:widget.child,
  );
}
