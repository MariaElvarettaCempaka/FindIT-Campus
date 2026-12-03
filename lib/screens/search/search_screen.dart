import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../core/app_dimens.dart';
import '../../core/app_typography.dart';
import '../../core/smooth_page_route.dart';
import '../../widgets/apple_confirm_dialog.dart';
import '../../widgets/floating_bottom_nav.dart';
import '../../widgets/item_card.dart';
import '../../widgets/status_chip.dart';
import '../found/found_screen.dart';
import '../profile/profile_screen.dart';
import '../post/post_report_screen.dart';
import '../detail/detail_screen.dart';
import '../../models/report_item_model.dart';
import '../../services/report_service.dart';

/// Normalizes and prepends a query into a user's recent search list,
/// deduplicating case-insensitively and capping at [maxItems].
List<String> mergeRecentSearchQuery(
  List<String> existing,
  String newQuery, {
  int maxItems = 8,
}) {
  final trimmed = newQuery.trim();
  if (trimmed.isEmpty) return List<String>.from(existing);
  final lower = trimmed.toLowerCase();
  final filtered = existing
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty && e.toLowerCase() != lower)
      .toList();
  return [trimmed, ...filtered].take(maxItems).toList();
}

/// Halaman Pencarian Interaktif (Figma Node 181:2536, 181:2559, & 181:2664).
/// Menggabungkan 3 state visual dinamis:
/// 1. Search / Typing: Saran pencarian & riwayat chip pencarian terakhir
/// 2. Search / Results: Daftar kartu hasil pencarian dengan counter hasil
/// 3. Search / Empty: Tampilan ramah ketika kata kunci tidak ditemukan
class SearchScreen extends StatefulWidget {
  final String? initialQuery;

  const SearchScreen({super.key, this.initialQuery});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();
  int _currentNavIndex = 1; // Tab 'Hilang' / Search
  bool _isBackPressed = false;

  // State pencarian live Firestore
  List<ReportItemModel> _searchResults = [];
  bool _isSearching = false;
  Timer? _debounceTimer;
  List<String> _recentSearches = [];
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _recentSearchesSub;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery ?? '');
    _searchController.addListener(_onSearchChanged);
    _listenRecentSearches();
    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      final q = widget.initialQuery!.trim();
      _performSearch(q);
      _saveSearchQuery(q);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _recentSearchesSub?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _listenRecentSearches() {
    final uid = ReportService.currentUserId;
    if (uid == null) return;
    _recentSearchesSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      final raw = snap.data()?['recentSearches'];
      final parsed = raw is List
          ? raw
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .take(8)
              .toList()
          : <String>[];
      setState(() => _recentSearches = parsed);
    });
  }

  Future<void> _saveSearchQuery(String rawQuery) async {
    final uid = ReportService.currentUserId;
    final trimmed = rawQuery.trim();
    if (uid == null || trimmed.length < 2) return;
    final updated = mergeRecentSearchQuery(_recentSearches, trimmed);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({'recentSearches': updated}, SetOptions(merge: true));
    } catch (_) {
      // Abaikan error jaringan agar pencarian tetap responsif
    }
  }

  Future<void> _removeRecentSearch(String tag) async {
    final uid = ReportService.currentUserId;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'recentSearches': FieldValue.arrayRemove([tag]),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _clearRecentSearches() async {
    final uid = ReportService.currentUserId;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'recentSearches': <String>[],
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  void _onSearchChanged() {
    final q = _searchController.text.trim();
    _debounceTimer?.cancel();
    if (q.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() {
      _isSearching = true;
    });
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      _performSearch(q);
    });
  }

  Future<void> _performSearch(String query) async {
    if (!mounted) return;
    setState(() => _isSearching = true);
    try {
      final results = await ReportService.searchReports(query);
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _searchResults = [];
          _isSearching = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim();
    final isQueryEmpty = query.isEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F1E8),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),

                // Top Header: Tombol Back + Input Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: _buildSearchHeader(),
                ),

                const SizedBox(height: 16),

                // Body Content berdasarkan State (Typing, Loading, Results, atau Empty)
                Expanded(
                  child: ScrollConfiguration(
                    behavior:
                        const ScrollBehavior().copyWith(scrollbars: false),
                    child: RepaintBoundary(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isQueryEmpty)
                              _buildTypingState()
                            else if (_isSearching)
                              _buildLoadingState()
                            else if (_searchResults.isNotEmpty)
                              _buildResultsState(_searchResults, query)
                            else
                              _buildEmptyState(query),

                            // Spacer bawah agar konten tidak tertutup bottom navbar
                            const SizedBox(height: 120),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Floating Capsule Bottom Navigation Bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingBottomNav(
              currentIndex: _currentNavIndex,
              onTabSelected: (index) {
                if (index == 0) {
                  Navigator.popUntil(context, (route) => route.isFirst);
                } else if (index == 2) {
                  Navigator.pushReplacement(
                    context,
                    SmoothPageRoute(
                      child: const FoundScreen(),
                      isTabSwitch: true,
                    ),
                  );
                } else if (index == 3) {
                  Navigator.push(
                    context,
                    SmoothPageRoute(
                      child: const ProfileScreen(),
                      isTabSwitch: true,
                    ),
                  ).then((_) {
                    if (mounted) {
                      setState(() => _currentNavIndex = 1);
                    }
                  });
                } else {
                  setState(() => _currentNavIndex = index);
                }
              },
              onPostTap: () async {
                if (!await requireLoginForReport(context)) return;
                if (!context.mounted) return;
                Navigator.push<Map<String, dynamic>>(
                  context,
                  SmoothPageRoute(
                    child: const PostReportScreen(initialType: ReportType.lost),
                  ),
                ).then((newReport) {
                  if (newReport != null && mounted) {
                    final query = _searchController.text.trim();
                    if (query.isNotEmpty) {
                      _performSearch(query);
                    }
                  }
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 1. SEARCH HEADER (Back Button + Search Bar)
  // ===========================================================================
  Widget _buildSearchHeader() {
    final isFocused = _searchFocusNode.hasFocus;

    return Row(
      children: [
        // Tombol Kembali Lingkaran
        GestureDetector(
          onTapDown: (_) => setState(() => _isBackPressed = true),
          onTapUp: (_) {
            setState(() => _isBackPressed = false);
            Navigator.pop(context, 0);
          },
          onTapCancel: () => setState(() => _isBackPressed = false),
          child: AnimatedScale(
            scale: _isBackPressed ? 0.90 : 1.0,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOutCubic,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF12312E),
                  width: 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF12312E),
                    offset: _isBackPressed
                        ? const Offset(1, 1)
                        : const Offset(2, 3),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: Color(0xFF12312E),
                  size: 26,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Search Bar Input
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            height: 48,
            decoration: AppDimens.brutalCard(
              color: Colors.white,
              radius: 99,
              borderWidth: isFocused ? 2.0 : 1.8,
              shadowOffset:
                  isFocused ? const Offset(3, 4) : const Offset(2, 3),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  color: isFocused
                      ? const Color(0xFF17695D)
                      : const Color(0xFF5E6E6A),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (val) => _saveSearchQuery(val),
                    textAlignVertical: TextAlignVertical.center,
                    style: AppTypography.style(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF12312E),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Cari barang yang hilang...',
                      hintStyle: AppTypography.style(
                        color: const Color(0xFF5E6E6A),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      isCollapsed: true,
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchController.clear();
                    },
                    child: const Icon(
                      Icons.cancel_rounded,
                      size: 18,
                      color: Color(0xFF8A9A96),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 2. STATE 1: TYPING / SUGGESTIONS & RECENT (Live Firestore)
  // ===========================================================================
  Widget _buildTypingState() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Saran pencarian Label
        Text(
          'Saran pencarian',
          style: AppTypography.style(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 10),

        // Suggestions Box (Live laporan kehilangan aktif di Firestore)
        StreamBuilder<List<ReportItemModel>>(
          stream: ReportService.getReportsStream(isLost: true),
          builder: (context, snapshot) {
            final seen = <String>{};
            final suggestions = <String>[];
            for (final item in snapshot.data ?? const <ReportItemModel>[]) {
              final title = item.title.trim();
              if (title.isEmpty) continue;
              if (seen.add(title.toLowerCase())) {
                suggestions.add(title);
                if (suggestions.length >= 4) break;
              }
            }

            if (suggestions.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: AppDimens.brutalCard(
                  color: Colors.white,
                  radius: 20,
                  borderWidth: 1.9,
                  shadowOffset: const Offset(3, 4),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.manage_search_rounded,
                      size: 18,
                      color: Color(0xFF5E6E6A),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Ketik nama barang, lokasi, atau kategori untuk mulai mencari.',
                        style: AppTypography.style(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF5E6E6A),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            return Container(
              decoration: AppDimens.brutalCard(
                color: Colors.white,
                radius: 20,
                borderWidth: 1.9,
                shadowOffset: const Offset(3, 4),
              ),
              child: Column(
                children: List.generate(suggestions.length, (index) {
                  final suggestion = suggestions[index];
                  final isLast = index == suggestions.length - 1;

                  return Column(
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            _searchController.text = suggestion;
                            _searchFocusNode.unfocus();
                            _saveSearchQuery(suggestion);
                          },
                          borderRadius: BorderRadius.vertical(
                            top: index == 0
                                ? const Radius.circular(18)
                                : Radius.zero,
                            bottom: isLast
                                ? const Radius.circular(18)
                                : Radius.zero,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.search_rounded,
                                  size: 16,
                                  color: Color(0xFF5E6E6A),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    suggestion,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.style(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFF12312E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (!isLast)
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: Color(0xFFEFECE6),
                          indent: 16,
                          endIndent: 16,
                        ),
                    ],
                  );
                }),
              ),
            );
          },
        ),

        if (_recentSearches.isNotEmpty) ...[
          const SizedBox(height: 24),

          // Pencarian terakhir Label + Hapus semua
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pencarian terakhir',
                style: AppTypography.style(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF12312E),
                ),
              ),
              GestureDetector(
                onTap: _clearRecentSearches,
                child: Text(
                  'Hapus semua',
                  style: AppTypography.style(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF17695D),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Chips Pencarian Terakhir
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _recentSearches.map((tag) {
              return Container(
                decoration: AppDimens.brutalCard(
                  color: Colors.white,
                  radius: 99,
                  borderWidth: 1.6,
                  shadowOffset: const Offset(2, 2.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        _searchController.text = tag;
                        _searchFocusNode.unfocus();
                        _saveSearchQuery(tag);
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                        child: Text(
                          tag,
                          style: AppTypography.style(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF12312E),
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _removeRecentSearch(tag),
                      behavior: HitTestBehavior.opaque,
                      child: const Padding(
                        padding: EdgeInsets.fromLTRB(2, 8, 12, 8),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: Color(0xFF5E6E6A),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildLoadingState() {
    return const Padding(
      padding: EdgeInsets.only(top: 80),
      child: Center(
        child: CircularProgressIndicator(
          color: Color(0xFF17695D),
          strokeWidth: 2.5,
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. STATE 2: HASIL PENCARIAN (Figma Node 181:2559)
  // ===========================================================================
  Widget _buildResultsState(List<ReportItemModel> results, String query) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Counter Hasil
        Text(
          '${results.length} hasil ditemukan untuk "$query"',
          style: AppTypography.style(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF5E6E6A),
          ),
        ),
        const SizedBox(height: 14),

        // List Hasil Pencarian
        ...results.map((item) {
          final isLost = item.isLost;
          return ItemCard(
            title: item.title,
            location: '${item.location} • ${item.timeAgo}',
            timeAgo: item.timeAgo,
            status: item.isLost ? ReportStatus.lost : ReportStatus.found,
            imageUrl: item.imageUrl,
            imageAsset: item.imageAsset,
            snippet: item.description,
            onTap: () {
              if (item.id.isNotEmpty) {
                ReportService.incrementViewCount(item.id);
              }
              if (isLost) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DetailScreen(report: item),
                  ),
                );
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const FoundScreen(),
                  ),
                );
              }
            },
          );
        }),
      ],
    );
  }

  // ===========================================================================
  // 4. STATE 3: KOSONG / TIDAK DITEMUKAN (Figma Node 181:2664)
  // ===========================================================================
  Widget _buildEmptyState(String query) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 120),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.search_off_rounded,
              size: 54,
              color: Color(0xFF8A9A96),
            ),
            const SizedBox(height: 16),
            Text(
              'Tidak ditemukan',
              style: AppTypography.style(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF12312E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tidak ada laporan yang cocok dengan kata kunci.\nCoba periksa ejaan atau gunakan kata kunci lain.',
              textAlign: TextAlign.center,
              style: AppTypography.style(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF5E6E6A),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: () {
                Navigator.popUntil(context, (route) => route.isFirst);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                decoration: AppDimens.brutalCard(
                  color: const Color(0xFFEFE9DF),
                  radius: 99,
                  borderWidth: 1.8,
                  shadowOffset: const Offset(2, 3),
                ),
                child: Text(
                  'Kembali ke Beranda',
                  style: AppTypography.style(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF12312E),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
