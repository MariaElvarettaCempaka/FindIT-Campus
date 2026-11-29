import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/report_item_model.dart';
import 'auth_service.dart';

/// Service layer untuk mengelola operasi Firestore pada koleksi `reports`.
/// Mencakup Feed Publik & Pencarian (Orang 2), Buat Laporan (Orang 3),
/// serta Riwayat, Edit, Ubah Status, dan Hapus Laporan (Orang 4).
class ReportService {
  static CollectionReference get _reportsCollection =>
      FirebaseFirestore.instance.collection('reports');

  /// Mendapatkan UID user yang sedang login saat ini dengan aman
  static String? get currentUserId {
    try {
      if (Firebase.apps.isNotEmpty) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null && uid.isNotEmpty) return uid;
      }
    } catch (_) {}
    return AuthService.instance.currentUid;
  }

  /// Memastikan laporan dimiliki oleh pengguna yang sedang login.
  static Future<(DocumentReference, Map<String, dynamic>)> _getOwnedReport(
    String reportId,
  ) async {
    if (reportId.trim().isEmpty) {
      throw Exception('ID laporan tidak valid.');
    }

    final uid = currentUserId;
    if (uid == null || uid.isEmpty) {
      throw Exception('Silakan masuk terlebih dahulu.');
    }

    final reference = _reportsCollection.doc(reportId);
    final snapshot = await reference.get();

    if (!snapshot.exists) {
      throw Exception('Laporan tidak ditemukan.');
    }

    final data = (snapshot.data() as Map<String, dynamic>?) ?? {};
    final ownerId = (data['userId'] ?? data['User id'] ?? data['user_id'])?.toString() ?? '';

    if (ownerId != uid) {
      throw Exception('Kamu tidak memiliki akses untuk mengubah laporan ini.');
    }

    return (reference, data);
  }

  /// Stream realtime untuk feed laporan publik.
  /// [isLost] : true untuk Beranda (Barang Hilang), false untuk Ditemukan.
  /// [campus] : Filter opsional ('Ketintang' atau 'Lidah Wetan').
  /// [category] : Filter opsional ('Dompet', 'Kunci', dll. Abaikan jika 'Semua').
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

    if (campus != null && campus.isNotEmpty && !campus.toLowerCase().contains('semua')) {
      query = query.where('campus', isEqualTo: campus);
    }

    if (category != null && category.isNotEmpty && category.toLowerCase() != 'semua') {
      query = query.where('category', isEqualTo: category);
    }

    // Mengambil snapshot dan mengonversi ke List<ReportItemModel>
    return query.snapshots().map((snapshot) {
      final reports = snapshot.docs.map((doc) {
        return ReportItemModel.fromFirestore(
          doc,
          currentUserId: currentUserId,
        );
      }).toList();

      // Client-side sorting safety net: urutkan dari yang terbaru berdasarkan createdAt atau date
      reports.sort((a, b) {
        if (a.createdAt != null && b.createdAt != null) {
          return b.createdAt!.compareTo(a.createdAt!);
        }
        return b.id.compareTo(a.id);
      });

      return reports;
    });
  }

  /// Stream laporan milik pengguna yang sedang login ("Laporan Kamu" di Beranda)
  static Stream<List<ReportItemModel>> getUserReports([String? targetUserId]) {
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

  /// Pencarian laporan berdasarkan kata kunci teks (judul atau deskripsi)
  static Future<List<ReportItemModel>> searchReports(String keyword) async {
    final cleanQuery = keyword.trim().toLowerCase();
    if (cleanQuery.isEmpty) return [];

    try {
      // 1. Coba pencarian prefix pada field `titleLower`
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
      // Fallback ke client-side search jika index belum siap
    }

    // 2. Fallback query luas: ambil laporan terbaru lalu filter di memori
    try {
      final fallbackSnapshot = await _reportsCollection
          .limit(60)
          .get();

      return fallbackSnapshot.docs
          .map((doc) => ReportItemModel.fromFirestore(doc, currentUserId: currentUserId))
          .where((item) {
            final titleMatch = item.title.toLowerCase().contains(cleanQuery);
            final descMatch = item.description.toLowerCase().contains(cleanQuery);
            final locMatch = item.location.toLowerCase().contains(cleanQuery);
            final catMatch = item.category.toLowerCase().contains(cleanQuery);
            return titleMatch || descMatch || locMatch || catMatch;
          })
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Menambahkan jumlah views saat laporan dibuka/ditekan
  static Future<void> incrementViewCount(String reportId) async {
    if (reportId.isEmpty) return;
    try {
      await _reportsCollection.doc(reportId).update({
        'viewsCount': FieldValue.increment(1),
        'Viewscount': FieldValue.increment(1),
      });
    } catch (_) {
      // Ignore error jika dokumen offline / permissions terbatas
    }
  }

  /// Menambahkan jumlah respon saat tombol hubungi WhatsApp dikonfirmasi
  static Future<void> incrementResponseCount(String reportId) async {
    if (reportId.isEmpty) return;
    try {
      await _reportsCollection.doc(reportId).update({
        'responsesCount': FieldValue.increment(1),
        'Responsescount': FieldValue.increment(1),
      });
    } catch (_) {}
  }

  /// Mendapatkan detail satu laporan berdasarkan ID
  static Future<ReportItemModel?> getReportById(String reportId) async {
    try {
      final doc = await _reportsCollection.doc(reportId).get();
      if (!doc.exists) return null;
      return ReportItemModel.fromFirestore(doc, currentUserId: currentUserId);
    } catch (_) {
      return null;
    }
  }

  /// Menyimpan perubahan data laporan ke Firestore (Modul Orang 4 - Ayu)
  static Future<void> updateReport(
    String reportId,
    Map<String, dynamic> updates,
  ) async {
    final (reference, _) = await _getOwnedReport(reportId);

    final safeUpdates = Map<String, dynamic>.from(updates)
      ..remove('id')
      ..remove('userId')
      ..remove('User id')
      ..remove('createdAt')
      ..remove('CreatedAt');

    if (safeUpdates.isEmpty) return;

    // Sinkronkan dual-case & titleLower agar filter/search tetap konsisten
    if (safeUpdates.containsKey('title')) {
      final title = safeUpdates['title']?.toString().trim() ?? '';
      safeUpdates['Title'] = title;
      safeUpdates['titleLower'] = title.toLowerCase();
      safeUpdates['Titlelower'] = title.toLowerCase();
    }
    if (safeUpdates.containsKey('category')) {
      safeUpdates['Category'] = safeUpdates['category'];
    }
    if (safeUpdates.containsKey('location')) {
      safeUpdates['Location'] = safeUpdates['location'];
    }
    if (safeUpdates.containsKey('campus')) {
      safeUpdates['Campus'] = safeUpdates['campus'];
    }
    if (safeUpdates.containsKey('description')) {
      safeUpdates['Description'] = safeUpdates['description'];
    }
    if (safeUpdates.containsKey('reporterPhone')) {
      safeUpdates['Reportphone'] = safeUpdates['reporterPhone'];
    }
    if (safeUpdates.containsKey('storageType')) {
      safeUpdates['Storagetype'] = safeUpdates['storageType'];
    }
    if (safeUpdates.containsKey('storageLabel')) {
      safeUpdates['Storagelabel'] = safeUpdates['storageLabel'];
    }
    if (safeUpdates.containsKey('timeSession')) {
      safeUpdates['Timesession'] = safeUpdates['timeSession'];
    }
    if (safeUpdates.containsKey('requiredProof')) {
      safeUpdates['Requiredproof'] = safeUpdates['requiredProof'];
    }
    if (safeUpdates.containsKey('claimRequirement')) {
      safeUpdates['ClaimRequirement'] = safeUpdates['claimRequirement'];
    }

    safeUpdates['updatedAt'] = FieldValue.serverTimestamp();
    safeUpdates['Updatedat'] = FieldValue.serverTimestamp();

    await reference.update(safeUpdates);
  }

  /// Mengubah status laporan menjadi 'Selesai' atau 'Dalam Proses' (Modul Orang 4 - Ayu)
  static Future<void> updateReportStatus(
    String reportId,
    String status,
  ) async {
    final (reference, data) = await _getOwnedReport(reportId);
    final normalizedStatus = status.trim();

    if (normalizedStatus != 'Selesai' && normalizedStatus != 'Dalam Proses') {
      throw Exception('Status laporan tidak valid.');
    }

    final prevStatus = (data['status'] ?? data['Status'] ?? 'Dalam Proses')
        .toString()
        .toLowerCase();
    final wasCompleted = prevStatus == 'selesai' || prevStatus == 'resolved';
    final willComplete = normalizedStatus == 'Selesai';

    await reference.update({
      'status': normalizedStatus,
      'Status': normalizedStatus,
      'resolvedDate': willComplete ? Timestamp.now() : FieldValue.delete(),
      'ResolvedDate': willComplete ? Timestamp.now() : FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
      'Updatedat': FieldValue.serverTimestamp(),
    });

    final uid = currentUserId;
    if (uid != null && uid.isNotEmpty && wasCompleted != willComplete) {
      try {
        final activeDelta = willComplete ? -1 : 1;
        final doneDelta = willComplete ? 1 : -1;
        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'laporanAktif': FieldValue.increment(activeDelta),
          'Laporanaktif': FieldValue.increment(activeDelta),
          'laporanSelesai': FieldValue.increment(doneDelta),
          'Laporanselesai': FieldValue.increment(doneDelta),
          'updatedAt': FieldValue.serverTimestamp(),
          'Updated_at': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  /// Menghapus laporan dari Firestore dan menyesuaikan statistik pengguna (Modul Orang 4 - Ayu)
  static Future<void> deleteReport(String reportId) async {
    final (reference, data) = await _getOwnedReport(reportId);
    final prevStatus = (data['status'] ?? data['Status'] ?? 'Dalam Proses')
        .toString()
        .toLowerCase();
    final wasCompleted = prevStatus == 'selesai' || prevStatus == 'resolved';

    await reference.delete();

    final uid = currentUserId;
    if (uid != null && uid.isNotEmpty) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(uid).update({
          'totalPostingan': FieldValue.increment(-1),
          'Totalpostingan': FieldValue.increment(-1),
          if (wasCompleted) ...{
            'laporanSelesai': FieldValue.increment(-1),
            'Laporanselesai': FieldValue.increment(-1),
          } else ...{
            'laporanAktif': FieldValue.increment(-1),
            'Laporanaktif': FieldValue.increment(-1),
          },
          'updatedAt': FieldValue.serverTimestamp(),
          'Updated_at': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  /// Membuat dan menyimpan dokumen laporan baru ke Cloud Firestore (Modul Orang 3 - Faiq)
  static Future<String> createReport(Map<String, dynamic> reportData) async {
    final docRef = await _reportsCollection.add({
      ...reportData,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'CreatedAt': FieldValue.serverTimestamp(),
      'Updatedat': FieldValue.serverTimestamp(),
    });

    // Perbarui statistik laporan pada koleksi users jika userId tersedia
    final userId = reportData['userId']?.toString() ?? reportData['User id']?.toString();
    if (userId != null && userId.isNotEmpty && !userId.startsWith('guest_')) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(userId).update({
          'totalPostingan': FieldValue.increment(1),
          'laporanAktif': FieldValue.increment(1),
          'Totalpostingan': FieldValue.increment(1),
          'Laporanaktif': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
          'Updated_at': FieldValue.serverTimestamp(),
        });
      } catch (_) {
        // Toleransi jika dokumen user belum terdaftar
      }
    }

    return docRef.id;
  }
}
