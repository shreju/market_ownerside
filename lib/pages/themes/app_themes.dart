import 'package:flutter/material.dart';

class AppThemes {
  static const Color primaryOrange = Color(0xFFFF6D00);
  static const Color deepOrange = Color(0xFFE65100);

  static final lightTheme = ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: Colors.white,
    cardColor: Colors.white,
    primaryColor: primaryOrange,
    colorScheme: const ColorScheme.light(
      primary: primaryOrange,
      secondary: primaryOrange,
      surface: Colors.white,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
    ),
    fontFamily: 'Poppins',
    textTheme: const TextTheme(
      displayLarge: TextStyle(color: Color(0xFF111111), fontFamily: 'Poppins'),
      displayMedium: TextStyle(color: Color(0xFF111111), fontFamily: 'Poppins'),
      bodyLarge: TextStyle(color: Color(0xFF111111), fontFamily: 'Poppins'),
      bodyMedium: TextStyle(color: Color(0xFF555555), fontFamily: 'Poppins'),
      bodySmall: TextStyle(color: Color(0xFF999999), fontFamily: 'Poppins'),
      titleLarge: TextStyle(
        color: Color(0xFF111111),
        fontWeight: FontWeight.bold,
        fontFamily: 'Poppins',
      ),
      titleMedium: TextStyle(color: Color(0xFF111111), fontFamily: 'Poppins'),
      labelSmall: TextStyle(color: Color(0xFF999999), fontFamily: 'Poppins'),
    ),
    iconTheme: const IconThemeData(color: primaryOrange),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Color(0xFF111111),
      iconTheme: IconThemeData(color: primaryOrange),
      titleTextStyle: TextStyle(
        color: Color(0xFF111111),
        fontFamily: 'Poppins',
        fontWeight: FontWeight.bold,
        fontSize: 18,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryOrange,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: primaryOrange,
      foregroundColor: Colors.white,
    ),
    dividerColor: Color(0xFFE0E0E0),
  );

  static final darkTheme = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF0A0A0A),
    cardColor: const Color(0xFF1A1A1A),
    primaryColor: primaryOrange,
    colorScheme: const ColorScheme.dark(
      primary: primaryOrange,
      secondary: primaryOrange,
      surface: Color(0xFF1A1A1A),
      onPrimary: Colors.white,
      onSecondary: Colors.black,
    ),
    fontFamily: 'Poppins',
    textTheme: const TextTheme(
      displayLarge: TextStyle(color: Colors.white, fontFamily: 'Poppins'),
      displayMedium: TextStyle(color: Colors.white, fontFamily: 'Poppins'),
      bodyLarge: TextStyle(color: Colors.white, fontFamily: 'Poppins'),
      bodyMedium: TextStyle(color: Colors.white70, fontFamily: 'Poppins'),
      bodySmall: TextStyle(color: Colors.grey, fontFamily: 'Poppins'),
      titleLarge: TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.bold,
        fontFamily: 'Poppins',
      ),
      titleMedium: TextStyle(color: Colors.white, fontFamily: 'Poppins'),
      labelSmall: TextStyle(color: Colors.grey, fontFamily: 'Poppins'),
    ),
    iconTheme: const IconThemeData(color: primaryOrange),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0A0A0A),
      foregroundColor: Colors.white,
      iconTheme: IconThemeData(color: primaryOrange),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontFamily: 'Poppins',
        fontWeight: FontWeight.bold,
        fontSize: 18,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryOrange,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: primaryOrange,
      foregroundColor: Colors.white,
    ),
    dividerColor: Color(0xFF2A2A2A),
  );
}
