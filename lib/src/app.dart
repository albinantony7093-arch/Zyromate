import 'package:flutter/material.dart';
import 'package:zyromate/src/presentation/screens/splash_screen/splash.dart';

class Zyromate extends StatelessWidget {
  const Zyromate({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zyromate',
      home: Splash(),
      debugShowCheckedModeBanner: false,
    );
  }
}
