import 'package:flutter/material.dart';

class AppColors {
  // ── Dark mode ──
  // Neutral, slightly warm-neutral slate surfaces (no blue-black "neon" cast).
  static const darkBg = Color(0xFF0F1012);
  static const darkSurface = Color(0xFF17181B);
  static const darkSurfaceHigh = Color(0xFF212328);
  static const darkSurfaceLow = Color(0xFF131417);
  static const darkBorder = Color(0xFF2A2C31);
  // One restrained, professional blue carries the whole app.
  static const darkPrimary = Color(0xFF5A74E0);
  static const darkPrimarySoft = Color(0xFF1E2234);
  // Accent folds into the primary so there is no second neon hue.
  static const darkAccent = darkPrimary;
  static const darkSuccess = Color(0xFF3DA06A);
  static const darkWarning = Color(0xFFD6A23C);
  static const darkError = Color(0xFFDB5A52);
  static const darkText = Color(0xFFE8E9EC);
  static const darkTextMuted = Color(0xFF979AA2);

  // Aliases to support existing UI components
  static const darkBlue = darkAccent;
  static const darkMint = darkSuccess;
  static const darkOrange = darkWarning;
  static const darkPink = darkError;

  // Light-mode aliases (matching dark-mode semantics)
  static const lightBlue = lightAccent;
  static const lightMint = lightSuccess;
  static const lightOrange = lightWarning;
  static const lightPink = lightError;

  // ── Light mode ──
  // Neutral grey canvas rather than a blue-tinted one.
  static const lightBg = Color(0xFFF4F5F7);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceHigh = Color(0xFFEEEFF2);
  static const lightSurfaceLow = Color(0xFFEFF0F3);
  static const lightBorder = Color(0xFFE0E2E8);
  static const lightPrimary = Color(0xFF4458CC);
  static const lightPrimarySoft = Color(0xFFECEEFA);
  static const lightAccent = lightPrimary;
  static const lightSuccess = Color(0xFF2E9A60);
  static const lightWarning = Color(0xFFB07A12);
  static const lightError = Color(0xFFCF4A43);
  static const lightText = Color(0xFF1A1C21);
  static const lightTextMuted = Color(0xFF636771);

  // ── Hero gradient helpers (theme-aware) ──
  // Low-contrast, same-family gradients; no vivid colour shifts.
  static const darkHeroGradientStart = darkPrimarySoft;
  static const darkHeroGradientEnd = darkSurfaceHigh;
  static const lightHeroGradientStart = Color(0xFFEEF0F7);
  static const lightHeroGradientEnd = Color(0xFFE4E7F1);

  // ── Ambient backdrop tints ──
  // Kept in the blue family and intentionally muted; the orb painter also
  // renders them at low opacity so the background reads as near-flat.
  static const glassOrbIndigo = darkPrimary;
  static const glassOrbCyan = Color(0xFF586089);
  static const glassOrbViolet = Color(0xFF3A3F55);
  static const glassOrbRose = Color(0xFFC7CAD4);

  // ── Soft shadow tints (neutral, not glowing) ──
  static const darkGlow = Color(0x14000000);
  static const lightGlow = Color(0x0D101010);
}
