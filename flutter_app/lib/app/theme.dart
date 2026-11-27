import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Token warna dari design.md bagian 3 (monokrom, aksen hitam/putih).
class AppColors {
  AppColors._();
  static const canvas = Color(0xFFE9E9E9);
  static const surface = Color(0xFFFFFFFF);
  static const muted = Color(0xFFF5F5F5);
  static const card = Color(0xFFFAFAFA);
  static const soft = Color(0xFFEFEFEF);
  static const soft2 = Color(0xFFEDEDED);
  static const ink = Color(0xFF181818);
  static const inkStrong = Color(0xFF171717);
  static const secondary = Color(0xFF737373);
  static const inkMuted = Color(0xFF858585);
  static const subtle = Color(0xFF929292);
  static const subtle2 = Color(0xFF999999);
  static const faint = Color(0xFFA3A3A3);
  static const inactive = Color(0xFFA1A1A1);
  static const border = Color(0xFFE2E2E2);
  static const border2 = Color(0xFFE7E7E7);
  static const borderCard = Color(0xFFEBEBEB);
  static const divider = Color(0xFFEEEEEE);
  static const borderAction = Color(0xFFDEDEDE);
  static const toast = Color(0xFF262626);
  static const placeholder = Color(0xFFF0F0F0);
  static const starOff = Color(0xFFC5C5C5);
}

/// Gaya teks DM Sans dengan ukuran/line-height dalam piksel seperti HTML.
class T {
  T._();

  static TextStyle s(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.ink,
    double? height,
    double spacing = 0,
  }) =>
      GoogleFonts.dmSans(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height == null ? null : height / size,
        letterSpacing: spacing,
      );

  static const w500 = FontWeight.w500;
  static const w600 = FontWeight.w600;
  static const w700 = FontWeight.w700;

  // Peran tipografi (design.md bagian 4).
  static TextStyle pageTitle() => s(25, weight: w600, height: 32, spacing: -.8);
  static TextStyle tabTitle() => s(26, weight: w600, height: 32, spacing: -.8);
  static TextStyle dashboardTitle() => s(28, weight: w600, height: 36, spacing: -1);
  static TextStyle section() => s(20, weight: w600, height: 28, spacing: -.6);
  static TextStyle subtitle() => s(12, color: AppColors.inkMuted, height: 20);
  static TextStyle body() => s(13, color: AppColors.inkMuted, height: 24);
  static TextStyle meta() => s(11, color: AppColors.subtle, height: 20);
  static TextStyle label() => s(13, weight: w500, height: 20);
}

/// Spasi horizontal konten. Revisi pengguna 27 Nov 2026: 20/24 px terasa
/// terlalu lebar di HP, diperkecil menjadi 16 px untuk semua lebar.
double gutter(BuildContext context) => 16;

/// Padding horizontal bottom bar pemilik/admin (sebelumnya 20/24 px).
/// Bar pencari tetap 0 px.
double navGutter(BuildContext context) => 8;

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.inkStrong,
      primary: AppColors.inkStrong,
      onPrimary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: AppColors.surface,
    splashFactory: InkRipple.splashFactory,
  );
  return base.copyWith(
    // google_fonts 9 memakai TextTheme dari paket material_ui yang berbeda
    // tipe dengan TextTheme Flutter 3.47, jadi cukup terapkan family DM Sans.
    textTheme: base.textTheme.apply(
      fontFamily: GoogleFonts.dmSans().fontFamily,
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.inkStrong,
      selectionColor: Color(0x33171717),
      selectionHandleColor: AppColors.inkStrong,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.inkStrong),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: AppColors.card,
      headerBackgroundColor: AppColors.inkStrong,
      headerForegroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: 1, space: 1),
  );
}
