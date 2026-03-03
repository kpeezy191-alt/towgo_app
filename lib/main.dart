import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:towgo_app/infoHandler/app_info.dart';
import 'package:towgo_app/screens/login_screen.dart';
import 'package:towgo_app/screens/main_screen.dart';
import 'package:towgo_app/screens/register_screen.dart';
import 'package:towgo_app/screens/search_places_screen.dart';
import 'package:towgo_app/splashscreen/splash_screen.dart';
import 'package:towgo_app/themeProvider/theme_provider.dart';
import 'package:towgo_app/widgets/pay_fare_amount_dialog.dart';

Future<void> main() async {
  runApp(const MyApp());
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AppInfo(),
      child: MaterialApp(
      title: 'Flutter Demo',
      themeMode: ThemeMode.system,
      theme: MyThemes.lightTheme,
      darkTheme: MyThemes.darkTheme,
      debugShowCheckedModeBanner: false,
      home: SplashScreen(),
    ),
  );
  }
}
