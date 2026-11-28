import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/report_item_model.dart';

/// Service layer untuk mengelola operasi Firestore pada koleksi `reports`.
/// Modul Orang 2: Feed Publik (Beranda & Ditemukan), Pencarian, dan Statistik.
class ReportService {
  static final CollectionReference _reportsCollection =
      FirebaseFirestore.instance.collection('reports');

  /// Mendapatkan UID user yang sedang login saat ini.
  static String? get currentUserId => FirebaseAuth.instance.currentUser?.uid;

  /// Memastikan laporan dimiliki oleh pengguna yang sedang login.
  static Future<DocumentReference> _getOwnedReportReference(
    String reportId,
  ) async {
    if (reportId.trim().isEmpty) {
      throw Exception('ID laporan tidak valid.');
    }

    final uid = currentUserId;
    if (uid == null || uid.isEmpty) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    final reference = _reportsCollection.doc(reportId);
    final snapshot = await reference.get();

    if (!snapshot.exists) {
      throw Exception('Laporan tidak ditemukan.');
    }

    final data = snapshot.data() as Map<String, dynamic>;

    if (data['userId']?.toString() != uid) {
      throw Exception('Kamu tidak memiliki akses untuk mengubah laporan ini.');
    }

    return reference;
  }

  /// Stream realtime untuk feed laporan publik.
  static Stream<List<ReportItemModel>> getReportsStream({
    required bool isLost,
    String? campus,
    String? category,
    bool onlyActive = true,
  }) {
    Query query = _reportsCollection.where('isLost', isEqualTo: isLost);

    if (onlyActive) {
      query = query.where('status', isEqualTo: 'Dalam Proses');
    }

    if (campus != null &&
        campus.isNotEmpty &&
        !campus.toLowerCase().contains('semua')) {
      query = query.where('campus', isEqualTo: campus);
    }

    if (category != null &&
        category.isNotEmpty &&
        category.toLowerCase() != 'semua') {
      query = query.where('category', isEqualTo: category);
    }

    return query.snapshots().map((snapshot) {
      final reports = snapshot.docs.map((doc) {
        return ReportItemModel.fromFirestore(
          doc,
          currentUserId: currentUserId,
        );
      }).toList();

      reports.sort((a, b) {
        if (a.createdAt != null && b.createdAt != null) {
          return b.createdAt!.compareTo(a.createdAt!);
        }
        return b.id.compareTo(a.id);
      });

      return reports;
    });
  }

  /// Stream realtime semua laporan milik pengguna.
  static Stream<List<ReportItemModel>> getUserReports([
    String? targetUserId,
  ]) {
    final uid = targetUserId ?? currentUserId;

    if (uid == null || uid.isEmpty) {
      return Stream.value([]);
    }

    return _reportsCollection
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final reports = snapshot.docs.map((doc) {
        return ReportItemModel.fromFirestore(
          doc,
          currentUserId: uid,
        );
      }).toList();

      reports.sort((a, b) {
        if (a.createdAt != null && b.createdAt != null) {
          return b.createdAt!.compareTo(a.createdAt!);
        }
        return b.id.compareTo(a.id);
      });

      return reports;
    });
  }

  /// Menyimpan perubahan data laporan ke Firestore.
  static Future<void> updateReport(
    String reportId,
    Map<String, dynamic> updates,
  ) async {
    final reference = await _getOwnedReportReference(reportId);

    // Field penting ini tidak boleh diubah melalui proses edit laporan.
    final safeUpdates = Map<String, dynamic>.from(updates)
      ..remove('id')
      ..remove('userId')
      ..remove('createdAt');

    if (safeUpdates.isEmpty) return;

    safeUpdates['updatedAt'] = FieldValue.serverTimestamp();

    await reference.update(safeUpdates);
  }

  /// Mengubah status laporan menjadi Selesai atau Dalam Proses.
  static Future<void> updateReportStatus(
    String reportId,
    String status,
  ) async {
    final reference = await _getOwnedReportReference(reportId);

    final normalizedStatus = status.trim();

    if (normalizedStatus != 'Selesai' &&
        normalizedStatus != 'Dalam Proses') {
      throw Exception('Status laporan tidak valid.');
    }

    await reference.update({
      'status': normalizedStatus,
      'resolvedDate': normalizedStatus == 'Selesai'
          ? Timestamp.now()
          : FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Menghapus laporan dari Firestore.
  static Future<void> deleteReport(String reportId) async {
    final reference = await _getOwnedReportReference(reportId);
    await reference.delete();
  }

  /// Pencarian laporan berdasarkan kata kunci.
  static Future<List<ReportItemModel>> searchReports(
    String keyword,
  ) async {
    final cleanQuery = keyword.trim().toLowerCase();
    if (cleanQuery.isEmpty) return [];

    try {
      final querySnapshot = await _reportsCollection
          .where('titleLower', isGreaterThanOrEqualTo: cleanQuery)
          .where('titleLower', isLessThanOrEqualTo: '$cleanQuery\uf8ff')
          .limit(30)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        return querySnapshot.docs.map((doc) {
          return ReportItemModel.fromFirestore(
            doc,
            currentUserId: currentUserId,
          );
        }).toList();
      }
    } catch (_) {
      // Fallback jika pencarian prefix gagal.
    }

    try {
      final fallbackSnapshot = await _reportsCollection.limit(60).get();

      return fallbackSnapshot.docs
          .map(
            (doc) => ReportItemModel.fromFirestore(
              doc,
              currentUserId: currentUserId,
            ),
          )
          .where((item) {
        final titleMatch =
            item.title.toLowerCase().contains(cleanQuery);
        final descMatch =
            item.description.toLowerCase().contains(cleanQuery);
        final locMatch =
            item.location.toLowerCase().contains(cleanQuery);
        final catMatch =
            item.category.toLowerCase().contains(cleanQuery);

        return titleMatch || descMatch || locMatch || catMatch;
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// Menambahkan jumlah views saat laporan dibuka.
  static Future<void> incrementViewCount(String reportId) async {
    if (reportId.isEmpty) return;

    try {
      await _reportsCollection.doc(reportId).update({
        'viewsCount': FieldValue.increment(1),
      });
    } catch (_) {
      // Mengabaikan error jika dokumen offline atau izin terbatas.
    }
  }

  /// Mendapatkan detail satu laporan berdasarkan ID.
  static Future<ReportItemModel?> getReportById(
    String reportId,
  ) async {
    try {
      final doc = await _reportsCollection.doc(reportId).get();

      if (!doc.exists) return null;

      return ReportItemModel.fromFirestore(
        doc,
        currentUserId: currentUserId,
      );
    } catch (_) {
      return null;
    }
  }
}
