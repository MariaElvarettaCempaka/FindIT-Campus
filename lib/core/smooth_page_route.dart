import 'package:flutter/material.dart';

/// Transisi Halaman mengikuti prinsip UX & Motion:
/// - Push Detail / Sub-halaman: 300ms masuk (`Cubic(0.32, 0.72, 0, 1)`), 220ms keluar (`Cubic(0.55, 0, 1, 0.45)`),
///   geser horizontal mikro (8%) + fade-in + subtle outgoing parallax.
/// - Perpindahan Tab Navbar (`isTabSwitch: true`): 160ms masuk / 120ms keluar cross-fade cepat
///   tanpa slide berat agar perpindahan antar tab terasa instan & bebas stutter.
/// - Menghormati `MediaQuery.disableAnimationsOf(context)` (Reduced Motion).
class SmoothPageRoute<T> extends PageRouteBuilder<T> {
  final Widget child;
  final bool isTabSwitch;

  static const _kEnterCurve = Cubic(0.32, 0.72, 0, 1);
  static const _kExitCurve = Cubic(0.55, 0, 1, 0.45);
  static const _kPushEnterDuration = Duration(milliseconds: 300);
  static const _kPushExitDuration = Duration(milliseconds: 220);
  static const _kTabEnterDuration = Duration(milliseconds: 160);
  static const _kTabExitDuration = Duration(milliseconds: 120);

  SmoothPageRoute({
    required this.child,
    this.isTabSwitch = false,
    super.settings,
  }) : super(
          pageBuilder: (context, animation, secondaryAnimation) => child,
          transitionDuration:
              isTabSwitch ? _kTabEnterDuration : _kPushEnterDuration,
          reverseTransitionDuration:
              isTabSwitch ? _kTabExitDuration : _kPushExitDuration,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (MediaQuery.disableAnimationsOf(context)) {
              return child;
            }

            final curved = CurvedAnimation(
              parent: animation,
              curve: _kEnterCurve,
              reverseCurve: _kExitCurve,
            );

            if (isTabSwitch) {
              return FadeTransition(
                opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curved),
                child: child,
              );
            }

            final outgoingParallax = CurvedAnimation(
              parent: secondaryAnimation,
              curve: _kEnterCurve,
              reverseCurve: _kExitCurve,
            );

            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(-0.025, 0.0),
                end: Offset.zero,
              ).animate(ReverseAnimation(outgoingParallax)),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.08, 0.0),
                  end: Offset.zero,
                ).animate(curved),
                child: FadeTransition(
                  opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curved),
                  child: child,
                ),
              ),
            );
          },
        );
}

