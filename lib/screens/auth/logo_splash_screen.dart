import 'package:flutter/material.dart';
import 'splash_screen.dart';

/// Screen 0: Initial Splash Screen
/// Terintegrasi secara seamless dengan [SplashScreen] yang mengorkestrasi
/// alur Logo Reveal (Putih) -> Morphing Warna -> Radar Loading (Hijau) dalam satu siklus animasi fluida.
class LogoSplashScreen extends StatelessWidget {
  const LogoSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SplashScreen();
  }
}
