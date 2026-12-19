import 'package:flutter/material.dart';

const ink = Color(0xff090909), panel = Color(0xff151515),
    line = Color(0xff2b2b2b), muted = Color(0xffaaaaaa),
    white = Color(0xfff5f5f5), crimson = Color(0xffe65d65);

// Preserve the brand palette even when an older Remote Config value is active.
Color brandAccent(String raw) {
  final n = int.tryParse(raw.replaceFirst('#', ''), radix: 16);
  if (n == null || n < 0 || n > 0xffffff) return crimson;
  final r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255;
  if (r >= 205 && g >= 65 && g <= 160 && b >= 65 && b <= 160 && r - g >= 55 && r - b >= 55) {
    return Color(0xff000000 | n);
  }
  return crimson;
}
Color accent(BuildContext c) => Theme.of(c).colorScheme.primary;
ThemeData design(Color primary) => ThemeData(
  brightness: Brightness.dark, useMaterial3: true,
  scaffoldBackgroundColor: ink,
  colorScheme: ColorScheme.fromSeed(seedColor: primary, brightness: Brightness.dark).copyWith(
    primary: primary, onPrimary: ink, surface: panel, onSurface: white,
    secondary: white, onSecondary: ink, error: crimson, outline: line,
    surfaceContainerHighest: const Color(0xff232323)),
  textTheme: const TextTheme(
    bodyMedium: TextStyle(color: white, fontSize: 14, height: 1.5),
    titleLarge: TextStyle(color: white, fontWeight: FontWeight.w800, fontSize: 22),
    titleMedium: TextStyle(color: white, fontWeight: FontWeight.w700, fontSize: 16)),
  appBarTheme: const AppBarTheme(backgroundColor: ink, surfaceTintColor: Colors.transparent),
  inputDecorationTheme: InputDecorationTheme(
    filled: true, fillColor: panel, hintStyle: const TextStyle(color: muted),
    labelStyle: const TextStyle(color: muted),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: line)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: line)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: primary,width:1.4))),
  filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
    minimumSize: const Size(0,50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    textStyle: const TextStyle(fontWeight: FontWeight.w800,fontSize:14,fontFamilyFallback:['Noto Sans Arabic','sans-serif']))),
  dividerColor: line,
  chipTheme: ChipThemeData(backgroundColor: panel, selectedColor: primary.withValues(alpha:.20), side: const BorderSide(color: line), labelStyle: const TextStyle(color:white)),
  snackBarTheme: const SnackBarThemeData(backgroundColor: panel, contentTextStyle: TextStyle(color:white), behavior: SnackBarBehavior.floating),
);
class Tile extends StatelessWidget {
  final Widget child; final EdgeInsetsGeometry padding;
  const Tile({super.key,required this.child,this.padding=const EdgeInsets.all(16)});
  @override Widget build(BuildContext c)=>Container(padding:padding,decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(17),border:Border.all(color:line)),child:child);
}
class Mark extends StatelessWidget {
  final double size; const Mark({super.key,this.size=52});
  @override Widget build(BuildContext c)=>Container(width:size,height:size,decoration:BoxDecoration(color:accent(c),borderRadius:BorderRadius.circular(size*.27)),child:Icon(Icons.hub_rounded,color:ink,size:size*.57));
}
class Blank extends StatelessWidget {
  final IconData icon;final String title,detail;final Widget? action;
  const Blank({super.key,required this.icon,required this.title,required this.detail,this.action});
  @override Widget build(BuildContext c)=>Center(child:Padding(padding:const EdgeInsets.all(22),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(icon,color:muted,size:38),const SizedBox(height:12),Text(title,style:Theme.of(c).textTheme.titleMedium,textAlign:TextAlign.center),const SizedBox(height:6),Text(detail,textAlign:TextAlign.center,style:const TextStyle(color:muted)),if(action!=null)...[const SizedBox(height:16),action!]])));
}
class Heading extends StatelessWidget {
  final String title,detail;const Heading(this.title,this.detail,{super.key});
  @override Widget build(BuildContext c)=>Padding(padding:const EdgeInsets.only(bottom:13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:Theme.of(c).textTheme.titleLarge),const SizedBox(height:4),Text(detail,style:const TextStyle(color:muted,fontSize:12))]));
}
class Tag extends StatelessWidget {
  final String text;final bool emphasis;const Tag(this.text,{super.key,this.emphasis=false});
  @override Widget build(BuildContext c)=>Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:emphasis?accent(c).withValues(alpha:.12):const Color(0xff202020),borderRadius:BorderRadius.circular(8)),child:Text(text,style:TextStyle(color:emphasis?accent(c):white,fontSize:11,fontWeight:FontWeight.w700)));
}
void toast(BuildContext c,String text)=>ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(text)));
