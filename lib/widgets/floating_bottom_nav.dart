import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../core/app_dimens.dart';
import '../core/app_typography.dart';
import '../services/sound_service.dart';

/// Floating Neo-Brutalist Bottom Navigation Bar.
/// - Permukaan Warm Alabaster (#FBF8F3) dengan border solid #12312E & hard offset shadow
/// - Active Tab Expanded Pill (#17695D) dengan kurva ease-in-out (200ms)
/// - Inactive Tab 44x44px hit target (Fitts's law) dengan press scale 0.96 (120ms)
/// - Center Action (+) Coral Pill (#F05A37) dengan outline #12312E & hard shadow
class FloatingBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onPostTap;

  const FloatingBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onPostTap,
  });

  @override
  State<FloatingBottomNav> createState() => _FloatingBottomNavState();
}

class _FloatingBottomNavState extends State<FloatingBottomNav> {
  static const _kPressDuration = Duration(milliseconds: 120);
  static const _kResizeDuration = Duration(milliseconds: 200);
  static const _kEaseOut = Cubic(0.32, 0.72, 0, 1);
  static const _kEaseInOut = Cubic(0.77, 0, 0.175, 1);

  bool _isFabPressed = false;
  int? _pressedTabIndex;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: AppDimens.brutalCard(
              color: const Color(0xFFFBF8F3),
              radius: 32,
              borderWidth: 2.0,
              shadowOffset: const Offset(3, 4),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Tab 0: Home
                _buildTabItem(
                  index: 0,
                  label: 'Home',
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                ),

                // Tab 1: Hilang
                _buildTabItem(
                  index: 1,
                  label: 'Hilang',
                  icon: Icons.search_rounded,
                  activeIcon: Icons.search_rounded,
                ),

                // Center Action: Coral (+) Buat Laporan
                _buildCenterPostButton(),

                // Tab 2: Ditemukan
                _buildTabItem(
                  index: 2,
                  label: 'Ditemukan',
                  icon: Icons.check_circle_outline_rounded,
                  activeIcon: Icons.check_circle_rounded,
                ),

                // Tab 3: Profil
                _buildTabItem(
                  index: 3,
                  label: 'Profil',
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Center Action (+) Coral Pill Button
  Widget _buildCenterPostButton() {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isFabPressed = true),
      onTapUp: (_) {
        setState(() => _isFabPressed = false);
        SoundService.playClick();
        widget.onPostTap();
      },
      onTapCancel: () => setState(() => _isFabPressed = false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isFabPressed ? 0.95 : 1.0,
        duration: _kPressDuration,
        curve: _kEaseOut,
        child: AnimatedContainer(
          duration: _kPressDuration,
          curve: _kEaseOut,
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.coral500,
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFF12312E),
              width: 1.8,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF12312E),
                offset: _isFabPressed
                    ? const Offset(0.5, 1)
                    : const Offset(1.5, 2.5),
                blurRadius: 0,
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.add_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
        ),
      ),
    );
  }

  /// Tab Item: Expanded Pill saat aktif, Circular Icon (44x44) saat tidak aktif
  Widget _buildTabItem({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
  }) {
    final isSelected = widget.currentIndex == index;
    final isPressed = _pressedTabIndex == index;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressedTabIndex = index),
      onTapUp: (_) {
        setState(() => _pressedTabIndex = null);
        SoundService.playClick();
        widget.onTabSelected(index);
      },
      onTapCancel: () => setState(() => _pressedTabIndex = null),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: isPressed ? 0.96 : 1.0,
        duration: _kPressDuration,
        curve: _kEaseOut,
        child: AnimatedContainer(
          duration: _kResizeDuration,
          curve: _kEaseInOut,
          height: 44,
          padding: EdgeInsets.symmetric(
            horizontal: isSelected ? 14 : 0,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF17695D)
                : (isPressed ? const Color(0xFFEAF5F1) : Colors.transparent),
            borderRadius: BorderRadius.circular(22),
            border: isSelected
                ? Border.all(
                    color: const Color(0xFF12312E),
                    width: 1.6,
                  )
                : (isPressed
                    ? Border.all(
                        color: const Color(0xFF12312E),
                        width: 1.2,
                      )
                    : null),
            boxShadow: isSelected
                ? const [
                    BoxShadow(
                      color: Color(0xFF12312E),
                      offset: Offset(1.5, 2),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: isSelected
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      activeIcon,
                      color: Colors.white,
                      size: 19,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: AppTypography.style(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                )
              : SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Icon(
                      icon,
                      color: isPressed
                          ? const Color(0xFF12312E)
                          : const Color(0xFF5E6E6A),
                      size: 22,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
