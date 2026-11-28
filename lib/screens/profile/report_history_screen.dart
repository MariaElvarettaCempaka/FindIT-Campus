
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/app_colors.dart';
import '../../core/app_dimens.dart';
import '../../models/report_item_model.dart';
import '../../services/report_service.dart';
import '../../widgets/status_chip.dart';
import '../detail/detail_screen.dart';
import '../detail/found_detail_screen.dart';

/// Halaman Riwayat Laporan Pengguna.
/// Data diambil secara realtime dari Firestore.
class ReportHistoryScreen extends StatefulWidget {
  const ReportHistoryScreen({super.key});

  @override
  State<ReportHistoryScreen> createState() => _ReportHistoryScreenState();
}

class _ReportHistoryScreenState extends State<ReportHistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool _isBackPressed = false;
  int? _pressedLostIndex;
  int? _pressedFoundIndex;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// Membuka detail laporan barang hilang.
  Future<void> _openLostDetail(
    ReportItemModel report,
    int index,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailScreen(
          report: report,
          isOwner: true,
        ),
      ),
    );

    // Data akan diperbarui otomatis oleh StreamBuilder Firestore.
  }

  /// Membuka detail laporan barang ditemukan.
  Future<void> _openFoundDetail(
    Map<String, dynamic> item,
    int index,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoundDetailScreen(
          item: item,
          isOwner: true,
        ),
      ),
    );

    // Data akan diperbarui otomatis oleh StreamBuilder Firestore.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: GestureDetector(
          onTapDown: (_) {
            setState(() => _isBackPressed = true);
          },
          onTapUp: (_) {
            setState(() => _isBackPressed = false);
            Navigator.pop(context);
          },
          onTapCancel: () {
            setState(() => _isBackPressed = false);
          },
          child: AnimatedScale(
            scale: _isBackPressed ? 0.90 : 1.0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOutCubic,
            child: const Icon(
              Icons.arrow_back_rounded,
              color: AppColors.green950,
            ),
          ),
        ),
        title: Text(
          'Riwayat Laporan',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.green950,
          ),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.teal700,
          unselectedLabelColor: AppColors.slate600,
          indicatorColor: AppColors.teal600,
          indicatorWeight: 3,
          labelStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          tabs: const [
            Tab(
              icon: Icon(Icons.search_rounded, size: 20),
              text: 'Barang Hilang',
            ),
            Tab(
              icon: Icon(Icons.inventory_2_outlined, size: 20),
              text: 'Barang Ditemukan',
            ),
          ],
        ),
      ),

      // Mengambil laporan milik pengguna dari Firestore secara realtime.
      body: StreamBuilder<List<ReportItemModel>>(
        stream: ReportService.getUserReports(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 42,
                      color: AppColors.rust800,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Gagal Memuat Riwayat Laporan',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green950,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Periksa koneksi internet atau izin akses Firestore.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: AppColors.slate700,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppColors.teal700,
              ),
            );
          }

          final allReports = snapshot.data ?? [];

          final lostReports = allReports
              .where((report) => report.isLost)
              .toList();

          final foundReports = allReports
              .where((report) => !report.isLost)
              .toList();

          return TabBarView(
            controller: _tabController,
            children: [
              _buildLostList(lostReports),
              _buildFoundList(foundReports),
            ],
          );
        },
      ),
    );
  }

  // ===========================================================================
  // TAB 1: BARANG HILANG
  // ===========================================================================

  Widget _buildLostList(List<ReportItemModel> reports) {
    if (reports.isEmpty) {
      return _buildEmptyState(
        isLostTab: true,
        title: 'Belum Ada Laporan Kehilangan',
        subtitle:
            'Kamu belum pernah membuat laporan barang hilang di kampus.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenInset,
        AppDimens.screenInset,
        AppDimens.screenInset,
        40,
      ),
      itemCount: reports.length,
      itemBuilder: (context, index) {
        final item = reports[index];
        final isCompleted = item.isCompleted;
        final isPressed = _pressedLostIndex == index;

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: GestureDetector(
            onTapDown: (_) {
              setState(() => _pressedLostIndex = index);
            },
            onTapUp: (_) {
              setState(() => _pressedLostIndex = null);
              _openLostDetail(item, index);
            },
            onTapCancel: () {
              setState(() => _pressedLostIndex = null);
            },
            child: AnimatedScale(
              scale: isPressed ? 0.98 : 1.0,
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeOutCubic,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      BorderRadius.circular(AppDimens.radius20),
                  border: Border.all(
                    color: const Color(0xFFE8EFEA),
                    width: 1.2,
                  ),
                  boxShadow: AppDimens.cardShadow,
                ),
                clipBehavior: Clip.antiAlias,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F4F2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFE8EFEA),
                                width: 1,
                              ),
                            ),
                            child: _buildReportImage(
                              imageUrl: item.imageUrl,
                              imageAsset: item.imageAsset,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const StatusChip.lost(),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.sand100,
                                      borderRadius:
                                          BorderRadius.circular(
                                        AppDimens.radius99,
                                      ),
                                    ),
                                    child: Text(
                                      item.category,
                                      style:
                                          GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.green950,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    size: 13.5,
                                    color: AppColors.teal700,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      item.location,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          GoogleFonts.plusJakartaSans(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(
                        height: 1,
                        thickness: 0.8,
                        color: Color(0xFFEEEEEE),
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 12.5,
                          color: AppColors.textPlaceholder,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          item.date,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        _buildStatusBadge(
                          isCompleted: isCompleted,
                          status: item.status,
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.slate600,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // TAB 2: BARANG DITEMUKAN
  // ===========================================================================

  Widget _buildFoundList(List<ReportItemModel> reports) {
    if (reports.isEmpty) {
      return _buildEmptyState(
        isLostTab: false,
        title: 'Belum Ada Laporan Penemuan',
        subtitle:
            'Kamu belum pernah membuat laporan barang temuan di kampus.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenInset,
        AppDimens.screenInset,
        AppDimens.screenInset,
        40,
      ),
      itemCount: reports.length,
      itemBuilder: (context, index) {
        final report = reports[index];

        // Mengubah model Firestore menjadi Map untuk FoundDetailScreen.
        final item = <String, dynamic>{
          ...report.toFoundItemMap(),
          'id': report.id,
          'userId': report.userId,
          'isLost': report.isLost,
          'status': report.status,
          'statusLabel': report.status,
          'isCompleted': report.isCompleted,
          'resolvedDate': report.resolvedDate,
          'date': report.date,
          'imageUrl': report.imageUrl,
          'imageAsset': report.imageAsset,
          'images': report.images,
          'title': report.title,
          'category': report.category,
          'location': report.location,
          'campus': report.campus,
          'description': report.description,
          'storageType': report.storageType,
          'storageLabel': report.storageLabel,
          'holderName': report.holderName,
          'holderPhone': report.holderPhone,
          'operatingHours': report.operatingHours,
          'requiredProof': report.requiredProof,
          'claimRequirement': report.claimRequirement,
          'timeSession': report.timeSession,
          'reporterName': report.reporterName,
          'reporterPhone': report.reporterPhone,
        };

        final isCompleted = report.isCompleted;
        final isPressed = _pressedFoundIndex == index;

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: GestureDetector(
            onTapDown: (_) {
              setState(() => _pressedFoundIndex = index);
            },
            onTapUp: (_) {
              setState(() => _pressedFoundIndex = null);
              _openFoundDetail(item, index);
            },
            onTapCancel: () {
              setState(() => _pressedFoundIndex = null);
            },
            child: AnimatedScale(
              scale: isPressed ? 0.98 : 1.0,
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeOutCubic,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      BorderRadius.circular(AppDimens.radius20),
                  border: Border.all(
                    color: const Color(0xFFE8EFEA),
                    width: 1.2,
                  ),
                  boxShadow: AppDimens.cardShadow,
                ),
                clipBehavior: Clip.antiAlias,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F4F2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFE8EFEA),
                                width: 1,
                              ),
                            ),
                            child: _buildReportImage(
                              imageUrl: report.imageUrl,
                              imageAsset: report.imageAsset,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const StatusChip.found(),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.sand100,
                                      borderRadius:
                                          BorderRadius.circular(
                                        AppDimens.radius99,
                                      ),
                                    ),
                                    child: Text(
                                      report.category,
                                      style:
                                          GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.green950,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                report.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.place_outlined,
                                    size: 13.5,
                                    color: AppColors.teal600,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
(report.storageLabel?.isNotEmpty == true)
    ? report.storageLabel!
    : report.location,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          GoogleFonts.plusJakartaSans(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(
                        height: 1,
                        thickness: 0.8,
                        color: Color(0xFFEEEEEE),
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 12.5,
                          color: AppColors.textPlaceholder,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          report.date,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        _buildStatusBadge(
                          isCompleted: isCompleted,
                          status: report.status,
                          isFound: true,
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.slate600,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // KOMPONEN BANTUAN
  // ===========================================================================

  Widget _buildReportImage({
    String? imageUrl,
    String? imageAsset,
  }) {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return Image.network(
        imageUrl,
        width: 84,
        height: 84,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _imagePlaceholder(),
      );
    }

    if (imageAsset != null && imageAsset.isNotEmpty) {
      return Image.asset(
        imageAsset,
        width: 84,
        height: 84,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _imagePlaceholder(),
      );
    }

    return _imagePlaceholder();
  }

  Widget _imagePlaceholder() {
    return const Center(
      child: Icon(
        Icons.inventory_2_outlined,
        color: AppColors.teal600,
        size: 32,
      ),
    );
  }

  Widget _buildStatusBadge({
    required bool isCompleted,
    required String status,
    bool isFound = false,
  }) {
    final completedColor = AppColors.teal700;
    final pendingColor =
        isFound ? const Color(0xFF856404) : AppColors.rust800;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: isCompleted
            ? AppColors.mint200
            : isFound
                ? const Color(0xFFFFF3CD)
                : AppColors.peach100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCompleted
              ? AppColors.mint300
              : isFound
                  ? const Color(0xFFFFEEBA)
                  : AppColors.peach200,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCompleted
                ? Icons.check_circle_rounded
                : Icons.pending_rounded,
            size: 11.5,
            color: isCompleted ? completedColor : pendingColor,
          ),
          const SizedBox(width: 4),
          Text(
            status,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isCompleted ? completedColor : pendingColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required bool isLostTab,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.mint300.withValues(alpha: 0.4),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isLostTab
                    ? Icons.search_rounded
                    : Icons.inventory_2_outlined,
                size: 40,
                color: AppColors.teal700,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.green950,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppColors.slate700,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
