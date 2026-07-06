import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color primary=Color(0xFF00D46A);
  static const Color primaryDark=Color(0xFF00A851);
  static const Color accent=Color(0xFFFF6B35);
  static const Color accentBlue=Color(0xFF4FACFE);
  static const Color zone1=Color(0xFF6B7280);
  static const Color zone2=Color(0xFF3B82F6);
  static const Color zone3=Color(0xFF10B981);
  static const Color zone4=Color(0xFFF59E0B);
  static const Color zone5=Color(0xFFEF4444);
  static const Map<String,Color> activityColors={'running':Color(0xFF00D46A),'walking':Color(0xFF4FACFE),'hiking':Color(0xFF43E97B),'cycling':Color(0xFFFF6B35),'gym_cardio':Color(0xFFB721FF),'hiit':Color(0xFFEF4444),'martial_arts':Color(0xFFF59E0B),'aerobics':Color(0xFFEC4899)};

  static ThemeData dark() {
    final cs=ColorScheme.fromSeed(seedColor:primary,brightness:Brightness.dark,primary:primary,secondary:accent,surface:const Color(0xFF12151E),onPrimary:Colors.black,onSurface:Colors.white);
    return ThemeData(useMaterial3:true,colorScheme:cs,brightness:Brightness.dark,scaffoldBackgroundColor:const Color(0xFF0A0D14),textTheme:_t(Colors.white),
      appBarTheme:AppBarTheme(backgroundColor:const Color(0xFF0A0D14),elevation:0,scrolledUnderElevation:0,iconTheme:const IconThemeData(color:Colors.white),titleTextStyle:GoogleFonts.rajdhani(fontSize:22,fontWeight:FontWeight.w700,color:Colors.white,letterSpacing:0.5)),
      cardTheme:CardTheme(color:const Color(0xFF1A1F2E),elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16))),
      elevatedButtonTheme:ElevatedButtonThemeData(style:ElevatedButton.styleFrom(backgroundColor:primary,foregroundColor:Colors.black,elevation:0,padding:const EdgeInsets.symmetric(horizontal:24,vertical:16),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),textStyle:GoogleFonts.rajdhani(fontSize:16,fontWeight:FontWeight.w700,letterSpacing:1.0))),
      outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(foregroundColor:primary,side:const BorderSide(color:primary,width:1.5),padding:const EdgeInsets.symmetric(horizontal:24,vertical:16),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)))),
      inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:const Color(0xFF1A1F2E),border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:const BorderSide(color:primary,width:2)),labelStyle:const TextStyle(color:Color(0xFF9CA3AF))),
      dividerTheme:const DividerThemeData(color:Color(0xFF1F2937),thickness:1));
  }

  static ThemeData light() {
    final cs=ColorScheme.fromSeed(seedColor:primary,brightness:Brightness.light,primary:primaryDark,secondary:accent,surface:Colors.white,onSurface:const Color(0xFF111827));
    return ThemeData(useMaterial3:true,colorScheme:cs,brightness:Brightness.light,scaffoldBackgroundColor:const Color(0xFFF0F4F8),textTheme:_t(const Color(0xFF111827)),
      appBarTheme:AppBarTheme(backgroundColor:const Color(0xFFF0F4F8),elevation:0,titleTextStyle:GoogleFonts.rajdhani(fontSize:22,fontWeight:FontWeight.w700,color:const Color(0xFF111827))),
      elevatedButtonTheme:ElevatedButtonThemeData(style:ElevatedButton.styleFrom(backgroundColor:primaryDark,foregroundColor:Colors.white,elevation:0,padding:const EdgeInsets.symmetric(horizontal:24,vertical:16),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),textStyle:GoogleFonts.rajdhani(fontSize:16,fontWeight:FontWeight.w700,letterSpacing:1.0))));
  }

  static TextTheme _t(Color c) => TextTheme(
    displayLarge:GoogleFonts.rajdhani(fontSize:57,fontWeight:FontWeight.w700,color:c),
    headlineLarge:GoogleFonts.rajdhani(fontSize:32,fontWeight:FontWeight.w700,color:c),
    headlineMedium:GoogleFonts.rajdhani(fontSize:28,fontWeight:FontWeight.w600,color:c),
    headlineSmall:GoogleFonts.rajdhani(fontSize:24,fontWeight:FontWeight.w600,color:c),
    titleLarge:GoogleFonts.rajdhani(fontSize:20,fontWeight:FontWeight.w600,color:c),
    titleMedium:GoogleFonts.nunito(fontSize:16,fontWeight:FontWeight.w600,color:c),
    bodyLarge:GoogleFonts.nunito(fontSize:16,color:c),
    bodyMedium:GoogleFonts.nunito(fontSize:14,color:c),
    bodySmall:GoogleFonts.nunito(fontSize:12,color:c),
    labelLarge:GoogleFonts.rajdhani(fontSize:14,fontWeight:FontWeight.w600,color:c,letterSpacing:0.5));
}
