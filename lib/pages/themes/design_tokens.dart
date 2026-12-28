import 'package:flutter/material.dart';

// ─── Brand and Status Colors (same in both themes) ──────────────────────────
const kPrimary = Color(0xFFFF7A3D);
const kPrimaryDark = Color(0xFFE85F1F);
const kGreen = Color(0xFF16A34A);
const kAmber = Color(0xFFD97706);
const kRed = Color(0xFFDC2626);

// ─── Theme-aware tokens ─────────────────────────────────────────────────────
// Use Tk.of(context) inside any build method to get the right colors.
class Tk {
  final Color bg;
  final Color surface;
  final Color border;
  final Color text;
  final Color textSecond;
  final Color textMuted;
  final Color primaryLight;
  final Color slate100;
  final Color slate200;
  final Color greenBg, greenBorder;
  final Color amberBg, amberBorder;
  final Color redBg, redBorder;

  const Tk({
    required this.bg,
    required this.surface,
    required this.border,
    required this.text,
    required this.textSecond,
    required this.textMuted,
    required this.primaryLight,
    required this.slate100,
    required this.slate200,
    required this.greenBg,
    required this.greenBorder,
    required this.amberBg,
    required this.amberBorder,
    required this.redBg,
    required this.redBorder,
  });

  static const _light = Tk(
    bg: Color(0xFFFDF8F5),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE5E7F0),
    text: Color(0xFF0F172A),
    textSecond: Color(0xFF475569),
    textMuted: Color(0xFF94A3B8),
    primaryLight: Color(0xFFFFF1E8),
    slate100: Color(0xFFF1F5F9),
    slate200: Color(0xFFE2E8F0),
    greenBg: Color(0xFFF0FDF4),
    greenBorder: Color(0xFFBBF7D0),
    amberBg: Color(0xFFFFFBEB),
    amberBorder: Color(0xFFFDE68A),
    redBg: Color(0xFFFEF2F2),
    redBorder: Color(0xFFFECACA),
  );

  static const _dark = Tk(
    bg: Color(0xFF121212),
    surface: Color(0xFF1E1E1E),
    border: Color(0xFF2A2A2A),
    text: Color(0xFFF1F5F9),
    textSecond: Color(0xFFCBD5E1),
    textMuted: Color(0xFF94A3B8),
    primaryLight: Color(0xFF3A2418),
    slate100: Color(0xFF252525),
    slate200: Color(0xFF333333),
    greenBg: Color(0xFF052E16),
    greenBorder: Color(0xFF14532D),
    amberBg: Color(0xFF422006),
    amberBorder: Color(0xFF78350F),
    redBg: Color(0xFF450A0A),
    redBorder: Color(0xFF7F1D1D),
  );

  static Tk of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? _dark : _light;
  }
}
