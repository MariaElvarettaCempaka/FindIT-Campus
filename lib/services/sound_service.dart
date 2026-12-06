import 'package:flutter/services.dart';

/// Layanan efek suara klik & haptic feedback bawaan sistem OS (0ms, tanpa download).
class SoundService {
  SoundService._();

  static Future<void> playClick() async {
    try {
      await SystemSound.play(SystemSoundType.click);
      await HapticFeedback.lightImpact();
    } catch (_) {
      // Aman diabaikan saat unit/widget test
    }
  }
}
