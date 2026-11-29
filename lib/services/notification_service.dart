import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/report_item_model.dart';
import '../widgets/status_chip.dart';
import 'report_service.dart';

/// Kategori notifikasi FindIT Campus.
enum AppNotificationCategory {
  myReport,
  campusFinding,
  campusBroadcast,
}

/// Model notifikasi real-time untuk popup Command Palette & NotificationScreen.
class AppNotificationItem {
  final String id;
  final String title;
  final String sender;
  final String message;
  final String targetItemTitle;
  final String targetLocation;
  final String targetCategory;
  final ReportStatus targetStatus;
  final String? imageUrl;
  final String? imageAsset;
  final AppNotificationCategory category;
  final String timeAgo;
  final String timeSection;
  final DateTime createdAt;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final ReportItemModel? report;
  bool isRead;

  AppNotificationItem({
    required this.id,
    required this.title,
    required this.sender,
    required this.message,
    required this.targetItemTitle,
    required this.targetLocation,
    required this.targetCategory,
    required this.targetStatus,
    required this.category,
    required this.timeAgo,
    required this.timeSection,
    required this.createdAt,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.imageUrl,
    this.imageAsset,
    this.report,
    this.isRead = false,
  });

  bool get isCampusInfo =>
      category == AppNotificationCategory.campusFinding ||
      category == AppNotificationCategory.campusBroadcast;
}

/// Service notifikasi real-time berbasis stream Firestore (`reports` & `notification_reads`).
class NotificationService {
  NotificationService._();

  static CollectionReference<Map<String, dynamic>> get _readsCollection =>
      FirebaseFirestore.instance.collection('notification_reads');

  static bool get _canUseFirestore {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Mengelompokkan tanggal menjadi `'HARI INI'`, `'KEMARIN'`, atau `'PEKAN LALU'`.
  static String resolveTimeSection(DateTime createdAt, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final todayStart = DateTime(current.year, current.month, current.day);
    final itemDayStart =
        DateTime(createdAt.year, createdAt.month, createdAt.day);
    final diffDays = todayStart.difference(itemDayStart).inDays;

    if (diffDays <= 0) return 'HARI INI';
    if (diffDays == 1) return 'KEMARIN';
    return 'PEKAN LALU';
  }

  /// Memformat waktu relatif ringkas berbahasa Indonesia.
  static String formatTimeAgo(DateTime createdAt, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(createdAt);

    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';

    final todayStart = DateTime(current.year, current.month, current.day);
    final itemDayStart =
        DateTime(createdAt.year, createdAt.month, createdAt.day);
    final dayDiff = todayStart.difference(itemDayStart).inDays;

    if (dayDiff == 1) {
      final hh = createdAt.hour.toString().padLeft(2, '0');
      final mm = createdAt.minute.toString().padLeft(2, '0');
      return 'Kemarin, $hh.$mm';
    }
    return '$dayDiff hari lalu';
  }

  /// Menyusun daftar notifikasi asli dari laporan milik user & laporan temuan kampus.
  static List<AppNotificationItem> buildNotificationsFromReports({
    required List<ReportItemModel> userReports,
    required List<ReportItemModel> campusFoundReports,
    required Set<String> readIds,
    Set<String> dismissedIds = const <String>{},
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final items = <AppNotificationItem>[];

    for (final r in userReports) {
      final dt = r.createdAt ?? current;
      final status = r.isLost ? ReportStatus.lost : ReportStatus.found;

      if (r.isCompleted) {
        final id = 'my_done_${r.id}';
        if (!dismissedIds.contains(id)) {
          items.add(
            AppNotificationItem(
              id: id,
              title: 'Laporan Ditandai Selesai',
              sender: 'Sistem FindIT Kampus',
              message: r.isLost
                  ? 'Laporan kehilangan "${r.title}" kamu telah diselesaikan dan diarsipkan.'
                  : 'Laporan temuan "${r.title}" telah berhasil ditandai selesai diserahkan.',
              targetItemTitle: r.title,
              targetLocation: r.location,
              targetCategory: r.category,
              targetStatus: status,
              imageUrl: r.imageUrl,
              imageAsset: r.imageAsset,
              category: AppNotificationCategory.myReport,
              timeAgo: formatTimeAgo(dt, now: current),
              timeSection: resolveTimeSection(dt, now: current),
              createdAt: dt,
              icon: Icons.task_alt_rounded,
              iconColor: const Color(0xFF16A34A),
              iconBg: const Color(0xFF16A34A).withValues(alpha: 0.12),
              report: r,
              isRead: readIds.contains(id),
            ),
          );
        }
      } else {
        final activeId = 'my_active_${r.id}';
        if (!dismissedIds.contains(activeId)) {
          items.add(
            AppNotificationItem(
              id: activeId,
              title: 'Laporan Berhasil Dipublikasikan',
              sender: 'Sistem FindIT Kampus',
              message: r.isLost
                  ? 'Laporan kehilangan "${r.title}" kamu sudah tayang di feed civitas kampus.'
                  : 'Laporan temuan "${r.title}" kamu sudah tayang di katalog kampus.',
              targetItemTitle: r.title,
              targetLocation: r.location,
              targetCategory: r.category,
              targetStatus: status,
              imageUrl: r.imageUrl,
              imageAsset: r.imageAsset,
              category: AppNotificationCategory.myReport,
              timeAgo: formatTimeAgo(dt, now: current),
              timeSection: resolveTimeSection(dt, now: current),
              createdAt: dt,
              icon: Icons.check_circle_rounded,
              iconColor: const Color(0xFF17695D),
              iconBg: const Color(0xFF17695D).withValues(alpha: 0.12),
              report: r,
              isRead: readIds.contains(activeId),
            ),
          );
        }

        final activeDays = current.difference(dt).inDays;
        if (activeDays >= 2) {
          final reminderId = 'my_reminder_${r.id}';
          if (!dismissedIds.contains(reminderId)) {
            items.add(
              AppNotificationItem(
                id: reminderId,
                title: 'Pengingat Masa Aktif Laporan',
                sender: 'Sistem FindIT Kampus',
                message:
                    'Laporan "${r.title}" sudah aktif $activeDays hari. Sudahkah barangmu kembali? Ketuk untuk memperbarui status.',
                targetItemTitle: r.title,
                targetLocation: r.location,
                targetCategory: r.category,
                targetStatus: status,
                imageUrl: r.imageUrl,
                imageAsset: r.imageAsset,
                category: AppNotificationCategory.myReport,
                timeAgo: formatTimeAgo(dt, now: current),
                timeSection: resolveTimeSection(dt, now: current),
                createdAt: dt.add(const Duration(seconds: 1)),
                icon: Icons.access_time_filled_rounded,
                iconColor: const Color(0xFFD97706),
                iconBg: const Color(0xFFD97706).withValues(alpha: 0.12),
                report: r,
                isRead: readIds.contains(reminderId),
              ),
            );
          }
        }
      }
    }

    final publicFound = campusFoundReports
        .where((r) => !r.isLost && !r.isCompleted && !r.isOwner)
        .take(15);

    for (final r in publicFound) {
      final dt = r.createdAt ?? current;
      final isOfficialSpot =
          r.storageType == 'satpam' || r.storageType == 'official';

      if (isOfficialSpot) {
        final id = 'campus_spot_${r.id}';
        if (dismissedIds.contains(id)) continue;
        final spotTitle = r.storageType == 'satpam'
            ? 'Pengumuman Pos Satpam'
            : 'Info Layanan Kampus';
        final spotSender =
            '${r.storageLabel ?? (r.storageType == 'satpam' ? 'Pos Satpam' : 'Layanan Kampus')} • ${r.campus}';

        items.add(
          AppNotificationItem(
            id: id,
            title: spotTitle,
            sender: spotSender,
            message:
                'Ditemukan "${r.title}" di ${r.location}. Diamankan di ${r.storageLabel ?? r.campus}.',
            targetItemTitle: r.title,
            targetLocation: r.location,
            targetCategory: r.category,
            targetStatus: ReportStatus.found,
            imageUrl: r.imageUrl,
            imageAsset: r.imageAsset,
            category: AppNotificationCategory.campusBroadcast,
            timeAgo: formatTimeAgo(dt, now: current),
            timeSection: resolveTimeSection(dt, now: current),
            createdAt: dt,
            icon: Icons.campaign_rounded,
            iconColor: AppColors.coral500,
            iconBg: AppColors.coral500.withValues(alpha: 0.12),
            report: r,
            isRead: readIds.contains(id),
          ),
        );
      } else {
        final id = 'campus_found_${r.id}';
        if (dismissedIds.contains(id)) continue;
        items.add(
          AppNotificationItem(
            id: id,
            title: 'Barang Temuan Baru di Sekitarmu',
            sender: '${r.location} • ${r.campus}',
            message:
                'Mahasiswa melaporkan penemuan "${r.title}" di ${r.location}. Ketuk untuk memeriksa detail.',
            targetItemTitle: r.title,
            targetLocation: r.location,
            targetCategory: r.category,
            targetStatus: ReportStatus.found,
            imageUrl: r.imageUrl,
            imageAsset: r.imageAsset,
            category: AppNotificationCategory.campusFinding,
            timeAgo: formatTimeAgo(dt, now: current),
            timeSection: resolveTimeSection(dt, now: current),
            createdAt: dt,
            icon: Icons.inventory_2_rounded,
            iconColor: const Color(0xFF2563EB),
            iconBg: const Color(0xFF2563EB).withValues(alpha: 0.10),
            report: r,
            isRead: readIds.contains(id),
          ),
        );
      }
    }

    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  /// Stream real-time seluruh notifikasi terhubung dengan Firestore (`reports` & `notification_reads`).
  static Stream<List<AppNotificationItem>> getNotificationsStream({
    String? campus,
  }) {
    late final StreamController<List<AppNotificationItem>> controller;
    StreamSubscription<List<ReportItemModel>>? userSub;
    StreamSubscription<List<ReportItemModel>>? foundSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? readsSub;

    List<ReportItemModel> latestUserReports = const [];
    List<ReportItemModel> latestCampusFound = const [];
    Set<String> readIds = <String>{};
    Set<String> dismissedIds = <String>{};

    void emitCombined() {
      if (controller.isClosed) return;
      controller.add(
        buildNotificationsFromReports(
          userReports: latestUserReports,
          campusFoundReports: latestCampusFound,
          readIds: readIds,
          dismissedIds: dismissedIds,
        ),
      );
    }

    controller = StreamController<List<AppNotificationItem>>.broadcast(
      onListen: () {
        if (!_canUseFirestore) {
          controller.add(const []);
          return;
        }

        userSub = ReportService.getUserReports().listen(
          (reports) {
            latestUserReports = reports;
            emitCombined();
          },
          onError: (_) => emitCombined(),
        );

        foundSub = ReportService.getReportsStream(
          isLost: false,
          campus: campus,
        ).listen(
          (reports) {
            latestCampusFound = reports;
            emitCombined();
          },
          onError: (_) => emitCombined(),
        );

        final uid = ReportService.currentUserId;
        if (uid != null && uid.isNotEmpty) {
          readsSub = _readsCollection
              .where('userId', isEqualTo: uid)
              .snapshots()
              .listen(
            (snapshot) {
              final nextRead = <String>{};
              final nextDismissed = <String>{};
              for (final doc in snapshot.docs) {
                final data = doc.data();
                final notifId =
                    (data['notificationId']?.toString().trim().isNotEmpty ??
                            false)
                        ? data['notificationId'].toString().trim()
                        : doc.id;
                if (data['isRead'] != false) {
                  nextRead.add(notifId);
                }
                if (data['isDismissed'] == true) {
                  nextDismissed.add(notifId);
                }
              }
              readIds = nextRead;
              dismissedIds = nextDismissed;
              emitCombined();
            },
            onError: (_) => emitCombined(),
          );
        }
      },
      onCancel: () async {
        await userSub?.cancel();
        await foundSub?.cancel();
        await readsSub?.cancel();
      },
    );

    return controller.stream;
  }

  /// Stream real-time jumlah notifikasi yang belum dibaca.
  static Stream<int> getUnreadCountStream({String? campus}) {
    return getNotificationsStream(campus: campus)
        .map((items) => items.where((n) => !n.isRead).length);
  }

  static Future<void> _writeReadRecord(
    AppNotificationItem item, {
    bool? isDismissed,
  }) async {
    final uid = ReportService.currentUserId;
    if (!_canUseFirestore || uid == null || uid.isEmpty) return;

    final docId = '${uid}_${item.id}';
    final payload = <String, dynamic>{
      'userId': uid,
      'reportId': item.report?.id ?? item.id,
      'notificationId': item.id,
      'isRead': true,
      'isDismissed': ?isDismissed,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await _readsCollection.doc(docId).set(payload, SetOptions(merge: true));
    } catch (e) {
      debugPrint('NotificationService._writeReadRecord error: $e');
    }
  }

  /// Menandai satu notifikasi sudah dibaca di koleksi `notification_reads`.
  static Future<void> markAsRead(AppNotificationItem item) async {
    await _writeReadRecord(item);
  }

  /// Menandai banyak notifikasi sudah dibaca secara permanen di `notification_reads`.
  static Future<void> markAllAsRead(List<AppNotificationItem> items) async {
    if (items.isEmpty) return;
    final uid = ReportService.currentUserId;
    if (!_canUseFirestore || uid == null || uid.isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();
    for (final item in items) {
      final docId = '${uid}_${item.id}';
      batch.set(
        _readsCollection.doc(docId),
        {
          'userId': uid,
          'reportId': item.report?.id ?? item.id,
          'notificationId': item.id,
          'isRead': true,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }
    try {
      await batch.commit();
    } catch (e) {
      debugPrint('NotificationService.markAllAsRead error: $e');
    }
  }

  /// Menyembunyikan notifikasi untuk akun aktif via `notification_reads`.
  static Future<void> dismissNotification(AppNotificationItem item) async {
    await _writeReadRecord(item, isDismissed: true);
  }

  /// Mengembalikan notifikasi yang baru saja dihapus (aksi Urungkan).
  static Future<void> restoreNotification(AppNotificationItem item) async {
    await _writeReadRecord(item, isDismissed: false);
  }
}
