import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../core/app_dimens.dart';
import '../../core/app_typography.dart';
import '../../services/category_service.dart';
import '../../services/sound_service.dart';
import '../../widgets/app_toast_stack.dart';

/// Panel Admin & Superadmin Kampus (Neo-Brutalist 2-Tier RBAC):
/// - Admin & Superadmin: Kelola Lokasi (`campus_locations`), Kategori (`categories`), & Moderasi Laporan (`reports`).
/// - Khusus Superadmin: Kelola Akses Admin & Tetapkan/Undang Superadmin (`users.role` & `users.peran`).
class AdminLocationsScreen extends StatefulWidget {
  final bool isSuperAdmin;

  const AdminLocationsScreen({
    super.key,
    required this.isSuperAdmin,
  });

  @override
  State<AdminLocationsScreen> createState() => _AdminLocationsScreenState();
}

class _AdminLocationsScreenState extends State<AdminLocationsScreen> {
  int _activeTab = 0; // 0: Lokasi, 1: Kategori, 2: Moderasi, 3: Akses (Superadmin)

  final _nameCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _adminEmailCtrl = TextEditingController();

  String _selectedCampus = 'Ketintang';
  bool _isSavingLocation = false;
  bool _isSavingCategory = false;
  bool _isUpdatingRole = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _areaCtrl.dispose();
    _categoryCtrl.dispose();
    _adminEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _addLocation() async {
    final name = _nameCtrl.text.trim();
    final area = _areaCtrl.text.trim();
    if (name.length < 3 || area.length < 2) {
      AppToast.error(
        context,
        title: 'Data Belum Lengkap',
        message: 'Isi nama lokasi dan area/gedung terlebih dahulu.',
      );
      return;
    }

    SoundService.playClick();
    setState(() => _isSavingLocation = true);
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');

    try {
      await FirebaseFirestore.instance
          .collection('campus_locations')
          .doc(slug)
          .set({
        'id': slug,
        'name': name,
        'area': area,
        'campus': _selectedCampus,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      _nameCtrl.clear();
      _areaCtrl.clear();
      AppToast.success(
        context,
        title: 'Lokasi Ditambahkan',
        message: '"$name" ($_selectedCampus) berhasil disimpan.',
      );
    } catch (e) {
      if (mounted) {
        AppToast.error(
          context,
          title: 'Gagal Menyimpan',
          message: 'Pastikan rules Firestore sudah aktif: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingLocation = false);
    }
  }

  Future<void> _deleteLocation(String docId, String name) async {
    SoundService.playClick();
    try {
      await FirebaseFirestore.instance
          .collection('campus_locations')
          .doc(docId)
          .delete();
      if (mounted) {
        AppToast.info(
          context,
          title: 'Lokasi Dihapus',
          message: '"$name" dihapus dari daftar online.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, title: 'Gagal Menghapus', message: '$e');
      }
    }
  }

  Future<void> _addCategory() async {
    final label = normalizeCategoryLabel(_categoryCtrl.text);
    if (label.length < 2) {
      AppToast.error(
        context,
        title: 'Nama Kategori Terlalu Pendek',
        message: 'Minimal 2 karakter.',
      );
      return;
    }
    SoundService.playClick();
    setState(() => _isSavingCategory = true);
    try {
      await CategoryService.incrementCategory(label);
      if (!mounted) return;
      _categoryCtrl.clear();
      AppToast.success(
        context,
        title: 'Kategori Ditambahkan',
        message: '"$label" kini tersedia di rekomendasi form.',
      );
    } catch (e) {
      if (mounted) {
        AppToast.error(context, title: 'Gagal Menambah', message: '$e');
      }
    } finally {
      if (mounted) setState(() => _isSavingCategory = false);
    }
  }

  Future<void> _deleteCategory(String slug, String label) async {
    SoundService.playClick();
    try {
      await FirebaseFirestore.instance
          .collection('categories')
          .doc(slug)
          .delete();
      if (mounted) {
        AppToast.info(
          context,
          title: 'Kategori Dihapus',
          message: '"$label" dihapus dari daftar online.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, title: 'Gagal Menghapus', message: '$e');
      }
    }
  }

  Future<void> _markReportDone(String reportId, String title) async {
    SoundService.playClick();
    try {
      await FirebaseFirestore.instance
          .collection('reports')
          .doc(reportId)
          .update({'status': 'Selesai'});
      if (mounted) {
        AppToast.success(
          context,
          title: 'Laporan Diselesaikan',
          message: '"$title" ditandai Selesai oleh admin.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, title: 'Gagal Memperbarui', message: '$e');
      }
    }
  }

  Future<void> _deleteReport(String reportId, String title) async {
    SoundService.playClick();
    try {
      await FirebaseFirestore.instance
          .collection('reports')
          .doc(reportId)
          .delete();
      if (mounted) {
        AppToast.info(
          context,
          title: 'Laporan Dihapus',
          message: '"$title" dihapus oleh admin.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, title: 'Gagal Menghapus', message: '$e');
      }
    }
  }

  Future<void> _setUserRole(String targetRole) async {
    final email = _adminEmailCtrl.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      AppToast.error(
        context,
        title: 'Email Tidak Valid',
        message: 'Masukkan email akun yang terdaftar.',
      );
      return;
    }

    SoundService.playClick();
    setState(() => _isUpdatingRole = true);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();

      if (snap.docs.isEmpty) {
        if (mounted) {
          AppToast.error(
            context,
            title: 'Akun Tidak Ditemukan',
            message: 'Tidak ada user dengan email $email.',
          );
        }
        return;
      }

      final doc = snap.docs.first;
      await doc.reference.update({
        'role': targetRole,
        'peran': targetRole == 'mahasiswa' ? 'Mahasiswa' : targetRole,
      });

      if (!mounted) return;
      _adminEmailCtrl.clear();
      final label = targetRole == 'superadmin'
          ? 'Superadmin'
          : (targetRole == 'admin' ? 'Admin' : 'Mahasiswa');
      AppToast.success(
        context,
        title: 'Role Diperbarui',
        message: '$email sekarang memiliki role $label.',
      );
    } catch (e) {
      if (mounted) {
        AppToast.error(context, title: 'Gagal Mengubah Role', message: '$e');
      }
    } finally {
      if (mounted) setState(() => _isUpdatingRole = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      'Lokasi',
      'Kategori',
      'Moderasi',
      if (widget.isSuperAdmin) 'Akses',
    ];
    final safeTab = _activeTab.clamp(0, tabs.length - 1);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F1E8),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      SoundService.playClick();
                      Navigator.pop(context);
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF12312E),
                          width: 1.8,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xFF12312E),
                            offset: Offset(2, 3),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: Color(0xFF12312E),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Panel Admin Kampus',
                          style: AppTypography.style(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF12312E),
                          ),
                        ),
                        Text(
                          widget.isSuperAdmin
                              ? 'Role: Superadmin'
                              : 'Role: Admin Kampus',
                          style: AppTypography.style(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF17695D),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Tab Pills
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(0, 2, 6, 6),
                child: Row(
                  children: List.generate(tabs.length, (idx) {
                    final selected = safeTab == idx;
                    return Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GestureDetector(
                        onTap: () {
                          SoundService.playClick();
                          setState(() => _activeTab = idx);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF17695D)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: const Color(0xFF12312E),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF12312E),
                                offset: selected
                                    ? const Offset(2, 2.5)
                                    : const Offset(1.5, 2),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          child: Text(
                            tabs[idx],
                            style: AppTypography.style(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF12312E),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 16),

              if (safeTab == 0) _buildLocationsTab(),
              if (safeTab == 1) _buildCategoriesTab(),
              if (safeTab == 2) _buildModerationTab(),
              if (safeTab == 3 && widget.isSuperAdmin) _buildAccessTab(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tambah Lokasi Kampus',
          style: AppTypography.style(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppDimens.brutalCard(
            color: Colors.white,
            radius: 20,
            borderWidth: 1.9,
            shadowOffset: const Offset(3, 4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildField(
                controller: _nameCtrl,
                hint: 'Nama lokasi (misal: Gedung A10 FBS)',
                icon: Icons.place_outlined,
              ),
              const SizedBox(height: 10),
              _buildField(
                controller: _areaCtrl,
                hint: 'Area / Lantai (misal: Lantai 1 & Selasar)',
                icon: Icons.layers_outlined,
              ),
              const SizedBox(height: 12),
              Row(
                children: ['Ketintang', 'Lidah Wetan', 'Magetan'].map((campus) {
                  final selected = _selectedCampus == campus;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () {
                        SoundService.playClick();
                        setState(() => _selectedCampus = campus);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF17695D)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: const Color(0xFF12312E),
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          campus,
                          style: AppTypography.style(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Colors.white
                                : const Color(0xFF12312E),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              GestureDetector(
                onTap: _isSavingLocation ? null : _addLocation,
                child: Container(
                  width: double.infinity,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: AppDimens.brutalCard(
                    color: const Color(0xFF17695D),
                    radius: 14,
                    borderWidth: 1.8,
                    shadowOffset: const Offset(2.5, 3),
                  ),
                  child: _isSavingLocation
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Simpan Lokasi',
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
        ),
        const SizedBox(height: 20),
        Text(
          'Lokasi Online (Firestore)',
          style: AppTypography.style(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('campus_locations')
              .snapshots(),
          builder: (context, snapshot) {
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return _emptyBox(
                  'Belum ada lokasi tambahan di Firestore. Tambahkan lokasi baru di atas.');
            }
            return Column(
              children: docs.map((doc) {
                final data = doc.data();
                final name = (data['name'] ?? doc.id).toString();
                final area = (data['area'] ?? '').toString();
                final campus = (data['campus'] ?? '').toString();
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: AppDimens.brutalCard(
                    color: Colors.white,
                    radius: 16,
                    borderWidth: 1.6,
                    shadowOffset: const Offset(2, 3),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppTypography.style(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF12312E),
                              ),
                            ),
                            Text(
                              '$area • UNESA $campus',
                              style: AppTypography.style(
                                fontSize: 11.5,
                                color: const Color(0xFF5E6E6A),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _deleteLocation(doc.id, name),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFFC8431F),
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildCategoriesTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tambah Kategori / Tag',
          style: AppTypography.style(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppDimens.brutalCard(
            color: Colors.white,
            radius: 20,
            borderWidth: 1.9,
            shadowOffset: const Offset(3, 4),
          ),
          child: Column(
            children: [
              _buildField(
                controller: _categoryCtrl,
                hint: 'Nama kategori (otomatis Title Case)',
                icon: Icons.sell_outlined,
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _isSavingCategory ? null : _addCategory,
                child: Container(
                  width: double.infinity,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: AppDimens.brutalCard(
                    color: const Color(0xFF17695D),
                    radius: 14,
                    borderWidth: 1.8,
                    shadowOffset: const Offset(2.5, 3),
                  ),
                  child: _isSavingCategory
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Simpan Kategori',
                          style: AppTypography.style(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Kategori Online (Firestore)',
          style: AppTypography.style(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<List<CategoryItem>>(
          stream: CategoryService.getCategoriesStream(),
          builder: (context, snapshot) {
            final items = snapshot.data ?? [];
            if (items.isEmpty) {
              return _emptyBox('Belum ada kategori di Firestore.');
            }
            return Column(
              children: items.map((item) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: AppDimens.brutalCard(
                    color: Colors.white,
                    radius: 16,
                    borderWidth: 1.6,
                    shadowOffset: const Offset(2, 3),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${item.label}  (${item.count} laporan)',
                          style: AppTypography.style(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF12312E),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _deleteCategory(item.slug, item.label),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFFC8431F),
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildModerationTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Moderasi Laporan Aktif',
          style: AppTypography.style(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('reports')
              .limit(30)
              .snapshots(),
          builder: (context, snapshot) {
            final docs = (snapshot.data?.docs ?? []).where((d) {
              final s = (d.data()['status'] ?? '').toString().toLowerCase();
              return s != 'selesai' && s != 'resolved';
            }).toList();
            if (docs.isEmpty) {
              return _emptyBox('Tidak ada laporan aktif yang perlu dimoderasi.');
            }
            return Column(
              children: docs.map((doc) {
                final data = doc.data();
                final title = (data['title'] ?? 'Tanpa Judul').toString();
                final location = (data['location'] ?? '-').toString();
                final reporter = (data['reporterName'] ?? 'User').toString();
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: AppDimens.brutalCard(
                    color: Colors.white,
                    radius: 16,
                    borderWidth: 1.6,
                    shadowOffset: const Offset(2, 3),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.style(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$reporter • $location',
                        style: AppTypography.style(
                          fontSize: 12,
                          color: const Color(0xFF5E6E6A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _markReportDone(doc.id, title),
                              child: Container(
                                height: 38,
                                alignment: Alignment.center,
                                decoration: AppDimens.brutalCard(
                                  color: const Color(0xFFEAF5F1),
                                  radius: 12,
                                  borderWidth: 1.4,
                                  shadowOffset: const Offset(1.5, 2),
                                ),
                                child: Text(
                                  'Tandai Selesai',
                                  style: AppTypography.style(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF17695D),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _deleteReport(doc.id, title),
                              child: Container(
                                height: 38,
                                alignment: Alignment.center,
                                decoration: AppDimens.brutalCard(
                                  color: const Color(0xFFFEE2E2),
                                  radius: 12,
                                  borderWidth: 1.4,
                                  shadowOffset: const Offset(1.5, 2),
                                ),
                                child: Text(
                                  'Hapus Spam',
                                  style: AppTypography.style(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFC8431F),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAccessTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kelola Akses Admin & Superadmin',
          style: AppTypography.style(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppDimens.brutalCard(
            color: Colors.white,
            radius: 20,
            borderWidth: 1.9,
            shadowOffset: const Offset(3, 4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildField(
                controller: _adminEmailCtrl,
                hint: 'Email akun yang akan diatur aksesnya',
                icon: Icons.admin_panel_settings_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap:
                          _isUpdatingRole ? null : () => _setUserRole('admin'),
                      child: Container(
                        height: 42,
                        alignment: Alignment.center,
                        decoration: AppDimens.brutalCard(
                          color: const Color(0xFF17695D),
                          radius: 12,
                          borderWidth: 1.6,
                          shadowOffset: const Offset(2, 2.5),
                        ),
                        child: Text(
                          'Jadikan Admin',
                          style: AppTypography.style(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: _isUpdatingRole
                          ? null
                          : () => _setUserRole('mahasiswa'),
                      child: Container(
                        height: 42,
                        alignment: Alignment.center,
                        decoration: AppDimens.brutalCard(
                          color: Colors.white,
                          radius: 12,
                          borderWidth: 1.6,
                          shadowOffset: const Offset(2, 2.5),
                        ),
                        child: Text(
                          'Cabut Akses',
                          style: AppTypography.style(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFC8431F),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap:
                    _isUpdatingRole ? null : () => _setUserRole('superadmin'),
                child: Container(
                  width: double.infinity,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: AppDimens.brutalCard(
                    color: const Color(0xFFEAF5F1),
                    radius: 12,
                    borderWidth: 1.6,
                    shadowOffset: const Offset(2, 2.5),
                  ),
                  child: Text(
                    'Undang / Jadikan Superadmin',
                    style: AppTypography.style(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF12312E),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Daftar Admin & Superadmin Aktif',
          style: AppTypography.style(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF12312E),
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .where('role', whereIn: ['admin', 'superadmin']).snapshots(),
          builder: (context, snapshot) {
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return _emptyBox('Belum ada akun admin terdaftar.');
            }
            return Column(
              children: docs.map((doc) {
                final data = doc.data();
                final name = (data['nama'] ?? 'User').toString();
                final email = (data['email'] ?? '-').toString();
                final role = (data['role'] ?? 'admin').toString();
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: AppDimens.brutalCard(
                    color: Colors.white,
                    radius: 16,
                    borderWidth: 1.6,
                    shadowOffset: const Offset(2, 3),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppTypography.style(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF12312E),
                              ),
                            ),
                            Text(
                              email,
                              style: AppTypography.style(
                                fontSize: 11.5,
                                color: const Color(0xFF5E6E6A),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: role == 'superadmin'
                              ? const Color(0xFF17695D)
                              : const Color(0xFFEAF5F1),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: const Color(0xFF12312E),
                            width: 1.2,
                          ),
                        ),
                        child: Text(
                          role.toUpperCase(),
                          style: AppTypography.style(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: role == 'superadmin'
                                ? Colors.white
                                : const Color(0xFF12312E),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _emptyBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppDimens.brutalCard(
        color: Colors.white,
        radius: 16,
        borderWidth: 1.6,
        shadowOffset: const Offset(2, 3),
      ),
      child: Text(
        text,
        style: AppTypography.style(
          fontSize: 12.5,
          color: const Color(0xFF5E6E6A),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: AppDimens.brutalCard(
        color: const Color(0xFFFBF8F3),
        radius: 14,
        borderWidth: 1.6,
        shadowOffset: const Offset(2, 2.5),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: AppTypography.style(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF12312E),
        ),
        decoration: InputDecoration(
          filled: false,
          fillColor: Colors.transparent,
          isDense: true,
          hintText: hint,
          hintStyle: AppTypography.style(
            fontSize: 12.5,
            color: const Color(0xFF5E6E6A),
          ),
          prefixIcon: Icon(icon, size: 18, color: const Color(0xFF17695D)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}
