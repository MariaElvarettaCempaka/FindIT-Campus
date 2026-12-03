import 'dart:async';
import 'package:flutter/material.dart';
import '../core/app_dimens.dart';
import '../core/app_typography.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/location_service.dart';

/// Item model lokasi kampus
class CampusLocationItem {
  final String id;
  final String name;
  final String zone;
  final String category; // 'gps', 'hotspot', 'kampus'
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final int activeReportsCount;

  const CampusLocationItem({
    required this.id,
    required this.name,
    required this.zone,
    required this.category,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    this.activeReportsCount = 0,
  });

  CampusLocationItem copyWith({
    int? activeReportsCount,
  }) {
    return CampusLocationItem(
      id: id,
      name: name,
      zone: zone,
      category: category,
      icon: icon,
      iconBg: iconBg,
      iconColor: iconColor,
      activeReportsCount: activeReportsCount ?? this.activeReportsCount,
    );
  }
}

/// Returns true if a Firestore report map should be counted for [filterIsLost].
/// Completed/resolved reports are always excluded.
bool shouldCountReportForLocation(
  Map<String, dynamic> data, {
  bool? filterIsLost,
}) {
  final status = (data['status']?.toString() ?? '').toLowerCase();
  if (status == 'resolved' ||
      status == 'selesai' ||
      status == 'ditemukan_selesai') {
    return false;
  }
  if (filterIsLost == null) return true;
  final isLost = data['isLost'] as bool? ?? data['islost'] as bool? ?? true;
  return isLost == filterIsLost;
}

/// Tampilkan Command Palette Modal (Neo-Brutalist Spotlight Style)
Future<String?> showLocationCommandPalette(
  BuildContext context, {
  required String currentLocation,
  bool? filterIsLost,
}) {
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup Command Palette',
    barrierColor: Colors.black.withValues(alpha: 0.54),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, anim1, anim2) {
      return LocationCommandPalette(
        currentLocation: currentLocation,
        filterIsLost: filterIsLost,
      );
    },
    transitionBuilder: (context, anim, secondaryAnim, child) {
      final curvedAnim = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );

      return FadeTransition(
        opacity: curvedAnim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curvedAnim),
          child: child,
        ),
      );
    },
  );
}

/// Command Palette Dialog Widget (Dioptimalkan untuk Mobile / HP)
class LocationCommandPalette extends StatefulWidget {
  final String currentLocation;
  final bool? filterIsLost;

  const LocationCommandPalette({
    super.key,
    required this.currentLocation,
    this.filterIsLost,
  });

  @override
  State<LocationCommandPalette> createState() => _LocationCommandPaletteState();
}

class _LocationCommandPaletteState extends State<LocationCommandPalette> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String _query = '';
  int? _hoveredIndex;
  bool _isLocatingGps = false;
  String? _gpsErrorMessage;
  GpsResolveStatus? _gpsErrorStatus;

  // Database Lokasi & Hotspot Kampus (default 0 laporan, disinkronkan real-time dari Firestore)
  final List<CampusLocationItem> _allLocations = const [
    CampusLocationItem(
      id: 'gps',
      name: 'Gunakan Lokasi Saat Ini (GPS)',
      zone: 'Deteksi otomatis gedung & area terdekatmu',
      category: 'gps',
      icon: Icons.my_location_rounded,
      iconBg: Color(0xFFE8F5F1),
      iconColor: Color(0xFF17695D),
      activeReportsCount: 0,
    ),
    // Hotspot Populer
    CampusLocationItem(
      id: 'perpus_pusat',
      name: 'Perpustakaan Pusat UNESA',
      zone: 'Gedung Perpustakaan, Lt. 1 & 2 • Ketintang',
      category: 'hotspot',
      icon: Icons.menu_book_rounded,
      iconBg: Color(0xFFEBF3FF),
      iconColor: Color(0xFF2563EB),
      activeReportsCount: 0,
    ),
    CampusLocationItem(
      id: 'kantin_pusat',
      name: 'Kantin Pusat & Food Court',
      zone: 'Area Pujasera & Kasir Utama • Ketintang',
      category: 'hotspot',
      icon: Icons.restaurant_rounded,
      iconBg: Color(0xFFFFF1EB),
      iconColor: Color(0xFFE0533C),
      activeReportsCount: 0,
    ),
    CampusLocationItem(
      id: 'gkb',
      name: 'Gedung Kuliah Bersama (GKB)',
      zone: 'Lantai 1-5 • Ruang Perkuliahan Mahasiswa',
      category: 'hotspot',
      icon: Icons.school_rounded,
      iconBg: Color(0xFFF0EBF8),
      iconColor: Color(0xFF7C3AED),
      activeReportsCount: 0,
    ),
    CampusLocationItem(
      id: 'gor_bima',
      name: 'GOR Bima & Lapangan Olahraga',
      zone: 'Tribun Penonton, Loker, & Lapangan',
      category: 'hotspot',
      icon: Icons.fitness_center_rounded,
      iconBg: Color(0xFFFEF9C3),
      iconColor: Color(0xFFCA8A04),
      activeReportsCount: 0,
    ),
    CampusLocationItem(
      id: 'masjid_kampus',
      name: 'Masjid Kampus Baitul Makmur',
      zone: 'Selasar Utama & Area Tempat Wudhu',
      category: 'hotspot',
      icon: Icons.mosque_rounded,
      iconBg: Color(0xFFE8F5E9),
      iconColor: Color(0xFF2E7D32),
      activeReportsCount: 0,
    ),
    CampusLocationItem(
      id: 'parkir_utama',
      name: 'Area Parkir Motor Mahasiswa',
      zone: 'Pos Satpam Barat & Parkir Terpadu',
      category: 'hotspot',
      icon: Icons.local_parking_rounded,
      iconBg: Color(0xFFF1F5F9),
      iconColor: Color(0xFF475569),
      activeReportsCount: 0,
    ),
    // Pilihan Kampus Utama
    CampusLocationItem(
      id: 'unesa_ketintang',
      name: 'UNESA Kampus Ketintang',
      zone: 'Surabaya Selatan • Kampus Utama 1',
      category: 'kampus',
      icon: Icons.apartment_rounded,
      iconBg: Color(0xFFE8F5F1),
      iconColor: Color(0xFF17695D),
      activeReportsCount: 0,
    ),
    CampusLocationItem(
      id: 'unesa_lidah_wetan',
      name: 'UNESA Kampus Lidah Wetan',
      zone: 'Surabaya Barat • Kampus Utama 2',
      category: 'kampus',
      icon: Icons.apartment_rounded,
      iconBg: Color(0xFFE8F5F1),
      iconColor: Color(0xFF17695D),
      activeReportsCount: 0,
    ),
    CampusLocationItem(
      id: 'unesa_magetan',
      name: 'UNESA Kampus Magetan',
      zone: 'Magetan, Jawa Timur • Kampus Luar Kota',
      category: 'kampus',
      icon: Icons.apartment_rounded,
      iconBg: Color(0xFFE8F5F1),
      iconColor: Color(0xFF17695D),
      activeReportsCount: 0,
    ),
    CampusLocationItem(
      id: 'ui_depok',
      name: 'Sekitar Depok, Jawa Barat',
      zone: 'Universitas Indonesia & Sekitarnya',
      category: 'kampus',
      icon: Icons.location_on_rounded,
      iconBg: Color(0xFFFFECE5),
      iconColor: Color(0xFFE0533C),
      activeReportsCount: 0,
    ),
  ];

  StreamSubscription<QuerySnapshot>? _reportsSubscription;
  Map<String, int> _dynamicCounts = {};

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() {
        _query = _searchCtrl.text.trim().toLowerCase();
      });
    });
    _subscribeToReportsCount();
  }

  void _subscribeToReportsCount() {
    try {
      _reportsSubscription = FirebaseFirestore.instance
          .collection('reports')
          .snapshots()
          .listen((snapshot) {
        final Map<String, int> counts = {};

        for (final doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          if (!shouldCountReportForLocation(
            data,
            filterIsLost: widget.filterIsLost,
          )) {
            continue;
          }

          final campus = (data['campus']?.toString() ?? '').toLowerCase();
          final locName = (data['location']?.toString() ?? '').toLowerCase();
          final locId = (data['campusLocationId']?.toString() ?? '').toLowerCase();

          // Hitung Kampus Utama
          if (campus.contains('ketintang')) {
            counts['unesa_ketintang'] = (counts['unesa_ketintang'] ?? 0) + 1;
          } else if (campus.contains('lidah')) {
            counts['unesa_lidah_wetan'] = (counts['unesa_lidah_wetan'] ?? 0) + 1;
          } else if (campus.contains('magetan')) {
            counts['unesa_magetan'] = (counts['unesa_magetan'] ?? 0) + 1;
          }

          // Hitung Hotspot Populer
          if (locId.contains('perpus') || locName.contains('perpus')) {
            counts['perpus_pusat'] = (counts['perpus_pusat'] ?? 0) + 1;
          }
          if (locId.contains('kantin') || locName.contains('kantin') || locName.contains('food court')) {
            counts['kantin_pusat'] = (counts['kantin_pusat'] ?? 0) + 1;
          }
          if (locId.contains('gkb') || locName.contains('gkb') || locName.contains('kuliah bersama')) {
            counts['gkb'] = (counts['gkb'] ?? 0) + 1;
          }
          if (locId.contains('gor') || locName.contains('gor') || locName.contains('bima')) {
            counts['gor_bima'] = (counts['gor_bima'] ?? 0) + 1;
          }
          if (locId.contains('masjid') || locName.contains('masjid') || locName.contains('baitul makmur')) {
            counts['masjid_kampus'] = (counts['masjid_kampus'] ?? 0) + 1;
          }
          if (locId.contains('parkir') || locName.contains('parkir')) {
            counts['parkir_utama'] = (counts['parkir_utama'] ?? 0) + 1;
          }
        }

        if (mounted) {
          setState(() {
            _dynamicCounts = counts;
          });
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _reportsSubscription?.cancel();
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<CampusLocationItem> get _filteredLocations {
    final list = _allLocations.map((loc) {
      final realCount = _dynamicCounts[loc.id] ?? 0;
      return loc.copyWith(activeReportsCount: realCount);
    }).toList();

    if (_query.isEmpty) return list;
    return list.where((loc) {
      return loc.name.toLowerCase().contains(_query) ||
          loc.zone.toLowerCase().contains(_query);
    }).toList();
  }

  void _selectLocation(CampusLocationItem item) async {
    if (item.category == 'gps') {
      if (_isLocatingGps) return;
      setState(() {
        _isLocatingGps = true;
        _gpsErrorMessage = null;
        _gpsErrorStatus = null;
      });
      final result = await LocationService.resolveCurrentLocation();
      if (!mounted) return;
      if (result.isSuccess) {
        Navigator.pop(context, result.resolvedLocation!.displayLabel);
      } else {
        setState(() {
          _isLocatingGps = false;
          _gpsErrorMessage =
              result.errorMessage ?? 'Lokasi GPS belum dapat dideteksi.';
          _gpsErrorStatus = result.status;
        });
      }
    } else {
      await LocationService.selectManualLocation(item.name);
      if (!mounted) return;
      Navigator.pop(context, item.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredLocations;
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedPadding(
      padding: EdgeInsets.only(
        top: topPadding + 16,
        bottom: bottomInset > 0 ? bottomInset + 16 : 24,
        left: 16,
        right: 16,
      ),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: screenWidth > 500 ? 440 : double.infinity,
            constraints: BoxConstraints(
              maxHeight: bottomInset > 0
                  ? screenHeight * 0.48
                  : screenHeight * 0.62,
            ),
            decoration: AppDimens.brutalCard(
              color: const Color(0xFFFBF8F3),
              radius: 24,
              borderWidth: 2.0,
              shadowOffset: const Offset(4, 5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. Mobile Search Header dengan tombol "Batal"
                  _buildMobileSearchHeader(),

                  // Divider Solid Neo
                  const Divider(
                    height: 1.4,
                    thickness: 1.4,
                    color: Color(0xFF12312E),
                  ),

                  // 2. Body List (Scrollable Hasil / Kategori)
                  Flexible(
                    child: filtered.isEmpty
                        ? _buildEmptySearchState()
                        : _buildLocationList(filtered),
                  ),

                  // Divider Solid Neo
                  const Divider(
                    height: 1.4,
                    thickness: 1.4,
                    color: Color(0xFF12312E),
                  ),

                  // 3. Footer Strip
                  _buildFooterHint(filtered.length),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. MOBILE APPLE SEARCH HEADER
  // Desain kapsul pencarian iOS yang menyatu, tanpa tombol desktop (ESC)
  // ===========================================================================
  Widget _buildMobileSearchHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Apple Unified Search Input Pill
          Expanded(
            child: Container(
              height: 44,
              decoration: AppDimens.brutalCard(
                color: Colors.white,
                radius: 14,
                borderWidth: 1.6,
                shadowOffset: const Offset(2, 2.5),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 10),
                  const Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: Color(0xFF17695D),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      focusNode: _focusNode,
                      autofocus: false, // Tidak langsung menutupi layar saat dibuka
                      style: AppTypography.style(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF12312E),
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        hintText: 'Cari gedung, kampus, atau area...',
                        hintStyle: AppTypography.style(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF8B9D98),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        fillColor: Colors.transparent,
                        filled: false,
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B9D98).withValues(alpha: 0.8),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Tombol "Batal" Khas iOS Mobile
          GestureDetector(
            onTap: () => Navigator.pop(context),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
              child: Text(
                'Batal',
                style: AppTypography.style(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF17695D),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 2. LIST HASIL & KATEGORI LOKASI
  // ===========================================================================
  Widget _buildLocationList(List<CampusLocationItem> items) {
    final canOpenSettings =
        _gpsErrorStatus == GpsResolveStatus.serviceDisabled ||
            _gpsErrorStatus == GpsResolveStatus.permissionDeniedForever;

    return ScrollConfiguration(
      behavior: const ScrollBehavior().copyWith(scrollbars: false),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_gpsErrorMessage != null)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 10, 14, 2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.gps_off_rounded,
                    size: 18,
                    color: Color(0xFFB45309),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _gpsErrorMessage!,
                      style: AppTypography.style(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF78350F),
                        height: 1.3,
                      ),
                    ),
                  ),
                  if (canOpenSettings) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        if (_gpsErrorStatus ==
                            GpsResolveStatus.serviceDisabled) {
                          LocationService.openLocationSettings();
                        } else {
                          LocationService.openAppSettings();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFB45309),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Pengaturan',
                          style: AppTypography.style(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              physics: const BouncingScrollPhysics(),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final isGpsActive =
                    LocationService.isRealtimeGpsEnabled.value;
                final isSelected = item.category == 'gps'
                    ? isGpsActive
                    : (!isGpsActive &&
                        (widget.currentLocation.contains(item.name) ||
                            item.name.contains(widget.currentLocation)));
                final isHovered = _hoveredIndex == index;

          // Header Kategori jika query kosong
          Widget? sectionHeader;
          if (_query.isEmpty) {
            if (index == 0) {
              sectionHeader = _buildSectionTitle('LOKASI SAAT INI');
            } else if (index == 1) {
              sectionHeader = _buildSectionTitle('HOTSPOT POPULER KAMPUS');
            } else if (index == 7) {
              sectionHeader = _buildSectionTitle('PILIHAN KAMPUS UTAMA');
            }
          } else if (index == 0) {
            sectionHeader =
                _buildSectionTitle('HASIL PENCARIAN (${items.length})');
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ?sectionHeader,
              GestureDetector(
                onTapDown: (_) => setState(() => _hoveredIndex = index),
                onTapUp: (_) {
                  setState(() => _hoveredIndex = null);
                  _selectLocation(item);
                },
                onTapCancel: () => setState(() => _hoveredIndex = null),
                behavior: HitTestBehavior.opaque,
                child: AnimatedScale(
                  scale: isHovered ? 0.985 : 1.0,
                  duration: const Duration(milliseconds: 100),
                  curve: Curves.easeOutCubic,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: AppDimens.brutalCard(
                      color: isSelected
                          ? const Color(0xFFEAF5F1)
                          : (isHovered
                              ? const Color(0xFFF5F1E8)
                              : Colors.white),
                      radius: 14,
                      borderWidth: isSelected ? 1.8 : 1.5,
                      shadowOffset: isSelected
                          ? const Offset(2.5, 3)
                          : const Offset(2, 2.5),
                    ),
                    child: Row(
                      children: [
                        // Ikon Kategori
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: item.iconBg,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Icon(
                              item.icon,
                              color: item.iconColor,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Nama & Zona
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.style(
                                  fontSize: 13.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: const Color(0xFF12312E),
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.category == 'gps' && _isLocatingGps
                                    ? 'Mendeteksi koordinat GPS secara real-time...'
                                    : (item.category == 'gps' &&
                                            LocationService
                                                .isRealtimeGpsEnabled.value &&
                                            LocationService
                                                    .lastResolvedLocation.value !=
                                                null
                                        ? 'Real-time aktif • ${LocationService.lastResolvedLocation.value!.displayLabel}'
                                        : item.zone),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.style(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: item.category == 'gps' && _isLocatingGps
                                      ? const Color(0xFF17695D)
                                      : const Color(0xFF5E6E6A),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Badge Indikator Aktif / Loading GPS / Checkmark
                        if (item.category == 'gps' && _isLocatingGps)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Color(0xFF17695D),
                              ),
                            ),
                          )
                        else if (isSelected)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Color(0xFF17695D),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                          )
                        else if (item.activeReportsCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF5F1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF12312E),
                                width: 1.2,
                              ),
                            ),
                            child: Text(
                              '${item.activeReportsCount} ${widget.filterIsLost == true ? 'hilang' : (widget.filterIsLost == false ? 'temuan' : 'laporan')}',
                              style: AppTypography.style(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF17695D),
                              ),
                            ),
                          )
                        else
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 17,
                            color: Color(0xFFB0BFBA),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              ],
            );
          },
        ),
      ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Text(
        title,
        style: AppTypography.style(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: const Color(0xFF8B9D98),
        ),
      ),
    );
  }

  Widget _buildEmptySearchState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off_rounded,
              color: Color(0xFF64748B),
              size: 24,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Lokasi tidak ditemukan',
            style: AppTypography.style(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF12312E),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Coba ketik nama gedung, fakultas, atau area kampus lainnya.',
            textAlign: TextAlign.center,
            style: AppTypography.style(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF5E6E6A),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. MOBILE APPLE FOOTER STRIP
  // ===========================================================================
  Widget _buildFooterHint(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFFF5F1E8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(
                Icons.touch_app_outlined,
                size: 13,
                color: Color(0xFF7A8E88),
              ),
              const SizedBox(width: 5),
              Text(
                'Pilih lokasi untuk memfilter laporan',
                style: AppTypography.style(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF7A8E88),
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
            decoration: BoxDecoration(
              color: const Color(0xFF12312E).withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$count area',
              style: AppTypography.style(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF5E6E6A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
