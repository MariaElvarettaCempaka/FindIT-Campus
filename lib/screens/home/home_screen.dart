import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/app_colors.dart';
import '../../core/campus_locations.dart';
import '../../core/smooth_page_route.dart';
import '../../widgets/floating_bottom_nav.dart';
import '../../widgets/item_card.dart';
import '../../widgets/location_command_palette.dart';
import '../../widgets/notification_command_palette.dart';
import '../../widgets/app_toast_stack.dart';
import '../../widgets/apple_confirm_dialog.dart';
import '../../widgets/status_chip.dart';
import '../search/search_screen.dart';
import '../found/found_screen.dart';
import '../profile/profile_screen.dart';
import '../post/post_report_screen.dart';
import '../detail/detail_screen.dart';
import '../detail/found_detail_screen.dart';
import '../../models/report_item_model.dart';
import '../../services/auth_service.dart';
import '../../services/location_service.dart';
import '../../services/notification_service.dart';
import '../../services/report_service.dart';

/// Halaman Beranda (Home / Default & Home / Filter Active).
/// Implementasi presisi 1:1 sesuai Figma Node 181:2788 & Node 181:2652.
/// - Filter kategori bekerja in-place di halaman Beranda (tidak redirect ke Search)
/// - Menampilkan 'Laporan Kamu' & feed lengkap saat tab 'Semua' aktif
/// - Menampilkan item terfilter saat kategori (Dompet, HP, Kunci, dll.) dipilih
/// - Feedback tactile spring scale & dynamic shadow depth pada setiap interaksi
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentNavIndex = 0;
  int _selectedCategoryIndex = 0;
  int? _pressedCategoryIndex;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // State untuk micro-interactions
  bool _isBellPressed = false;
  bool _isLocationPressed = false;
  bool _isSortPressed = false;
  bool _isSortLatest = true;
  bool _isMyReportPressed = false;
  bool _isManagePressed = false;
  bool _isMyReportSwapPressed = false;
  bool? _selectedMyReportIsLost;

  // Lokasi aktif yang dipilih melalui Command Palette
  String _currentLocation = 'UNESA Kampus Ketintang, Surabaya';

  final List<String> _categories = [
    'Semua',
    'Dompet',
    'Elektronik',
    'HP',
    'Kunci',
    'KTM',
    'Lainnya',
  ];

  // Kampus aktif yang dipilih untuk filtering feed
  String get _selectedCampus =>
      LocationService.resolveEffectiveCampus(_currentLocation);
  bool get _isHotspotFilterActive =>
      !LocationService.isGpsOutsideCampus &&
      resolveSelectedHotspotKey(_currentLocation) != null;
  String get _activeLocationLabel => formatLocationFilterLabel(
        _currentLocation,
        overrideCampus: _selectedCampus,
        ignoreHotspot: LocationService.isGpsOutsideCampus,
      );

  @override
  void initState() {
    super.initState();
    _currentLocation = LocationService.activeLocationNotifier.value;
    LocationService.activeLocationNotifier.addListener(_onGlobalLocationChanged);
    _searchFocusNode.addListener(() {
      setState(() {});
    });
    _searchController.addListener(() {
      setState(() {});
    });
  }

  void _onGlobalLocationChanged() {
    if (!mounted) return;
    final nextLocation = LocationService.activeLocationNotifier.value;
    if (_currentLocation != nextLocation) {
      setState(() {
        _currentLocation = nextLocation;
      });
    }
  }

  @override
  void dispose() {
    LocationService.activeLocationNotifier
        .removeListener(_onGlobalLocationChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _navigateToDetailFromModel(ReportItemModel report) {
    ReportService.incrementViewCount(report.id);
    if (!report.isLost) {
      if (report.isOwner) {
        Navigator.push(
          context,
          SmoothPageRoute(
            child: FoundDetailScreen(
              item: report.toFoundItemMap(),
              isOwner: true,
            ),
          ),
        );
        return;
      }
      // Laporan barang ditemukan milik orang lain diarahkan ke modul FoundScreen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const FoundScreen(),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailScreen(
          report: report,
          isOwner: report.isOwner,
        ),
      ),
    );
  }

  Future<void> _navigateToSearch([String? query]) async {
    final result = await Navigator.push<int>(
      context,
      SmoothPageRoute(
        child: SearchScreen(initialQuery: query),
      ),
    );
    // Saat kembali ke halaman HomeScreen, selalu sinkronkan tab aktif kembali ke Home (0)
    if (mounted) {
      setState(() {
        _currentNavIndex = result ?? 0;
      });
    }
  }

  Future<void> _navigateToCreateReport([ReportType initialType = ReportType.lost]) async {
    if (!await requireLoginForReport(context)) return;
    if (!mounted) return;
    final activeCampus = _currentLocation.toLowerCase().contains('lidah')
        ? 'Lidah Wetan'
        : 'Ketintang';
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      SmoothPageRoute(
        child: PostReportScreen(
          initialType: initialType,
          initialCampus: activeCampus,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {});
      AppToast.success(
        context,
        title: 'Laporan Terkirim',
        message: 'Laporan kamu berhasil masuk ke sistem.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBF8F3), // AppColors.bgCanvas
      body: Stack(
        fit: StackFit.expand, // Memastikan Stack selalu memenuhi seluruh layar (navbar tetap fixed di bawah)
        children: [
          // Konten Scrollable
          SafeArea(
            bottom: false,
            child: ScrollConfiguration(
              behavior: const ScrollBehavior().copyWith(scrollbars: false),
              child: RepaintBoundary(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      _buildHeader(),
                      const SizedBox(height: 16),
                      _buildSearchBar(),
                      const SizedBox(height: 14),
                      _buildCategoryFilters(),
                      const SizedBox(height: 22),

                      // Jika filter "Semua" aktif (default view):
                      if (_selectedCategoryIndex == 0) ...[
                        _buildMyReportsSection(),
                        const SizedBox(height: 14),
                        _buildCampusImpactBar(),
                        const SizedBox(height: 20),
                        _buildCampusFeedSection(),
                      ] else ...[
                        // Jika kategori spesifik dipilih (Home / Filter Active - Figma 181:2652):
                        _buildFilteredSection(),
                      ],

                      // Spacer bawah disesuaikan agar kartu terakhir tetap terbaca saat mentok di bawah dan blur saat scroll
                      const SizedBox(height: 118),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Floating Capsule Bottom Navigation Bar (Elevated Floating FAB)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingBottomNav(
              currentIndex: _currentNavIndex,
              onTabSelected: (index) {
                if (index == 0) {
                  setState(() => _currentNavIndex = 0);
                } else if (index == 1) {
                  _navigateToSearch();
                } else if (index == 2) {
                  Navigator.push(
                    context,
                    SmoothPageRoute(child: const FoundScreen()),
                  ).then((_) {
                    if (mounted) {
                      setState(() => _currentNavIndex = 0);
                    }
                  });
                } else if (index == 3) {
                  Navigator.push(
                    context,
                    SmoothPageRoute(child: const ProfileScreen()),
                  ).then((_) {
                    if (mounted) {
                      setState(() => _currentNavIndex = 0);
                    }
                  });
                } else {
                  setState(() => _currentNavIndex = index);
                }
              },
              onPostTap: () {
                _navigateToCreateReport(ReportType.lost);
              },
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 1. HEADER (Sapaan Real-Time via AuthService, Nama Panggilan, Lokasi, Bell)
  // ===========================================================================
  Widget _buildHeader() {
    return ListenableBuilder(
      listenable: AuthService.instance,
      builder: (_, _) {
        final nameToShow = AuthService.instance.displaySapaan;

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Halo,',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF12312E),
                    ),
                  ),
                  Text(
                    nameToShow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                      color: const Color(0xFF12312E),
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 5),

                  // Dropdown Lokasi dengan Tactile Touch Response (Membuka Command Palette)
                  GestureDetector(
                    onTapDown: (_) => setState(() => _isLocationPressed = true),
                    onTapUp: (_) async {
                      setState(() => _isLocationPressed = false);
                      final selected = await showLocationCommandPalette(
                        context,
                        currentLocation: _currentLocation,
                      );
                      if (selected != null && mounted) {
                        setState(() {
                          _currentLocation = selected;
                        });
                        AppToast.info(
                          context,
                          title: 'Lokasi Kampus',
                          message: 'Lokasi aktif diubah ke "$selected".',
                        );
                      }
                    },
                    onTapCancel: () => setState(() => _isLocationPressed = false),
                    child: AnimatedScale(
                      scale: _isLocationPressed ? 0.96 : 1.0,
                      duration: const Duration(milliseconds: 100),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        color: Colors.transparent,
                        child: ValueListenableBuilder<bool>(
                          valueListenable: LocationService.isRealtimeGpsEnabled,
                          builder: (context, isGpsLive, _) {
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isGpsLive
                                      ? Icons.my_location_rounded
                                      : Icons.location_on_outlined,
                                  size: 14,
                                  color: const Color(0xFF17695D),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    _currentLocation,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isGpsLive
                                          ? const Color(0xFF17695D)
                                          : const Color(0xFF5E6E6A),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 14,
                                  color: Color(0xFF5E6E6A),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Notifikasi Bell Circle (49x49) dengan Tactile Bounce & Badge Dot Real-time
            StreamBuilder<int>(
              stream: NotificationService.getUnreadCountStream(
                campus: _selectedCampus,
              ),
              initialData: 0,
              builder: (context, snapshot) {
                final unreadCount = snapshot.data ?? 0;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => setState(() => _isBellPressed = true),
                  onTapCancel: () => setState(() => _isBellPressed = false),
                  onTap: () async {
                    setState(() => _isBellPressed = false);
                    await showNotificationCommandPalette(
                      context,
                      initialUnreadCount: unreadCount,
                    );
                  },
                  child: AnimatedScale(
                    scale: _isBellPressed ? 0.90 : 1.0,
                    duration: const Duration(milliseconds: 110),
                    curve: Curves.easeOutCubic,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      curve: Curves.easeOutCubic,
                      width: 49,
                      height: 49,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFDEE8E2).withValues(alpha: 0.6),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF12302E).withValues(
                              alpha: _isBellPressed ? 0.03 : 0.08,
                            ),
                            offset: _isBellPressed
                                ? const Offset(0, 2)
                                : const Offset(0, 4),
                            blurRadius: _isBellPressed ? 4 : 12,
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Icon(
                            Icons.notifications_none_rounded,
                            color: Color(0xFF12312E),
                            size: 24,
                          ),
                          // Active notification indicator dot (Real-time dari Firestore)
                          if (unreadCount > 0)
                            Positioned(
                              top: 13,
                              right: 14,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: AppColors.coral500,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.white, width: 1.5),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // 2. SEARCH BAR (Tap to SearchScreen)
  // ===========================================================================
  Widget _buildSearchBar() {
    return GestureDetector(
      onTap: () => _navigateToSearch(),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: const Color(0xFFDEE8E2),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF12312E).withValues(alpha: 0.04),
              offset: const Offset(0, 3),
              blurRadius: 8,
              spreadRadius: 0,
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.search_rounded,
              color: Color(0xFF5E6E6A),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Cari nama barang...',
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF5E6E6A),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. FILTER KATEGORI (Chips yang memfilter in-place di Beranda)
  // ===========================================================================
  Widget _buildCategoryFilters() {
    return ScrollConfiguration(
      behavior: const ScrollBehavior().copyWith(scrollbars: false),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: List.generate(_categories.length, (index) {
          final isSelected = _selectedCategoryIndex == index;
          final isPressed = _pressedCategoryIndex == index;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTapDown: (_) => setState(() => _pressedCategoryIndex = index),
              onTapUp: (_) {
                setState(() {
                  _pressedCategoryIndex = null;
                  _selectedCategoryIndex = index;
                });
              },
              onTapCancel: () => setState(() => _pressedCategoryIndex = null),
              child: AnimatedScale(
                scale: isPressed ? 0.93 : 1.0,
                duration: const Duration(milliseconds: 110),
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFF12312E) : Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF12312E)
                          : const Color(0xFFDEE8E2),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected
                            ? const Color(0xFF12312E).withValues(alpha: 0.22)
                            : const Color(0xFF12312E).withValues(alpha: 0.04),
                        offset: isSelected ? const Offset(0, 4) : const Offset(0, 2),
                        blurRadius: isSelected ? 10 : 6,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected ? Colors.white : const Color(0xFF12312E),
                    ),
                    child: Text(_categories[index]),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    ),
  );
  }


  // ===========================================================================
  // EMPTY STATE (Figma Node 181:2639 - Home / Empty)
  // ===========================================================================
  Widget _buildEmptyHomeState({String? category}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 48, bottom: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Cardboard Box Illustration (Node 181:2647)
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: Color(0xFFEFE9DF),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(
                  Icons.inventory_2_rounded,
                  size: 38,
                  color: Color(0xFF9E7B58),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Judul Belum ada laporan terbaru (Node 181:2648)
            Text(
              category != null
                  ? 'Belum ada laporan untuk "$category"'
                  : (_isHotspotFilterActive
                      ? 'Belum ada laporan di $_activeLocationLabel'
                      : 'Belum ada laporan terbaru'),
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF12312E),
              ),
            ),
            const SizedBox(height: 8),

            // Subtitle Penjelasan (Node 181:2649)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(
                category != null
                    ? 'Belum ada laporan di kategori ini. Jadilah yang pertama melaporkan barang hilang atau ditemukan!'
                    : (_isHotspotFilterActive
                        ? 'Tidak ada barang hilang aktif di area ini. Coba tampilkan semua area $_selectedCampus.'
                        : 'Jadilah yang pertama melaporkan barang hilang atau ditemukan di kampus!'),
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF5E6E6A),
                  height: 1.45,
                ),
              ),
            ),
            if (_isHotspotFilterActive) ...[
              const SizedBox(height: 14),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _currentLocation = 'UNESA Kampus $_selectedCampus, Surabaya';
                  });
                },
                icon: const Icon(Icons.public_rounded, size: 16, color: Color(0xFF17695D)),
                label: Text(
                  'Lihat Semua di $_selectedCampus',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF17695D),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),

            // Tombol "+ Buat Laporan" (Node 181:2650)
            GestureDetector(
              onTap: () {
                _navigateToCreateReport(ReportType.lost);
              },
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                decoration: BoxDecoration(
                  color: const Color(0xFF17695D),
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF17695D).withValues(alpha: 0.35),
                      offset: const Offset(0, 4),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Buat Laporan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 4. SECTION FILTER AKTIF (Figma Node 181:2652 - Tampil saat Kategori Dipilih)
  // ===========================================================================
  Widget _buildFilteredSection() {
    final selectedCategory = _categories[_selectedCategoryIndex];

    return StreamBuilder<List<ReportItemModel>>(
      stream: ReportService.getReportsStream(
        isLost: true,
        campus: _isHotspotFilterActive ? null : _selectedCampus,
        category: selectedCategory,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: CircularProgressIndicator(color: Color(0xFF17695D)),
            ),
          );
        }

        if (snapshot.hasError) {
          return _buildFeedErrorCard();
        }

        final filteredItems = (snapshot.data ?? []).where((item) {
          return matchesSelectedLocation(
            _currentLocation,
            campus: item.campus,
            locationName: item.location,
            campusLocationId: item.campusLocationId,
            overrideCampus: _selectedCampus,
            ignoreHotspot: LocationService.isGpsOutsideCampus,
          );
        }).toList();

        if (filteredItems.isEmpty) {
          return _buildEmptyHomeState(category: selectedCategory);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: filteredItems.map((item) {
            return ItemCard(
              title: item.title,
              location: '${item.location} • ${item.timeAgo}',
              timeAgo: item.timeAgo,
              status: item.isLost ? ReportStatus.lost : ReportStatus.found,
              imageAsset: item.imageAsset,
              imageUrl: item.imageUrl,
              snippet: item.description,
              onTap: () {
                _navigateToDetailFromModel(item);
              },
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildFeedErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFDEE8E2),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 36,
            color: Color(0xFF5E6E6A),
          ),
          const SizedBox(height: 10),
          Text(
            'Belum dapat memuat daftar laporan',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF12312E),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pastikan koneksi internet lancar atau coba masuk dengan akunmu.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              color: const Color(0xFF5E6E6A),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // CAMPUS IMPACT BAR (Statistik Real-Time Sesuai Kampus Terpilih)
  // ===========================================================================
  Widget _buildCampusImpactBar() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('reports').snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];

        // Filter laporan sesuai lokasi/hotspot aktif agar angka konsisten dengan feed
        final campusDocs = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          return matchesSelectedLocation(
            _currentLocation,
            campus: data['campus']?.toString() ?? 'Ketintang',
            locationName: data['location']?.toString() ?? '',
            campusLocationId: data['campusLocationId']?.toString(),
            overrideCampus: _selectedCampus,
            ignoreHotspot: LocationService.isGpsOutsideCampus,
          );
        }).toList();

        int lostActive = 0;
        int foundActive = 0;
        int resolvedCount = 0;

        for (final doc in campusDocs) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final status = (data['status']?.toString() ?? '').toLowerCase();
          final isResolved =
              status == 'resolved' || status == 'selesai' || status == 'ditemukan_selesai';
          if (isResolved) {
            resolvedCount++;
          } else {
            final isLost = data['isLost'] as bool? ?? data['islost'] as bool? ?? true;
            if (isLost) {
              lostActive++;
            } else {
              foundActive++;
            }
          }
        }

        final activeCount = lostActive + foundActive;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF5F1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFD0E6DE),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF17695D).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(
                    Icons.volunteer_activism_rounded,
                    size: 15,
                    color: Color(0xFF17695D),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: const Color(0xFF12312E),
                      height: 1.3,
                    ),
                    children: [
                      TextSpan(
                        text: snapshot.hasError
                            ? 'Akses Terbatas'
                            : (activeCount > 0
                                ? '$activeCount Laporan Aktif di $_activeLocationLabel'
                                : 'Sistem Aktif'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(
                        text: '  •  ',
                        style: TextStyle(
                          color: const Color(0xFF17695D).withValues(alpha: 0.4),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextSpan(
                        text: snapshot.hasError
                            ? 'Masuk untuk melihat laporan'
                            : (activeCount > 0
                                ? '$lostActive hilang · $foundActive temuan${resolvedCount > 0 ? ' · $resolvedCount kembali' : ''}'
                                : 'Belum ada laporan aktif di $_activeLocationLabel'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF17695D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // 5. SECTION "Laporan Kamu" (Apple Compact Split Hero Card)
  // ===========================================================================
  Widget _buildMyReportsSection() {
    return StreamBuilder<List<ReportItemModel>>(
      stream: ReportService.getUserReports(),
      builder: (context, snapshot) {
        final userReports = snapshot.data ?? [];
        if (userReports.isEmpty) {
          return const SizedBox.shrink();
        }

        final lostReports = userReports.where((r) => r.isLost).toList();
        final foundReports = userReports.where((r) => !r.isLost).toList();
        final hasBothTypes = lostReports.isNotEmpty && foundReports.isNotEmpty;

        final effectiveIsLost = hasBothTypes
            ? (_selectedMyReportIsLost ?? userReports.first.isLost)
            : userReports.first.isLost;
        final bucketReports = hasBothTypes
            ? (effectiveIsLost ? lostReports : foundReports)
            : userReports;
        final activeInBucket = bucketReports.where((r) => !r.isCompleted);
        final myReport =
            activeInBucket.isNotEmpty ? activeInBucket.first : bucketReports.first;
        final activeCount = userReports.where((r) => !r.isCompleted).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Judul Seksi + Filter Swap Status + Live Badge Aktif
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Laporan Kamu',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      if (hasBothTypes) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTapDown: (_) =>
                              setState(() => _isMyReportSwapPressed = true),
                          onTapUp: (_) {
                            setState(() {
                              _isMyReportSwapPressed = false;
                              _selectedMyReportIsLost = !effectiveIsLost;
                            });
                          },
                          onTapCancel: () =>
                              setState(() => _isMyReportSwapPressed = false),
                          child: AnimatedScale(
                            scale: _isMyReportSwapPressed ? 0.93 : 1.0,
                            duration: const Duration(milliseconds: 100),
                            curve: Curves.easeOutCubic,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: effectiveIsLost
                                    ? const Color(0xFFFDECE8)
                                    : const Color(0xFFE6F4F0),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                  color: effectiveIsLost
                                      ? const Color(0xFFE05D44)
                                          .withValues(alpha: 0.28)
                                      : const Color(0xFF17695D)
                                          .withValues(alpha: 0.24),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedRotation(
                                    turns: effectiveIsLost ? 0.0 : 0.5,
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    child: Icon(
                                      Icons.swap_horiz_rounded,
                                      size: 13,
                                      color: effectiveIsLost
                                          ? const Color(0xFFB83B24)
                                          : const Color(0xFF17695D),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    effectiveIsLost ? 'Hilang' : 'Temuan',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: effectiveIsLost
                                          ? const Color(0xFFB83B24)
                                          : const Color(0xFF17695D),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Pill status aktif
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF17695D).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: const Color(0xFF17695D).withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF17695D),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$activeCount Aktif',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF17695D),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Apple Compact Split Hero Card (~170px)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: GestureDetector(
                key: ValueKey('${myReport.id}_$effectiveIsLost'),
              onTapDown: (_) => setState(() => _isMyReportPressed = true),
              onTapUp: (_) {
                setState(() => _isMyReportPressed = false);
                _navigateToDetailFromModel(myReport);
              },
              onTapCancel: () => setState(() => _isMyReportPressed = false),
              child: AnimatedScale(
                scale: _isMyReportPressed ? 0.985 : 1.0,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: _isMyReportPressed
                          ? const Color(0xFF17695D).withValues(alpha: 0.3)
                          : const Color(0xFFDEE8E2).withValues(alpha: 0.75),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF12312E).withValues(
                          alpha: _isMyReportPressed ? 0.03 : 0.07,
                        ),
                        offset: _isMyReportPressed
                            ? const Offset(0, 2)
                            : const Offset(0, 5),
                        blurRadius: _isMyReportPressed ? 6 : 16,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Upper Split Section
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left Thumbnail (92x92)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                width: 92,
                                height: 92,
                                color: const Color(0xFFFFD9CC),
                                child: (myReport.imageUrl != null && myReport.imageUrl!.isNotEmpty)
                                    ? Image.network(
                                        myReport.imageUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) {
                                          return const Center(
                                            child: Icon(
                                              Icons.inventory_2_rounded,
                                              size: 36,
                                              color: Color(0xFF6B210F),
                                            ),
                                          );
                                        },
                                      )
                                    : (myReport.imageAsset != null
                                        ? Image.asset(
                                            myReport.imageAsset!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) {
                                              return const Center(
                                                child: Icon(
                                                  Icons.wallet_rounded,
                                                  size: 36,
                                                  color: Color(0xFF6B210F),
                                                ),
                                              );
                                            },
                                          )
                                        : const Center(
                                            child: Icon(
                                              Icons.inventory_2_rounded,
                                              size: 36,
                                              color: Color(0xFF6B210F),
                                            ),
                                          )),
                              ),
                            ),
                            const SizedBox(width: 14),

                            // Right Content Column
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Status & indicator
                                  Row(
                                    children: [
                                      myReport.isLost
                                          ? const StatusChip.lost()
                                          : const StatusChip.found(),
                                      const Spacer(),
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF17695D),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        myReport.timeAgo,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF17695D),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),

                                  // Judul Barang
                                  Text(
                                    myReport.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF12312E),
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 4),

                                  // Lokasi
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on_rounded,
                                        size: 13,
                                        color: Color(0xFF17695D),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          myReport.location,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFF4F625E),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),

                                  // Stats
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.visibility_outlined,
                                        size: 12,
                                        color: Color(0xFF7D8E89),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '${myReport.viewsCount}x dilihat',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFF7D8E89),
                                        ),
                                      ),
                                      Text(
                                        '  •  ',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          color: const Color(0xFF7D8E89),
                                        ),
                                      ),
                                      Text(
                                        '${myReport.responsesCount} respon',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF17695D),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Divider
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: const Color(0xFFDEE8E2).withValues(alpha: 0.6),
                      ),

                      // Bottom Action Strip
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.verified_outlined,
                                  size: 13,
                                  color: Color(0xFF17695D),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Terlihat oleh civitas kampus',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF5E6E6A),
                                  ),
                                ),
                              ],
                            ),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (_) =>
                                  setState(() => _isManagePressed = true),
                              onTapUp: (_) {
                                setState(() => _isManagePressed = false);
                                _navigateToDetailFromModel(myReport);
                              },
                              onTapCancel: () =>
                                  setState(() => _isManagePressed = false),
                              child: AnimatedScale(
                                scale: _isManagePressed ? 0.94 : 1.0,
                                duration: const Duration(milliseconds: 100),
                                curve: Curves.easeOutCubic,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Kelola laporan',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF17695D),
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    AnimatedSlide(
                                      offset:
                                          Offset(_isManagePressed ? 0.25 : 0.0, 0),
                                      duration: const Duration(milliseconds: 140),
                                      curve: Curves.easeOutCubic,
                                      child: const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 15,
                                        color: Color(0xFF17695D),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // 6. SECTION "Terbaru di kampus" (Feed Lengkap - Khusus Tab 'Semua')
  // ===========================================================================
  Widget _buildCampusFeedSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Seksi + Tombol Sort Interaktif (Gestalt Law of Proximity)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Terbaru di kampus',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: const Color(0xFF12312E),
              ),
            ),
            GestureDetector(
              onTapDown: (_) => setState(() => _isSortPressed = true),
              onTapUp: (_) {
                setState(() {
                  _isSortPressed = false;
                  _isSortLatest = !_isSortLatest;
                });
                AppToast.info(
                  context,
                  title: 'Urutan Feed',
                  message: _isSortLatest
                      ? 'Menampilkan laporan terbaru.'
                      : 'Menampilkan laporan terlama.',
                );
              },
              onTapCancel: () => setState(() => _isSortPressed = false),
              child: AnimatedScale(
                scale: _isSortPressed ? 0.92 : 1.0,
                duration: const Duration(milliseconds: 110),
                curve: Curves.easeOutCubic,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF17695D).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF17695D).withValues(alpha: 0.15),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedRotation(
                        turns: _isSortLatest ? 0.0 : 0.5,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        child: const Icon(
                          Icons.sort_rounded,
                          size: 15,
                          color: Color(0xFF17695D),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _isSortLatest ? 'Terbaru' : 'Terlama',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF17695D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // StreamBuilder Laporan Beranda dari Firestore
        StreamBuilder<List<ReportItemModel>>(
          stream: ReportService.getReportsStream(
            isLost: true,
            campus: _isHotspotFilterActive ? null : _selectedCampus,
          ),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: CircularProgressIndicator(color: Color(0xFF17695D)),
                ),
              );
            }

            if (snapshot.hasError) {
              return _buildFeedErrorCard();
            }

            final reports = snapshot.data ?? [];
            final feedItems = reports.where((item) {
              if (item.isOwner) return false;
              return matchesSelectedLocation(
                _currentLocation,
                campus: item.campus,
                locationName: item.location,
                campusLocationId: item.campusLocationId,
                overrideCampus: _selectedCampus,
                ignoreHotspot: LocationService.isGpsOutsideCampus,
              );
            }).toList();
            final displayedItems =
                _isSortLatest ? feedItems : feedItems.reversed.toList();

            if (displayedItems.isEmpty) {
              return _buildEmptyHomeState();
            }

            return Column(
              children: displayedItems.map((item) {
                return ItemCard(
                  title: item.title,
                  location: '${item.location} • ${item.timeAgo}',
                  timeAgo: item.timeAgo,
                  status: item.isLost ? ReportStatus.lost : ReportStatus.found,
                  imageAsset: item.imageAsset,
                  imageUrl: item.imageUrl,
                  snippet: item.description,
                  onTap: () {
                    _navigateToDetailFromModel(item);
                  },
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
