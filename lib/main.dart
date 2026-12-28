import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:ownerside/pages/sessions/user_session_provider.dart';
import 'package:provider/provider.dart';
import 'package:ownerside/pages/features/authentication/login_ui/login.dart';
import 'package:ownerside/pages/providers/theme_provider.dart';
import 'package:ownerside/pages/themes/app_themes.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => UserSession()), // ✅ add this
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return MaterialApp(
          theme: AppThemes.lightTheme,
          darkTheme: AppThemes.darkTheme,
          // ✅ Now listens to your toggle
          themeMode: themeProvider.isDarkMode
              ? ThemeMode.dark
              : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          title: 'Devi Krupa Mart',
          home: const LoginPage(),
        );
      },
    );
  }
}
