import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../home/home_screen.dart';
import 'onboarding_screen.dart';

/// Screen 1: Master Splash & Loading Screen FindIT Campus
/// Menggabungkan Logo Reveal (Layar Putih/Cream #FBF8F3) dan Radar Loading (Layar Hijau #12312E)
/// secara seamless tanpa pergantian rute / tanpa kedip:
/// 1. Phase 1: Logo resmi tampil dengan animasi spring scale & fade in yang sangat jelas
/// 2. Phase 2: Background bermutasi mulus (ColorTween) dari cream ke dark teal, dan logo
///             dissolve secara presisi ke dalam kaca pembesar coral di pusat radar
/// 3. Phase 3: Gelombang radar bernapas, 3 floating tiles berayun harmonik, dan garis oranye
///             meluncur mengisi progres loading bar menuju Onboarding / Beranda
/// 4. Edge-to-edge 100% responsif tanpa celah/garis putih subpixel di semua resolusi
typedef AppLoadingScreen = SplashScreen;

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // 1. Controller Transisi Fase (Logo Putih -> Morphing Warna -> Radar Hijau)
  late final AnimationController _phaseController;
  late final Animation<Color?> _bgColorAnim;
  late final Animation<double> _logoEntranceScaleAnim;
  late final Animation<double> _logoEntranceOpacityAnim;
  late final Animation<double> _logoExitOpacityAnim;
  late final Animation<double> _logoExitScaleAnim;
  late final Animation<double> _radarFadeInAnim;

  // 2. Controller Loading Bar Oranye
  late final AnimationController _loadingController;
  late final Animation<double> _loadingAnimation;

  // 3. Controller Staggered Entrance Elemen Radar
  late final AnimationController _entranceController;
  late final Animation<double> _centerScaleAnim;
  late final Animation<double> _tile1ScaleAnim;
  late final Animation<double> _tile2ScaleAnim;
  late final Animation<double> _tile3ScaleAnim;
  late final Animation<double> _badgeLostScaleAnim;
  late final Animation<double> _badgeFoundScaleAnim;
  late final Animation<double> _textFadeAnim;
  late final Animation<Offset> _textSlideAnim;

  // 4. Controller Idle Floating & Breathing Radar
  late final AnimationController _idleController;

  @override
  void initState() {
    super.initState();

    // Pastikan status bar transparan dan bersih
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    // 1. Master Phase Controller (2400ms)
    _phaseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    // Animasi perubahan warna background dari cream (#FBF8F3) ke dark teal (#12312E)
    _bgColorAnim = ColorTween(
      begin: const Color(0xFFFBF8F3),
      end: const Color(0xFF12312E),
    ).animate(
      CurvedAnimation(
        parent: _phaseController,
        curve: const Interval(0.60, 0.95, curve: Curves.easeInOutCubic),
      ),
    );

    // Animasi logo membesar jelas saat awal (scale 0.76 ke 1.0)
    _logoEntranceScaleAnim = Tween<double>(begin: 0.76, end: 1.0).animate(
      CurvedAnimation(
        parent: _phaseController,
        curve: const Interval(0.04, 0.45, curve: Curves.easeOutBack),
      ),
    );

    // Animasi fade in logo (0.0 ke 1.0)
    _logoEntranceOpacityAnim = CurvedAnimation(
      parent: _phaseController,
      curve: const Interval(0.02, 0.35, curve: Curves.easeOutCubic),
    );

    // Animasi logo menghilang saat bertransisi ke radar (1.0 ke 0.0)
    _logoExitOpacityAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _phaseController,
        curve: const Interval(0.62, 0.90, curve: Curves.easeInOutCubic),
      ),
    );

    // Animasi logo mengecil fokus ke pusat kaca pembesar (1.0 ke 0.55)
    _logoExitScaleAnim = Tween<double>(begin: 1.0, end: 0.55).animate(
      CurvedAnimation(
        parent: _phaseController,
        curve: const Interval(0.62, 0.92, curve: Curves.easeInOutCubic),
      ),
    );

    // Animasi radar & tiles muncul setelah background mulai hijau
    _radarFadeInAnim = CurvedAnimation(
      parent: _phaseController,
      curve: const Interval(0.68, 1.0, curve: Curves.easeOutCubic),
    );

    // 2. Loading Bar Controller (2000ms)
    _loadingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _loadingAnimation = CurvedAnimation(
      parent: _loadingController,
      curve: Curves.easeInOutCubic,
    );

    // Navigasi otomatis setelah loading bar penuh
    _loadingController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (!mounted) return;
        bool isLoggedIn = false;
        try {
          isLoggedIn = FirebaseAuth.instance.currentUser != null;
        } catch (_) {}

        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                isLoggedIn ? const HomeScreen() : const OnboardingScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return FadeTransition(
                opacity: CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                ),
                child: child,
              );
            },
            transitionDuration: const Duration(milliseconds: 380),
          ),
        );
      }
    });

    // 3. Entrance Stagger Controller untuk elemen radar (850ms)
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _centerScaleAnim = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOutBack),
    );

    _tile1ScaleAnim = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.10, 0.55, curve: Curves.easeOutBack),
    );

    _tile2ScaleAnim = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.20, 0.65, curve: Curves.easeOutBack),
    );

    _tile3ScaleAnim = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.30, 0.75, curve: Curves.easeOutBack),
    );

    _badgeLostScaleAnim = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.35, 0.75, curve: Curves.easeOutBack),
    );

    _badgeFoundScaleAnim = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.45, 0.85, curve: Curves.easeOutBack),
    );

    _textFadeAnim = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.40, 0.85, curve: Curves.easeOutCubic),
    );
    _textSlideAnim = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.40, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    // 4. Idle Floating & Breathing Loop (3200ms)
    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat();

    // Trigger transisi entrance radar saat warna mulai hijau
    _phaseController.addListener(() {
      if (_phaseController.value >= 0.70 &&
          !_entranceController.isAnimating &&
          !_entranceController.isCompleted) {
        _entranceController.forward();
      }
    });

    // Jalankan loading bar setelah fase morphing selesai
    _phaseController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _loadingController.forward();
      }
    });

    // Mulai animasi entrance
    _phaseController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage('assets/images/logo_findit.png'), context)
        .catchError((_) {});
  }

  @override
  void dispose() {
    _phaseController.dispose();
    _loadingController.dispose();
    _entranceController.dispose();
    _idleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top;

    return AnimatedBuilder(
      animation: Listenable.merge([
        _phaseController,
        _loadingController,
        _entranceController,
        _idleController,
      ]),
      builder: (context, child) {
        final currentColor = _bgColorAnim.value ?? const Color(0xFFFBF8F3);
        final isWhiteVisible = _phaseController.value < 0.94;
        final isGreenVisible = _phaseController.value >= 0.65;
        final t = _idleController.value;

        // Status bar ikut menyesuaikan warna secara dinamis
        final isDarkTheme = _phaseController.value > 0.75;
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                isDarkTheme ? Brightness.light : Brightness.dark,
            systemNavigationBarColor: currentColor,
            systemNavigationBarIconBrightness:
                isDarkTheme ? Brightness.light : Brightness.dark,
          ),
        );

        // Osilasi floating harmonik out-of-phase
        final floatTile1 = math.sin(t * 2 * math.pi) * 3.5;
        final floatTile2 = math.sin((t + 0.33) * 2 * math.pi) * 4.0;
        final floatTile3 = math.sin((t + 0.66) * 2 * math.pi) * 3.8;

        // Breathing subtle radar (skala 0.985 - 1.015)
        final radarScale = 1.0 + (math.sin(t * 2 * math.pi) * 0.015);
        final radarOpacityPulse = 0.88 + (math.sin(t * 2 * math.pi) * 0.12);

        return Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: currentColor,
          body: SizedBox.expand(
            child: Container(
              color: currentColor, // Mencegah celah putih subpixel
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final screenHeight = constraints.maxHeight;
                  final screenWidth = constraints.maxWidth;

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // LAYER 1: Radar Hijau Loading (Tampil saat transisi ke hijau)
                      if (isGreenVisible)
                        Opacity(
                          opacity: _radarFadeInAnim.value.clamp(0.0, 1.0),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // 1. Glow Teal (Kanan Atas)
                              Positioned(
                                top: -100,
                                left: screenWidth * 0.55,
                                child: Container(
                                  width: 320,
                                  height: 320,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFF1F7A6D)
                                        .withValues(alpha: 0.28),
                                  ),
                                ),
                              ),

                              // 2. Glow Coral (Kiri Bawah)
                              Positioned(
                                bottom: -60,
                                left: -120,
                                child: Container(
                                  width: 300,
                                  height: 300,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFFF2603F)
                                        .withValues(alpha: 0.20),
                                  ),
                                ),
                              ),

                              // 3. Sparkle Dots Asli Figma
                              Positioned(
                                top: topInset + (screenHeight * 0.08),
                                left: 70,
                                child: _buildSparkleDot(
                                  size: 8,
                                  color: const Color(0xFFFFE8A3),
                                ),
                              ),
                              Positioned(
                                top: topInset + (screenHeight * 0.11),
                                right: 68,
                                child: _buildSparkleDot(
                                  size: 6,
                                  color: const Color(0xFFBFE9DA),
                                ),
                              ),
                              Positioned(
                                top: topInset + (screenHeight * 0.28),
                                left: 26,
                                child: _buildSparkleDot(
                                  size: 6,
                                  color: const Color(0xFFBFE9DA),
                                ),
                              ),
                              Positioned(
                                top: topInset + (screenHeight * 0.42),
                                right: 36,
                                child: _buildSparkleDot(
                                  size: 8,
                                  color: const Color(0xFFFFE8A3),
                                ),
                              ),
                              Positioned(
                                top: topInset + (screenHeight * 0.62),
                                left: 40,
                                child: _buildSparkleDot(
                                  size: 7,
                                  color: const Color(0xFFFFD9CC),
                                ),
                              ),

                              // 4. Area Visual Radar (Kaca Pembesar & 3 Floating Tiles)
                              Positioned(
                                top: topInset + (screenHeight * 0.05),
                                left: 0,
                                right: 0,
                                height: 380,
                                child: Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    // Gelombang Luar: 300px
                                    Transform.scale(
                                      scale: radarScale,
                                      child: Opacity(
                                        opacity:
                                            radarOpacityPulse.clamp(0.0, 1.0),
                                        child: Container(
                                          width: 300,
                                          height: 300,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: const Color(0xFFF2603F)
                                                  .withValues(alpha: 0.14),
                                              width: 2.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Gelombang Tengah: 230px
                                    Transform.scale(
                                      scale: radarScale,
                                      child: Container(
                                        width: 230,
                                        height: 230,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: const Color(0xFFF2603F)
                                                .withValues(alpha: 0.26),
                                            width: 2.0,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Gelombang Dalam: 170px
                                    Transform.scale(
                                      scale: radarScale,
                                      child: Container(
                                        width: 170,
                                        height: 170,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: const Color(0xFFBFE9DA)
                                                .withValues(alpha: 0.42),
                                            width: 2.0,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Lingkaran Pusat Coral 124x124 dengan Kaca Pembesar 3D
                                    ScaleTransition(
                                      scale: _centerScaleAnim,
                                      child: Container(
                                        width: 124,
                                        height: 124,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF2603F),
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFFF2603F)
                                                  .withValues(alpha: 0.50),
                                              blurRadius: 40,
                                              spreadRadius: 4,
                                              offset: const Offset(0, 18),
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: CustomPaint(
                                            size: const Size(64, 64),
                                            painter:
                                                _AppleMagnifyingGlassPainter(),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Tile 1: HP Kuning (Atas tengah)
                                    Positioned(
                                      top: 4 + floatTile1,
                                      child: ScaleTransition(
                                        scale: _tile1ScaleAnim,
                                        child: Transform.rotate(
                                          angle: 5 * math.pi / 180,
                                          child: Container(
                                            width: 64,
                                            height: 64,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFE8A3),
                                              borderRadius:
                                                  BorderRadius.circular(22),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.35),
                                                width: 1.2,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.16),
                                                  blurRadius: 16,
                                                  offset: const Offset(0, 10),
                                                ),
                                                BoxShadow(
                                                  color: const Color(0xFFFFE8A3)
                                                      .withValues(alpha: 0.35),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: Center(
                                              child: CustomPaint(
                                                size: const Size(30, 30),
                                                painter:
                                                    _ApplePhoneIconPainter(),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Tile 2: Dompet Peach (Kiri)
                                    Positioned(
                                      left: (screenWidth / 2) - 165,
                                      top: 55 + floatTile2,
                                      child: ScaleTransition(
                                        scale: _tile2ScaleAnim,
                                        child: Transform.rotate(
                                          angle: -9 * math.pi / 180,
                                          child: Container(
                                            width: 78,
                                            height: 78,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFD9CC),
                                              borderRadius:
                                                  BorderRadius.circular(26),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.35),
                                                width: 1.2,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.16),
                                                  blurRadius: 16,
                                                  offset: const Offset(0, 10),
                                                ),
                                                BoxShadow(
                                                  color: const Color(0xFFFFD9CC)
                                                      .withValues(alpha: 0.35),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: Center(
                                              child: CustomPaint(
                                                size: const Size(38, 38),
                                                painter:
                                                    _AppleWalletIconPainter(),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Tile 3: Kunci Mint (Kanan)
                                    Positioned(
                                      right: (screenWidth / 2) - 160,
                                      top: 85 + floatTile3,
                                      child: ScaleTransition(
                                        scale: _tile3ScaleAnim,
                                        child: Transform.rotate(
                                          angle: 8 * math.pi / 180,
                                          child: Container(
                                            width: 76,
                                            height: 76,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFBFE9DA),
                                              borderRadius:
                                                  BorderRadius.circular(26),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.35),
                                                width: 1.2,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.16),
                                                  blurRadius: 16,
                                                  offset: const Offset(0, 10),
                                                ),
                                                BoxShadow(
                                                  color: const Color(0xFFBFE9DA)
                                                      .withValues(alpha: 0.35),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: Center(
                                              child: CustomPaint(
                                                size: const Size(38, 38),
                                                painter: _AppleKeyIconPainter(),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Pill "Hilang" (Kiri radar)
                                    Positioned(
                                      left: (screenWidth / 2) - 170,
                                      top: 250,
                                      child: ScaleTransition(
                                        scale: _badgeLostScaleAnim,
                                        child: Transform.rotate(
                                          angle: -6 * math.pi / 180,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFD9CC),
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.45),
                                                width: 1.0,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.14),
                                                  blurRadius: 12,
                                                  offset: const Offset(0, 5),
                                                ),
                                              ],
                                            ),
                                            child: Text(
                                              'Hilang',
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF9B2C12),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Pill "Ditemukan" (Kanan radar)
                                    Positioned(
                                      right: (screenWidth / 2) - 165,
                                      top: 195,
                                      child: ScaleTransition(
                                        scale: _badgeFoundScaleAnim,
                                        child: Transform.rotate(
                                          angle: 4 * math.pi / 180,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFBFE9DA),
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.45),
                                                width: 1.0,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.14),
                                                  blurRadius: 12,
                                                  offset: const Offset(0, 5),
                                                ),
                                              ],
                                            ),
                                            child: Text(
                                              'Ditemukan',
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF14573F),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // 5. Teks Brand FindIT Campus
                              Positioned(
                                top: topInset + (screenHeight * 0.48),
                                left: 24,
                                right: 24,
                                child: FadeTransition(
                                  opacity: _textFadeAnim,
                                  child: SlideTransition(
                                    position: _textSlideAnim,
                                    child: Column(
                                      children: [
                                        RichText(
                                          textAlign: TextAlign.center,
                                          text: TextSpan(
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 42,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -1.2,
                                            ),
                                            children: const [
                                              TextSpan(
                                                text: 'FindIt',
                                                style: TextStyle(
                                                    color: Color(0xFFFBF8F3)),
                                              ),
                                              TextSpan(
                                                text: ' Campus',
                                                style: TextStyle(
                                                    color: Color(0xFFF2603F)),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Hilang? Temukan.\nMenemukan? Kembalikan.',
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                            height: 1.5,
                                            color: const Color(0xFFBFE9DA),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // 6. Garis Oren Animasi Loading (Bawah)
                              Positioned(
                                bottom: bottomInset + 36,
                                left: 24,
                                right: 24,
                                child: Center(
                                  child: Container(
                                    width: 160,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFBFE9DA)
                                          .withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    alignment: Alignment.centerLeft,
                                    child: AnimatedBuilder(
                                      animation: _loadingAnimation,
                                      builder: (context, child) {
                                        return Container(
                                          width: 160 * _loadingAnimation.value,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF2603F),
                                            borderRadius:
                                                BorderRadius.circular(3),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFFF2603F)
                                                    .withValues(alpha: 0.75),
                                                blurRadius: 8,
                                                offset: const Offset(0, 1),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // LAYER 2: Logo Resmi FindIT Campus (Layar Putih Phase 1)
                      if (isWhiteVisible)
                        Center(
                          child: Transform.scale(
                            scale: _logoEntranceScaleAnim.value *
                                _logoExitScaleAnim.value,
                            child: Opacity(
                              opacity: (_logoEntranceOpacityAnim.value *
                                      _logoExitOpacityAnim.value)
                                  .clamp(0.0, 1.0),
                              child: SizedBox(
                                width: 275,
                                height: 275,
                                child: Image.asset(
                                  'assets/images/logo_findit.png',
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          width: 96,
                                          height: 96,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF12312E),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.search_rounded,
                                            color: Color(0xFF1F7A6D),
                                            size: 52,
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        Text(
                                          'FindIT Campus',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 28,
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFF12312E),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  // Builder untuk Sparkle Dot
  Widget _buildSparkleDot({
    required double size,
    required Color color,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.65),
            blurRadius: size * 1.5,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// APPLE DESIGN CUSTOM PAINTERS: Kaca Pembesar 3D, HP, Dompet & Kunci
// =============================================================================

class _AppleMagnifyingGlassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.44;
    final cy = size.height * 0.44;
    final radius = size.width * 0.32;

    final lensRect = Rect.fromCircle(center: Offset(cx, cy), radius: radius);
    final lensPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.35),
        radius: 0.95,
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFE8F5F1),
          Color(0xFFCFEFE3),
        ],
        stops: [0.0, 0.60, 1.0],
      ).createShader(lensRect);
    canvas.drawCircle(Offset(cx, cy), radius, lensPaint);

    final rimPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6;
    canvas.drawCircle(Offset(cx, cy), radius, rimPaint);

    final highlightPath = Path()
      ..addArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: radius - 3.5),
        -math.pi * 0.85,
        math.pi * 0.55,
      );
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2;
    canvas.drawPath(highlightPath, highlightPaint);

    final handleStart = Offset(
      cx + radius * math.cos(math.pi / 4),
      cy + radius * math.sin(math.pi / 4),
    );
    final handleEnd = Offset(size.width * 0.88, size.height * 0.88);

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      handleStart + const Offset(1.5, 2.0),
      handleEnd + const Offset(1.5, 2.0),
      shadowPaint,
    );

    final handlePaint = Paint()
      ..color = const Color(0xFF12312E)
      ..strokeWidth = 6.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(handleStart, handleEnd, handlePaint);

    final gripPaint = Paint()
      ..color = const Color(0xFF1F7A6D)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    final gripStart = handleStart + const Offset(5.0, 5.0);
    final gripEnd = handleEnd - const Offset(3.0, 3.0);
    canvas.drawLine(gripStart, gripEnd, gripPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ApplePhoneIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = const Color(0xFF12312E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.22,
        size.height * 0.12,
        size.width * 0.56,
        size.height * 0.76,
      ),
      const Radius.circular(8.0),
    );
    canvas.drawRRect(phoneRect, strokePaint);

    canvas.drawLine(
      Offset(size.width * 0.42, size.height * 0.22),
      Offset(size.width * 0.58, size.height * 0.22),
      strokePaint..strokeWidth = 2.2,
    );

    canvas.drawCircle(
      Offset(size.width * 0.50, size.height * 0.76),
      1.8,
      Paint()..color = const Color(0xFF12312E),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AppleWalletIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = const Color(0xFF12312E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.14,
        size.height * 0.22,
        size.width * 0.72,
        size.height * 0.56,
      ),
      const Radius.circular(9.0),
    );
    canvas.drawRRect(bodyRect, strokePaint);

    final flapPath = Path()
      ..moveTo(size.width * 0.14, size.height * 0.38)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.52,
        size.width * 0.86,
        size.height * 0.38,
      );
    canvas.drawPath(flapPath, strokePaint);

    canvas.drawCircle(
      Offset(size.width * 0.70, size.height * 0.50),
      2.4,
      Paint()..color = const Color(0xFF9B2C12),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AppleKeyIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = const Color(0xFF12312E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(
      Offset(size.width * 0.36, size.height * 0.50),
      size.width * 0.18,
      strokePaint,
    );

    canvas.drawLine(
      Offset(size.width * 0.54, size.height * 0.50),
      Offset(size.width * 0.84, size.height * 0.50),
      strokePaint,
    );

    canvas.drawLine(
      Offset(size.width * 0.72, size.height * 0.50),
      Offset(size.width * 0.72, size.height * 0.64),
      strokePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.82, size.height * 0.50),
      Offset(size.width * 0.82, size.height * 0.60),
      strokePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
