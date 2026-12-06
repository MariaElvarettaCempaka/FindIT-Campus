import 'package:flutter/material.dart';
import '../../core/app_dimens.dart';
import '../../core/app_typography.dart';
import '../../core/smooth_page_route.dart';
import '../../models/report_item_model.dart';
import '../../services/auth_service.dart';
import '../../services/report_service.dart';
import '../../widgets/app_toast_stack.dart';
import '../../widgets/apple_confirm_dialog.dart';
import '../../widgets/floating_bottom_nav.dart';
import '../auth/login_screen.dart';
import '../found/found_screen.dart';
import '../home/home_screen.dart';
import '../post/post_report_screen.dart';
import '../search/search_screen.dart';
import 'admin_locations_screen.dart';
import 'edit_profile_screen.dart';
import 'report_history_screen.dart';
import 'widgets/logout_dialog.dart';

/// Halaman Profil Pengguna (Figma Node 181:2164)
/// Terhubung langsung dengan Firestore & Firebase Auth (Modul Orang 1):
/// - Data pengguna realtime (Nama, Email, WhatsApp, Peran, Prodi, Foto)
/// - Baris statistik live realtime dihitung dari koleksi reports Firestore
/// - Mode Tamu (Guest Mode) dengan banner ajakan login & akses aman
/// - Sinkronisasi instan saat profil diedit di Firestore
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLogoutPressed = false;

  String _formatDisplayPhone(String raw) {
    if (raw.isEmpty) return '-';
    // Hapus format non-digit
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final clean = digits.startsWith('0') ? digits.substring(1) : (digits.startsWith('62') ? digits.substring(2) : digits);
    if (clean.isEmpty) return '-';
    if (clean.length >= 7) {
      final prefix = clean.substring(0, 3);
      final suffix = clean.substring(clean.length - 4);
      return '+62 $prefix-••••-$suffix';
    }
    return '+62 $clean';
  }

  Future<void> _handleLogout() async {
    final confirmed = await showLogoutDialog(context);
    if (confirmed == true) {
      await AuthService.instance.signOut();
      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _onBottomNavSelected(int index) {
    if (index == 3) return; // Sudah di halaman Profil

    if (index == 0) {
      Navigator.pushReplacement(
        context,
        SmoothPageRoute(
          child: const HomeScreen(),
          isTabSwitch: true,
        ),
      );
    } else if (index == 1) {
      Navigator.pushReplacement(
        context,
        SmoothPageRoute(
          child: const SearchScreen(),
          isTabSwitch: true,
        ),
      );
    } else if (index == 2) {
      Navigator.pushReplacement(
        context,
        SmoothPageRoute(
          child: const FoundScreen(),
          isTabSwitch: true,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserModel?>(
      stream: AuthService.instance.getUserStream(),
      initialData: AuthService.instance.currentUser,
      builder: (context, userSnapshot) {
        final user = userSnapshot.data ?? AuthService.instance.currentUser;
        final isGuest = AuthService.instance.isGuest || user == null;

        // Stream laporan milik user untuk menghitung statistik realtime
        return StreamBuilder<List<ReportItemModel>>(
          stream: !isGuest
              ? ReportService.getUserReports(user.uid)
              : Stream.value([]),
          builder: (context, reportsSnapshot) {
            final userReports = reportsSnapshot.data ?? [];
            final hasLiveReports = reportsSnapshot.hasData && userReports.isNotEmpty;

            final totalPostingan = hasLiveReports
                ? userReports.length
                : (isGuest ? 0 : user.totalPostingan);
            final laporanAktif = hasLiveReports
                ? userReports.where((r) => r.status != 'Selesai').length
                : (isGuest ? 0 : user.laporanAktif);
            final laporanSelesai = hasLiveReports
                ? userReports.where((r) => r.status == 'Selesai').length
                : (isGuest ? 0 : user.laporanSelesai);

            final name = isGuest ? 'Pengguna Tamu' : user.nama;
            final role = isGuest
                ? 'Mode Tamu · Jelajah Kampus'
                : '${user.peran} · ${user.prodi}';
            final email = isGuest ? '-' : user.email;
            final phone = isGuest ? '-' : _formatDisplayPhone(user.whatsapp);
            final initial = (!isGuest && name.isNotEmpty)
                ? name.substring(0, 1).toUpperCase()
                : 'T';

            return Scaffold(
              backgroundColor: const Color(0xFFF5F1E8), // Warm Alabaster 60% dominan agar kartu kontras
              body: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Konten Scrollable
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          24,
                          MediaQuery.of(context).padding.top + 20,
                          24,
                          118, // Ruang kosong untuk FloatingBottomNav
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Identitas Pengguna
                            Row(
                              children: [
                                // Avatar Peach 72x72 dengan dukungan Foto Profil Cloudinary
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    color: isGuest
                                        ? const Color(0xFFE0DDD5)
                                        : const Color(0xFFFFD9CC), // Peach
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF12312E),
                                      width: 2.0,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0xFF12312E),
                                        offset: Offset(2.5, 3.5),
                                        blurRadius: 0,
                                      ),
                                    ],
                                  ),
                                  child: ClipOval(
                                    child: (!isGuest && user.photoUrl.isNotEmpty)
                                        ? Image.network(
                                            user.photoUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) => Center(
                                              child: Text(
                                                initial,
                                                style: AppTypography.style(
                                                  fontSize: 30,
                                                  fontWeight: FontWeight.w800,
                                                  color: const Color(0xFF9B2C12),
                                                ),
                                              ),
                                            ),
                                          )
                                        : Center(
                                            child: isGuest
                                                ? const Icon(
                                                    Icons.person_outline_rounded,
                                                    size: 36,
                                                    color: Color(0xFF5B6E6B),
                                                  )
                                                : Text(
                                                    initial,
                                                    style:
                                                        AppTypography.style(
                                                      fontSize: 30,
                                                      fontWeight: FontWeight.w800,
                                                      color:
                                                          const Color(0xFF9B2C12),
                                                    ),
                                                  ),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                // Nama & Role
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: AppTypography.style(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: const Color(0xFF12312E),
                                          letterSpacing: -0.22,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        role,
                                        style: AppTypography.style(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w400,
                                          color: const Color(0xFF5B6E6B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // Banner Khusus Mode Tamu
                            if (isGuest) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: AppDimens.brutalCard(
                                  color: const Color(0xFFE8F5F1),
                                  radius: 20,
                                  borderWidth: 1.9,
                                  shadowOffset: const Offset(3, 4),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.info_outline_rounded,
                                          color: Color(0xFF1F7A6D),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Masuk untuk Fitur Lengkap',
                                          style: AppTypography.style(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFF12312E),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Masuk atau daftar akun FindIT Campus untuk membuat laporan barang hilang, melacak status temuan, dan menghubungi pemilik barang secara langsung.',
                                      style: AppTypography.style(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w400,
                                        color: const Color(0xFF5B6E6B),
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 44,
                                      child: ElevatedButton(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => const LoginScreen(),
                                            ),
                                          );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF1F7A6D),
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(22),
                                          ),
                                        ),
                                        child: Text(
                                          'Masuk ke Akun',
                                          style: AppTypography.style(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],

                            // Baris Statistik (3 Kartu)
                            Row(
                              children: [
                                Expanded(
                                  child: _buildStatCard(
                                    value: '$totalPostingan',
                                    label: 'Postingan',
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _buildStatCard(
                                    value: '$laporanAktif',
                                    label: 'Aktif',
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _buildStatCard(
                                    value: '$laporanSelesai',
                                    label: 'Selesai',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),

                            // Label Seksi: AKUN
                            Text(
                              'AKUN',
                              style: AppTypography.style(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF5B6E6B),
                                letterSpacing: 0.56,
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Kartu Daftar Akun (Neo-Brutalist Card)
                            Container(
                              width: double.infinity,
                              decoration: AppDimens.brutalCard(
                                color: Colors.white,
                                radius: 22,
                                borderWidth: 1.9,
                                shadowOffset: const Offset(3, 4),
                              ),
                              child: Column(
                                children: [
                                  // Baris 1: Edit Profil
                                  _buildAccountRow(
                                    icon: Icons.person_outline_rounded,
                                    iconBg: const Color(0xFFBFE9DA), // Mint
                                    title: 'Edit profil',
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Color(0xFF5B6E6B),
                                    ),
                                    onTap: () async {
                                      if (isGuest) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Silakan masuk terlebih dahulu untuk mengedit profil.'),
                                            backgroundColor: Color(0xFF1F7A6D),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                                        );
                                        return;
                                      }

                                      await Navigator.push<bool>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => const EditProfileScreen(),
                                        ),
                                      );
                                      if (mounted) {
                                        setState(() {});
                                      }
                                    },
                                  ),
                                  _buildDivider(),

                                  // Baris 2: Riwayat Laporan
                                  _buildAccountRow(
                                    icon: Icons.format_list_bulleted_rounded,
                                    iconBg: const Color(0xFFFFE8A3), // Kuning
                                    title: 'Riwayat laporan',
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '$totalPostingan',
                                          style: AppTypography.style(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF5B6E6B),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 20,
                                          color: Color(0xFF5B6E6B),
                                        ),
                                      ],
                                    ),
                                    onTap: () {
                                      if (isGuest) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Silakan masuk terlebih dahulu untuk melihat riwayat laporan.'),
                                            backgroundColor: Color(0xFF1F7A6D),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                                        );
                                        return;
                                      }

                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const ReportHistoryScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                  _buildDivider(),

                                  // Baris 3: Nomor WhatsApp (dengan pil Privat)
                                  _buildAccountRow(
                                    icon: Icons.phone_outlined,
                                    iconBg: const Color(0xFFFFD9CC), // Peach
                                    title: 'Nomor WhatsApp',
                                    subtitle: phone,
                                    trailing: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFCFEFE3), // Mint chip
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: const Color(0xFF12312E),
                                          width: 1.4,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.lock_rounded,
                                            size: 11,
                                            color: Color(0xFF14573F),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Privat',
                                            style: AppTypography.style(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF14573F),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  _buildDivider(),

                                  // Baris 4: Email
                                  _buildAccountRow(
                                    icon: Icons.mail_outline_rounded,
                                    iconBg: const Color(0xFFEDE8DF), // Neutral
                                    title: 'Email',
                                    subtitle: email,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Label Seksi: PENGATURAN
                            Text(
                              'PENGATURAN',
                              style: AppTypography.style(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF5B6E6B),
                                letterSpacing: 0.56,
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Kartu Daftar Pengaturan (Neo-Brutalist Card)
                            Container(
                              width: double.infinity,
                              decoration: AppDimens.brutalCard(
                                color: Colors.white,
                                radius: 22,
                                borderWidth: 1.9,
                                shadowOffset: const Offset(3, 4),
                              ),
                              child: Column(
                                children: [
                                  // Baris 1: Keamanan & Sandi
                                  _buildAccountRow(
                                    icon: Icons.shield_outlined,
                                    iconBg: const Color(0xFFBFE9DA), // Mint
                                    title: 'Keamanan & Kata Sandi',
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Color(0xFF5B6E6B),
                                    ),
                                    onTap: () => _showSecurityDialog(context, user),
                                  ),
                                  _buildDivider(),

                                  // Baris 2: Preferensi Notifikasi
                                  _buildAccountRow(
                                    icon: Icons.notifications_none_rounded,
                                    iconBg: const Color(0xFFFFE8A3), // Kuning
                                    title: 'Preferensi Notifikasi',
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Color(0xFF5B6E6B),
                                    ),
                                    onTap: () => _showNotificationSheet(context),
                                  ),
                                  _buildDivider(),

                                  // Baris 3: Kebijakan & Ketentuan Kampus
                                  _buildAccountRow(
                                    icon: Icons.article_outlined,
                                    iconBg: const Color(0xFFEDE8DF), // Neutral
                                    title: 'Ketentuan Layanan Kampus',
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Color(0xFF5B6E6B),
                                    ),
                                    onTap: () => _showCampusRulesDialog(context),
                                  ),
                                  _buildDivider(),

                                  // Baris 4: Tentang FindIT Campus
                                  _buildAccountRow(
                                    icon: Icons.info_outline_rounded,
                                    iconBg: const Color(0xFFFFD9CC), // Peach
                                    title: 'Tentang FindIT Campus',
                                    subtitle: 'Versi 1.0.0 (Build 1)',
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Color(0xFF5B6E6B),
                                    ),
                                    onTap: () => _showAboutAppDialog(context),
                                  ),
                                  if (!isGuest &&
                                      (user.peran.toLowerCase() == 'admin' ||
                                          user.peran.toLowerCase() ==
                                              'superadmin')) ...[
                                    _buildDivider(),
                                    _buildAccountRow(
                                      icon: Icons.admin_panel_settings_outlined,
                                      iconBg: const Color(0xFFEAF5F1),
                                      title: 'Panel Admin Kampus',
                                      subtitle: user.peran.toLowerCase() ==
                                              'superadmin'
                                          ? 'Kelola lokasi & akses admin'
                                          : 'Kelola lokasi kampus',
                                      trailing: const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 20,
                                        color: Color(0xFF5B6E6B),
                                      ),
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          SmoothPageRoute(
                                            child: AdminLocationsScreen(
                                              isSuperAdmin: user.peran
                                                      .toLowerCase() ==
                                                  'superadmin',
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Tombol Keluar (Outlined Coral) atau Masuk
                            if (!isGuest) ...[
                              GestureDetector(
                                onTapDown: (_) => setState(() => _isLogoutPressed = true),
                                onTapUp: (_) {
                                  setState(() => _isLogoutPressed = false);
                                  _handleLogout();
                                },
                                onTapCancel: () => setState(() => _isLogoutPressed = false),
                                child: AnimatedScale(
                                  scale: _isLogoutPressed ? 0.96 : 1.0,
                                  duration: const Duration(milliseconds: 110),
                                  child: Container(
                                    height: 54,
                                    width: double.infinity,
                                    decoration: AppDimens.brutalCard(
                                      color: Colors.white,
                                      radius: 27,
                                      borderWidth: 1.8,
                                      shadowOffset: const Offset(2.5, 3.5),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.logout_rounded,
                                          size: 20,
                                          color: Color(0xFFC8431F),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Keluar',
                                          style: AppTypography.style(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFFC8431F),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 2. Fixed Floating Capsule Bottom Navigation Bar
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: FloatingBottomNav(
                      currentIndex: 3, // Tab Profil aktif
                      onTabSelected: _onBottomNavSelected,
                      onPostTap: () async {
                        if (!await requireLoginForReport(context)) return;
                        if (!context.mounted) return;
                        Navigator.push<Map<String, dynamic>>(
                          context,
                          SmoothPageRoute(
                            child: const PostReportScreen(
                              initialType: ReportType.lost,
                              initialCampus: 'Ketintang',
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatCard({
    required String value,
    required String label,
  }) {
    return Container(
      height: 72,
      decoration: AppDimens.brutalCard(
        color: Colors.white,
        radius: 18,
        borderWidth: 1.8,
        shadowOffset: const Offset(2.5, 3.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: AppTypography.style(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF12312E),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTypography.style(
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF5B6E6B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountRow({
    required IconData icon,
    required Color iconBg,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF12312E),
                  width: 1.4,
                ),
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: 20,
                  color: const Color(0xFF12312E),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.style(
                      fontSize: 15,
                      fontWeight:
                          subtitle == null ? FontWeight.w700 : FontWeight.w400,
                      color: subtitle == null
                          ? const Color(0xFF12312E)
                          : const Color(0xFF5B6E6B),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.style(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF12312E),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }

  // 1. Dialog Keamanan & Kata Sandi (Apple Design & Charles UX)
  void _showSecurityDialog(BuildContext context, UserModel? user) {
    if (user == null || user.email.isEmpty) {
      AppToast.warning(
        context,
        title: 'Akun Belum Siap',
        message: 'Silakan masuk ke akun untuk mengelola keamanan sandi.',
      );
      return;
    }

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (dlgCtx) => _SecurityModalDialog(user: user),
    );
  }

  // 2. Bottom Sheet Preferensi Notifikasi
  void _showNotificationSheet(BuildContext context) {
    bool notifyNewItem = true;
    bool notifyWhatsApp = true;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFBF8F3),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: Color(0xFF12312E), width: 2.0),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD3E0DA),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Preferensi Notifikasi',
                      style: AppTypography.style(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF12312E),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Atur pemberitahuan laporan kehilangan dan temuan barang.',
                      style: AppTypography.style(
                        fontSize: 13,
                        color: const Color(0xFF5B6E6B),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: const Color(0xFF1F7A6D),
                      title: Text(
                        'Pemberitahuan Barang Baru',
                        style: AppTypography.style(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      subtitle: Text(
                        'Dapatkan notifikasi saat ada barang hilang/ditemukan yang cocok.',
                        style: AppTypography.style(
                          fontSize: 12.5,
                          color: const Color(0xFF5B6E6B),
                        ),
                      ),
                      value: notifyNewItem,
                      onChanged: (val) {
                        setSheetState(() => notifyNewItem = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: const Color(0xFF1F7A6D),
                      title: Text(
                        'Kontak WhatsApp Pemilik',
                        style: AppTypography.style(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      subtitle: Text(
                        'Izinkan penemu menghubungi nomor WhatsApp untuk verifikasi.',
                        style: AppTypography.style(
                          fontSize: 12.5,
                          color: const Color(0xFF5B6E6B),
                        ),
                      ),
                      value: notifyWhatsApp,
                      onChanged: (val) {
                        setSheetState(() => notifyWhatsApp = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: GestureDetector(
                        onTap: () {
                          Navigator.pop(sheetCtx);
                          AppToast.success(
                            context,
                            title: 'Pengaturan Disimpan',
                            message: 'Preferensi notifikasi berhasil diperbarui.',
                          );
                        },
                        child: Container(
                          alignment: Alignment.center,
                          decoration: AppDimens.brutalCard(
                            color: const Color(0xFF17695D),
                            radius: 16,
                            borderWidth: 1.8,
                            shadowOffset: const Offset(2.5, 3),
                          ),
                          child: Text(
                            'Selesai',
                            style: AppTypography.style(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // 3. Dialog Ketentuan Layanan Kampus
  void _showCampusRulesDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFBF8F3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF12312E), width: 2.0),
        ),
        title: Text(
          'Ketentuan Layanan Kampus',
          style: AppTypography.style(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF12312E),
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Prosedur Lost & Found Universitas Negeri Surabaya:',
                style: AppTypography.style(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF12312E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '1. Barang bernilai tinggi (dompet, laptop, HP, kunci kendaraan) yang ditemukan disarankan dititipkan ke Pos Satpam Kampus (Ketintang / Lidah Wetan) terdekat.\n\n'
                '2. Pengambilan barang wajib menunjukkan bukti kepemilikan yang sah (KTM, KTP, ciri khusus, atau bukti nomor IMEI/serial).\n\n'
                '3. Dilarang memposting informasi palsu atau mengklaim kepemilikan barang yang bukan miliknya.\n\n'
                '4. FindIT Campus memfasilitasi temu-kembali barang civitas akademika demi lingkungan kampus yang aman dan berintegritas.',
                style: AppTypography.style(
                  fontSize: 12.5,
                  color: const Color(0xFF5B6E6B),
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          GestureDetector(
            onTap: () => Navigator.pop(dlgCtx),
            child: Container(
              width: double.infinity,
              height: 46,
              alignment: Alignment.center,
              decoration: AppDimens.brutalCard(
                color: const Color(0xFF17695D),
                radius: 16,
                borderWidth: 1.8,
                shadowOffset: const Offset(2.5, 3),
              ),
              child: Text(
                'Saya Mengerti',
                style: AppTypography.style(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 4. Dialog Tentang FindIT Campus
  void _showAboutAppDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: const Color(0xFFFBF8F3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF12312E), width: 2.0),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: Color(0xFF12312E),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_rounded,
                color: Color(0xFF1F7A6D),
                size: 34,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'FindIT Campus',
              style: AppTypography.style(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF12312E),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Versi 1.0.0 (Build 1)',
              style: AppTypography.style(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1F7A6D),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Platform Lost & Found Resmi Civitas Akademika Universitas Negeri Surabaya.\n\n'
              'Dikembangkan oleh Tim FindIT Campus (Mahasiswa S1 Sistem Informasi UNESA) untuk membantu pelaporan dan pengembalian barang di lingkungan kampus secara cepat dan aman.\n\n'
              '© 2026 FindIT Campus. All rights reserved.',
              textAlign: TextAlign.center,
              style: AppTypography.style(
                fontSize: 12.5,
                color: const Color(0xFF5B6E6B),
                height: 1.45,
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          GestureDetector(
            onTap: () => Navigator.pop(dlgCtx),
            child: Container(
              width: double.infinity,
              height: 44,
              alignment: Alignment.center,
              decoration: AppDimens.brutalCard(
                color: Colors.white,
                radius: 16,
                borderWidth: 1.8,
                shadowOffset: const Offset(2, 3),
              ),
              child: Text(
                'Tutup',
                style: AppTypography.style(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF12312E),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 1,
        color: const Color(0xFFEFE9DD),
      ),
    );
  }
}

/// Modal Dialog Keamanan & Kata Sandi Berstandar Apple Design & Charles UX
/// Fitur:
/// 1. Ubah Kata Sandi Langsung di Aplikasi (dengan re-autentikasi kata sandi lama)
/// 2. Reset Kata Sandi via Email resmi Firebase
/// 3. Layout tombol simetris, responsif (min. 44pt touch target per Apple HIG)
class _SecurityModalDialog extends StatefulWidget {
  final UserModel user;

  const _SecurityModalDialog({required this.user});

  @override
  State<_SecurityModalDialog> createState() => _SecurityModalDialogState();
}

class _SecurityModalDialogState extends State<_SecurityModalDialog> {
  int _selectedTab = 0; // 0: Ubah Langsung, 1: Reset via Email
  bool _isSubmitting = false;

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  late final TextEditingController _currentPassController;
  late final TextEditingController _newPassController;
  late final TextEditingController _confirmPassController;

  @override
  void initState() {
    super.initState();
    _currentPassController = TextEditingController();
    _newPassController = TextEditingController();
    _confirmPassController = TextEditingController();
  }

  @override
  void dispose() {
    _currentPassController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;

    if (_selectedTab == 0) {
      // Validasi input Ubah Sandi
      final currentPass = _currentPassController.text.trim();
      final newPass = _newPassController.text.trim();
      final confirmPass = _confirmPassController.text.trim();

      if (currentPass.isEmpty) {
        AppToast.warning(
          context,
          title: 'Kata Sandi Lama Kosong',
          message: 'Masukkan kata sandi akunmu saat ini.',
        );
        return;
      }
      if (newPass.length < 6) {
        AppToast.warning(
          context,
          title: 'Kata Sandi Terlalu Pendek',
          message: 'Kata sandi baru minimal 6 karakter demi keamanan.',
        );
        return;
      }
      if (newPass == currentPass) {
        AppToast.warning(
          context,
          title: 'Kata Sandi Sama',
          message: 'Kata sandi baru tidak boleh sama dengan kata sandi saat ini.',
        );
        return;
      }
      if (newPass != confirmPass) {
        AppToast.warning(
          context,
          title: 'Konfirmasi Sandi Berbeda',
          message: 'Kata sandi baru dan konfirmasi tidak sesuai.',
        );
        return;
      }

      setState(() => _isSubmitting = true);
      try {
        await AuthService.instance.changePassword(
          currentPassword: currentPass,
          newPassword: newPass,
        );
        if (!mounted) return;
        Navigator.of(context).pop();
        AppToast.success(
          context,
          title: 'Kata Sandi Diperbarui',
          message: 'Kata sandi akunmu berhasil diperbarui.',
        );
      } catch (e) {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        AppToast.error(
          context,
          title: 'Gagal Mengubah Sandi',
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } else {
      // Kirim link reset ke email terdaftar
      setState(() => _isSubmitting = true);
      try {
        await AuthService.instance.sendPasswordReset(email: widget.user.email);
        if (!mounted) return;
        Navigator.of(context).pop();
        AppToast.success(
          context,
          title: 'Tautan Terkirim',
          message: 'Periksa email ${widget.user.email} untuk menyetel ulang kata sandi.',
        );
      } catch (e) {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        AppToast.error(
          context,
          title: 'Gagal Mengirim Tautan',
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          decoration: AppDimens.brutalCard(
            color: const Color(0xFFFBF8F3),
            radius: 24,
            borderWidth: 2.0,
            shadowOffset: const Offset(4, 5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Icon Badge (Apple Design standard)
              Center(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE8F5F1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.shield_outlined,
                    color: Color(0xFF1F7A6D),
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Keamanan & Sandi',
                textAlign: TextAlign.center,
                style: AppTypography.style(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF12312E),
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Kelola kata sandi akunmu agar tetap aman terlindungi',
                textAlign: TextAlign.center,
                style: AppTypography.style(
                  fontSize: 13,
                  color: const Color(0xFF5B6E6B),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),

              // Segmented Tabs (Neo-Brutalist toggle)
              Container(
                height: 46,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2EFE9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF12312E),
                    width: 1.6,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: _isSubmitting ? null : () => setState(() => _selectedTab = 0),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            color: _selectedTab == 0 ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: _selectedTab == 0
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.06),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Ubah Langsung',
                            style: AppTypography.style(
                              fontSize: 13,
                              fontWeight: _selectedTab == 0 ? FontWeight.w800 : FontWeight.w600,
                              color: _selectedTab == 0 ? const Color(0xFF1F7A6D) : const Color(0xFF5B6E6B),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: _isSubmitting ? null : () => setState(() => _selectedTab = 1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            color: _selectedTab == 1 ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: _selectedTab == 1
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.06),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Reset via Email',
                            style: AppTypography.style(
                              fontSize: 13,
                              fontWeight: _selectedTab == 1 ? FontWeight.w800 : FontWeight.w600,
                              color: _selectedTab == 1 ? const Color(0xFF1F7A6D) : const Color(0xFF5B6E6B),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Tab 1: Ubah Langsung
              if (_selectedTab == 0) ...[
                _buildPasswordField(
                  label: 'Kata Sandi Saat Ini',
                  controller: _currentPassController,
                  obscureText: _obscureCurrent,
                  onToggleVisibility: () => setState(() => _obscureCurrent = !_obscureCurrent),
                  hintText: 'Masukkan kata sandi lama',
                  icon: Icons.lock_outline_rounded,
                ),
                const SizedBox(height: 12),
                _buildPasswordField(
                  label: 'Kata Sandi Baru',
                  controller: _newPassController,
                  obscureText: _obscureNew,
                  onToggleVisibility: () => setState(() => _obscureNew = !_obscureNew),
                  hintText: 'Minimal 6 karakter',
                  icon: Icons.key_rounded,
                ),
                const SizedBox(height: 12),
                _buildPasswordField(
                  label: 'Konfirmasi Sandi Baru',
                  controller: _confirmPassController,
                  obscureText: _obscureConfirm,
                  onToggleVisibility: () => setState(() => _obscureConfirm = !_obscureConfirm),
                  hintText: 'Ulangi kata sandi baru',
                  icon: Icons.check_circle_outline_rounded,
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: _isSubmitting ? null : () => setState(() => _selectedTab = 1),
                    child: Text(
                      'Lupa sandi lama? Kirim email',
                      style: AppTypography.style(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1F7A6D),
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                // Tab 2: Reset via Email
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F5F0),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE5DFD5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5F1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.mark_email_read_outlined,
                              color: Color(0xFF1F7A6D),
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Email Terdaftar',
                                  style: AppTypography.style(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF5B6E6B),
                                  ),
                                ),
                                Text(
                                  widget.user.email,
                                  style: AppTypography.style(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF12312E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Tautan pemulihan kata sandi akan dikirimkan ke email terdaftarmu. Buka tautan tersebut untuk membuat kata sandi baru.',
                        style: AppTypography.style(
                          fontSize: 12.5,
                          color: const Color(0xFF5B6E6B),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),

              // Tombol Aksi Simetris (Neo-Brutalist)
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _isSubmitting ? null : () => Navigator.pop(context),
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: AppDimens.brutalCard(
                          color: Colors.white,
                          radius: 16,
                          borderWidth: 1.8,
                          shadowOffset: const Offset(2, 3),
                        ),
                        child: Text(
                          'Batal',
                          style: AppTypography.style(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF12312E),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: _isSubmitting ? null : _handleSubmit,
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: AppDimens.brutalCard(
                          color: const Color(0xFF17695D),
                          radius: 16,
                          borderWidth: 1.8,
                          shadowOffset: const Offset(2.5, 3),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : Text(
                                _selectedTab == 0 ? 'Simpan Sandi' : 'Kirim Tautan',
                                style: AppTypography.style(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    ),
    );
  }

  Widget _buildPasswordField({
    required String label,
    required TextEditingController controller,
    required bool obscureText,
    required VoidCallback onToggleVisibility,
    required String hintText,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.style(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: AppDimens.brutalCard(
            color: Colors.white,
            radius: 14,
            borderWidth: 1.6,
            shadowOffset: const Offset(2, 2.5),
          ),
          child: TextField(
            controller: controller,
            obscureText: obscureText,
            style: AppTypography.style(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF12312E),
            ),
            decoration: InputDecoration(
              filled: false,
              fillColor: Colors.transparent,
              isDense: true,
              hintText: hintText,
              hintStyle: AppTypography.style(
                fontSize: 13,
                color: const Color(0xFFA5B2AE),
              ),
              prefixIcon: Icon(icon, size: 18, color: const Color(0xFF5B6E6B)),
              suffixIcon: IconButton(
                icon: Icon(
                  obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 18,
                  color: const Color(0xFF5B6E6B),
                ),
                onPressed: onToggleVisibility,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
        ),
      ],
    );
  }
}
