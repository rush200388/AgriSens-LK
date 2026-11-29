import 'dart:async';
import 'package:flutter/material.dart';

const agriInk=Color(0xff172D25);
const agriForest=Color(0xff164C39);
const agriGreen=Color(0xff1C6A4A);
const agriLime=Color(0xffDCF4A7);
const agriCanvas=Color(0xffF3F6F0);
const agriLine=Color(0xffDCE6DC);
const agriMuted=Color(0xff607368);
const agriSoft=Color(0xffE5F0E7);

ThemeData agriTheme(){
  final colors=ColorScheme.fromSeed(seedColor:agriGreen).copyWith(
    primary:agriGreen,onPrimary:Colors.white,
    surface:Colors.white,onSurface:agriInk,
    primaryContainer:agriSoft,onPrimaryContainer:agriForest,
    outline:Color(0xff82998A),outlineVariant:agriLine,
  );
  final base=ThemeData(useMaterial3:true,colorScheme:colors,scaffoldBackgroundColor:agriCanvas);
  OutlineInputBorder fieldBorder(Color c,[double width=1])=>OutlineInputBorder(
    borderRadius:BorderRadius.circular(16),borderSide:BorderSide(color:c,width:width));
  return ThemeData(useMaterial3:true,colorScheme:colors,scaffoldBackgroundColor:agriCanvas,
    textTheme:base.textTheme.apply(bodyColor:agriInk,displayColor:agriInk),
    appBarTheme:const AppBarTheme(backgroundColor:agriCanvas,foregroundColor:agriInk,
      centerTitle:false,elevation:0,scrolledUnderElevation:0),
    inputDecorationTheme:InputDecorationTheme(
      filled:true,fillColor:Colors.white,contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:17),
      border:fieldBorder(agriLine),enabledBorder:fieldBorder(agriLine),
      focusedBorder:fieldBorder(agriGreen,1.6),labelStyle:const TextStyle(color:agriMuted)),
    filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(
      minimumSize:const Size(0,50),padding:const EdgeInsets.symmetric(horizontal:16,vertical:14),
      textStyle:const TextStyle(fontSize:14,fontWeight:FontWeight.w700),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)))),
    outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(
      minimumSize:const Size(0,48),padding:const EdgeInsets.symmetric(horizontal:12,vertical:12),
      side:const BorderSide(color:agriLine),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)))),
    navigationBarTheme:NavigationBarThemeData(
      backgroundColor:Colors.white,indicatorColor:agriSoft,elevation:0,height:74,
      labelBehavior:NavigationDestinationLabelBehavior.alwaysShow),
    snackBarTheme:SnackBarThemeData(
      behavior:SnackBarBehavior.floating,backgroundColor:agriForest,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
    dividerTheme:const DividerThemeData(color:agriLine,space:20),
  );
}

/// Original vector brand mark. No font/image assets required.
class AgriMark extends StatelessWidget {
  final double size;
  final bool light;
  const AgriMark({super.key,this.size=48,this.light=false});
  @override
  Widget build(BuildContext context)=>Semantics(
    label:'AgriSense leaf scanner logo',
    child:SizedBox(width:size,height:size,child:CustomPaint(painter:_AgriMarkPainter(light))),
  );
}
class _AgriMarkPainter extends CustomPainter{
  final bool light;
  const _AgriMarkPainter(this.light);
  @override
  void paint(Canvas canvas,Size size){
    canvas.save();
    canvas.scale(size.width/100,size.height/100);
    final fg=light?agriForest:agriLime;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0,0,100,100),const Radius.circular(27)),
      Paint()..color=(light?agriLime:agriForest));
    final scan=Paint()..color=(light?agriForest:const Color(0xff8ECB97))..style=PaintingStyle.stroke
      ..strokeWidth=4..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round;
    final brackets=Path()
      ..moveTo(20,37)..lineTo(20,23)..lineTo(34,23)
      ..moveTo(66,23)..lineTo(80,23)..lineTo(80,37)
      ..moveTo(80,63)..lineTo(80,77)..lineTo(66,77)
      ..moveTo(34,77)..lineTo(20,77)..lineTo(20,63);
    canvas.drawPath(brackets,scan);
    final leaf=Path()..moveTo(30,65)..cubicTo(23,42,45,32,73,28)
      ..cubicTo(71,55,62,74,42,72)..quadraticBezierTo(35,71,30,65)..close();
    canvas.drawPath(leaf,Paint()..color=fg);
    canvas.drawPath(Path()..moveTo(29,77)..quadraticBezierTo(45,55,64,39),
      Paint()..color=(light?agriLime:agriForest)..style=PaintingStyle.stroke..strokeWidth=3.5..strokeCap=StrokeCap.round);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _AgriMarkPainter oldDelegate)=>oldDelegate.light!=light;
}

class AgriSplash extends StatefulWidget{
  final Widget child;
  final bool enabled;
  const AgriSplash({super.key,required this.child,this.enabled=true});
  @override
  State<AgriSplash> createState()=>_AgriSplashState();
}
class _AgriSplashState extends State<AgriSplash>{
  Timer? _timer;
  late bool _ready;
  @override
  void initState(){
    super.initState();
    _ready=!widget.enabled;
    if(!_ready)_timer=Timer(const Duration(milliseconds:850),(){if(mounted)setState(()=>_ready=true);});
  }
  @override
  void dispose(){_timer?.cancel();super.dispose();}
  @override
  Widget build(BuildContext context){
    if(_ready)return widget.child;
    return Scaffold(backgroundColor:agriForest,body:SafeArea(child:Center(child:
      TweenAnimationBuilder<double>(
        tween:Tween(begin:0.75,end:1),duration:const Duration(milliseconds:650),curve:Curves.easeOutCubic,
        builder:(context,value,child)=>Transform.scale(
          scale:MediaQuery.of(context).disableAnimations?1:value,child:child),
        child:const Column(mainAxisSize:MainAxisSize.min,children:[
          AgriMark(size:110,light:true),SizedBox(height:26),
          Text('AgriSense LK',style:TextStyle(color:Colors.white,fontSize:33,fontWeight:FontWeight.w800,letterSpacing:-0.8)),
          SizedBox(height:6),Text('SMARTER FARMING. HEALTHIER CROPS.',style:TextStyle(color:agriLime,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1.1)),
          SizedBox(height:38),SizedBox(width:92,child:LinearProgressIndicator(color:agriLime,backgroundColor:Color(0xff32634F))),
        ]),
      ))));
  }
}

class AgriIconTile extends StatelessWidget{
  final IconData icon;
  final Color tint;
  final double size;
  const AgriIconTile({super.key,required this.icon,this.tint=agriGreen,this.size=42});
  @override
  Widget build(BuildContext context)=>Container(width:size,height:size,alignment:Alignment.center,
    decoration:BoxDecoration(color:tint.withAlpha(23),borderRadius:BorderRadius.circular(13)),
    child:Icon(icon,color:tint,size:size*.52));
}

/// Background pattern drawn in code; decorative and never intercepts taps.
class AgriFieldPattern extends StatelessWidget{
  const AgriFieldPattern({super.key});
  @override
  Widget build(BuildContext context)=>const IgnorePointer(child:CustomPaint(painter:_FieldPainter()));
}
class _FieldPainter extends CustomPainter{
  const _FieldPainter();
  @override
  void paint(Canvas c,Size s){
    final p=Paint()..style=PaintingStyle.stroke..strokeWidth=1.4..color=const Color(0x339ECD9A);
    for(int i=0;i<7;i++){
      final x=s.width*.65+i*19;
      final y=s.height*.58+i*13;
      c.drawPath(Path()..moveTo(x,s.height)..quadraticBezierTo(x+72,y-130,s.width+30,y-40),p);
    }
    final fill=Paint()..color=const Color(0x166EE49B);
    c.drawCircle(Offset(s.width*.92,s.height*.08),s.height*.58,fill);
    c.drawCircle(Offset(s.width*.90,s.height*.09),s.height*.43,fill);
  }
  @override
  bool shouldRepaint(covariant _FieldPainter oldDelegate)=>false;
}

class AgriEmpty extends StatelessWidget{
  final IconData icon;
  final String title,subtitle;
  const AgriEmpty({super.key,required this.icon,required this.title,required this.subtitle});
  @override
  Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:20),child:Column(
    children:[AgriIconTile(icon:icon,size:52),const SizedBox(height:12),
      Text(title,textAlign:TextAlign.center,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w700)),
      const SizedBox(height:5),Text(subtitle,textAlign:TextAlign.center,style:const TextStyle(color:agriMuted,fontSize:13,height:1.4))]));
}
