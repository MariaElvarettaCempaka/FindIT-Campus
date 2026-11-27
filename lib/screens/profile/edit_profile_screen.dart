import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/auth_service.dart';
import '../../services/cloudinary_service.dart';
import '../../widgets/app_toast_stack.dart';
import 'widgets/profile_updated_dialog.dart';

/// Screen 10: Edit Profil (Figma node 181:2263)
/// Terhubung dengan Cloud Firestore, Firebase Auth, dan Cloudinary (Modul Orang 1):
/// - Memperbarui Nama lengkap, Status kampus, Program Studi / Unit kerja adaptif, Nomor WhatsApp
/// - Unggah Foto Profil ke Cloudinary (Format PNG/JPG, Maksimal 2 MB)
/// - Dialog Re-Autentikasi Aman untuk Ubah Alamat Email
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _nicknameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _prodiController;

  String _selectedRole = 'Mahasiswa';
  String? _photoUrl;
  bool _isLoading = false;
  bool _isUploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.currentUser;
    _nameController = TextEditingController(text: user?.nama ?? '');
    final initialNickname = user?.namaPanggilan.trim().isNotEmpty == true
        ? user!.namaPanggilan.trim()
        : (user != null && user.nama.trim().isNotEmpty
            ? UserModel.extractDefaultNickname(user.nama)
            : '');
    _nicknameController = TextEditingController(text: initialNickname);

    // Normalisasi nomor WhatsApp
    final rawPhone = user?.whatsapp ?? '';
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    final cleanPhone = digits.startsWith('62')
        ? digits.substring(2)
        : (digits.startsWith('0') ? digits.substring(1) : digits);
    _phoneController = TextEditingController(text: cleanPhone);

    _selectedRole = user?.peran ?? 'Mahasiswa';
    _prodiController = TextEditingController(
      text: user?.prodi.isNotEmpty == true ? user!.prodi : 'Sistem Informasi 2024',
    );
    _photoUrl = user?.photoUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    _phoneController.dispose();
    _prodiController.dispose();
    super.dispose();
  }

  // Label adaptif sesuai status kampus
  String get _prodiLabel {
    switch (_selectedRole) {
      case 'Dosen':
        return 'Jurusan / Departemen / Fakultas';
      case 'Staf':
        return 'Unit Kerja / Bagian';
      case 'Mahasiswa':
      default:
        return 'Program Studi & Angkatan';
    }
  }

  // Hint text adaptif sesuai status kampus
  String get _prodiHint {
    switch (_selectedRole) {
      case 'Dosen':
        return 'Contoh: Jurusan Teknik Informatika - FT';
      case 'Staf':
        return 'Contoh: BAAK / Subbag Tata Usaha';
      case 'Mahasiswa':
      default:
        return 'Contoh: S1 Sistem Informasi 2024';
    }
  }

  IconData get _prodiIcon {
    switch (_selectedRole) {
      case 'Dosen':
        return Icons.menu_book_rounded;
      case 'Staf':
        return Icons.business_center_outlined;
      case 'Mahasiswa':
      default:
        return Icons.school_outlined;
    }
  }

  // Bottom Sheet Pilihan Unggah Foto Profil
  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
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
                  'Foto Profil',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF12312E),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Format PNG atau JPG. Ukuran file maksimal 2 MB.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: const Color(0xFF5B6E6B),
                  ),
                ),
                const SizedBox(height: 18),
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5F1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF1F7A6D)),
                  ),
                  title: Text(
                    'Ambil dari Kamera',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF12312E),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadPhoto(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5F1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: Color(0xFF1F7A6D)),
                  ),
                  title: Text(
                    'Pilih dari Galeri',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF12312E),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadPhoto(ImageSource.gallery);
                  },
                ),
                if (_photoUrl != null && _photoUrl!.isNotEmpty)
                  ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFECE8),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFC8431F)),
                    ),
                    title: Text(
                      'Hapus Foto Profil',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFC8431F),
                      ),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      setState(() {
                        _photoUrl = '';
                      });
                      final user = AuthService.instance.currentUser;
                      if (user != null) {
                        await AuthService.instance.updateProfile(
                          nama: _nameController.text.trim().isNotEmpty
                              ? _nameController.text.trim()
                              : user.nama,
                          namaPanggilan: _nicknameController.text.trim().isNotEmpty
                              ? _nicknameController.text.trim()
                              : user.namaPanggilan,
                          whatsapp: _phoneController.text.trim().isNotEmpty
                              ? _phoneController.text.trim()
                              : user.whatsapp,
                          peran: _selectedRole,
                          prodi: _prodiController.text.trim(),
                          photoUrl: '',
                        );
                      }
                      if (!mounted) return;
                      AppToast.info(
                        context,
                        title: 'Foto Dihapus',
                        message: 'Foto profil dikembalikan ke inisial nama.',
                      );
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  // Proses Memilih & Mengunggah Foto via Cloudinary
  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );

      if (picked == null) return;

      // Validasi ekstensi
      final ext = picked.name.split('.').last.toLowerCase();
      if (!CloudinaryService.allowedExtensions.contains(ext)) {
        if (!mounted) return;
        AppToast.warning(
          context,
          title: 'Format Tidak Sesuai',
          message: 'Format foto harus berupa PNG, JPG, atau JPEG.',
        );
        return;
      }

      // Validasi ukuran
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > CloudinaryService.maxFileSizeInBytes) {
        if (!mounted) return;
        AppToast.warning(
          context,
          title: 'Ukuran Terlalu Besar',
          message: 'Ukuran foto maksimal 2 MB.',
        );
        return;
      }

      setState(() {
        _isUploadingPhoto = true;
      });

      // Upload ke Cloudinary unsigned (dengan auto kompresi cerdas q_auto, f_auto, crop face)
      final uploadedUrl = await CloudinaryService.uploadImage(
        file: picked,
        folder: 'findit_profiles',
      );

      if (!mounted) return;
      setState(() {
        _photoUrl = uploadedUrl;
      });

      // Simpan langsung ke Firestore & AuthService secara otomatis
      final user = AuthService.instance.currentUser;
      if (user != null) {
        await AuthService.instance.updateProfile(
          nama: _nameController.text.trim().isNotEmpty
              ? _nameController.text.trim()
              : user.nama,
          namaPanggilan: _nicknameController.text.trim().isNotEmpty
              ? _nicknameController.text.trim()
              : user.namaPanggilan,
          whatsapp: _phoneController.text.trim().isNotEmpty
              ? _phoneController.text.trim()
              : user.whatsapp,
          peran: _selectedRole,
          prodi: _prodiController.text.trim(),
          photoUrl: uploadedUrl,
        );
      }

      if (!mounted) return;
      AppToast.success(
        context,
        title: 'Foto Profil Diperbarui!',
        message: 'Foto profil berhasil dikompres & disimpan otomatis.',
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        context,
        title: 'Gagal Mengunggah Foto',
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });
      }
    }
  }

  // Dialog Alur Aman Ubah Email (Re-Autentikasi Firebase)
  void _showChangeEmailDialog() {
    final passwordCtrl = TextEditingController();
    final newEmailCtrl = TextEditingController();
    bool obscure = true;
    bool dialogLoading = false;
    String? dialogError;

    showDialog(
      context: context,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (context, setDlgState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Text(
                'Ubah Alamat Email',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF12312E),
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Untuk melindungi keamanan akunmu di FindIT Campus, harap konfirmasi kata sandi saat ini sebelum mengubah email.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: const Color(0xFF5B6E6B),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Kata Sandi Saat Ini',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF12312E),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: passwordCtrl,
                      obscureText: obscure,
                      decoration: InputDecoration(
                        hintText: 'Masukkan kata sandi',
                        hintStyle: GoogleFonts.plusJakartaSans(fontSize: 13),
                        filled: true,
                        fillColor: const Color(0xFFFBF8F3),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                            size: 18,
                            color: const Color(0xFF5B6E6B),
                          ),
                          onPressed: () => setDlgState(() => obscure = !obscure),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFD3E0DA)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFD3E0DA)),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Alamat Email Baru',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF12312E),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: newEmailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        hintText: 'nama@email.com',
                        hintStyle: GoogleFonts.plusJakartaSans(fontSize: 13),
                        filled: true,
                        fillColor: const Color(0xFFFBF8F3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFD3E0DA)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFFD3E0DA)),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                    if (dialogError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        dialogError!,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFC8431F),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              actions: [
                TextButton(
                  onPressed: dialogLoading ? null : () => Navigator.pop(dlgCtx),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF5B6E6B),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: dialogLoading
                      ? null
                      : () async {
                          final pwd = passwordCtrl.text;
                          final newEmail = newEmailCtrl.text.trim();

                          if (pwd.isEmpty || newEmail.isEmpty) {
                            setDlgState(() => dialogError = 'Kata sandi dan email baru wajib diisi.');
                            return;
                          }
                          if (!newEmail.contains('@') || !newEmail.contains('.')) {
                            setDlgState(() => dialogError = 'Format email baru tidak valid.');
                            return;
                          }

                          setDlgState(() {
                            dialogLoading = true;
                            dialogError = null;
                          });

                          try {
                            final user = FirebaseAuth.instance.currentUser;
                            if (user == null || user.email == null) {
                              throw Exception('Sesi login tidak ditemukan.');
                            }

                            // Re-autentikasi pengguna
                            final cred = EmailAuthProvider.credential(
                              email: user.email!,
                              password: pwd,
                            );
                            await user.reauthenticateWithCredential(cred);

                            // Kirim email verifikasi sebelum ganti email
                            await user.verifyBeforeUpdateEmail(newEmail);

                            if (!context.mounted) return;
                            Navigator.pop(dlgCtx);

                            AppToast.success(
                              context,
                              title: 'Tautan Verifikasi Dikirim',
                              message: 'Silakan cek inbox email $newEmail untuk mengonfirmasi perubahan alamat email.',
                            );
                          } on FirebaseAuthException catch (e) {
                            setDlgState(() {
                              dialogLoading = false;
                              if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
                                dialogError = 'Kata sandi saat ini salah.';
                              } else if (e.code == 'email-already-in-use') {
                                dialogError = 'Alamat email baru sudah terdaftar pada akun lain.';
                              } else {
                                dialogError = e.message ?? 'Gagal mengubah email.';
                              }
                            });
                          } catch (e) {
                            setDlgState(() {
                              dialogLoading = false;
                              dialogError = e.toString().replaceFirst('Exception: ', '');
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A6D),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  child: dialogLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          'Kirim Verifikasi',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Simpan Perubahan Profil
  Future<void> _handleSave() async {
    final name = _nameController.text.trim();
    final nickname = _nicknameController.text.trim();
    final phone = _phoneController.text.trim();
    final prodi = _prodiController.text.trim();

    if (name.isEmpty || nickname.isEmpty || phone.isEmpty) {
      AppToast.warning(
        context,
        title: 'Data Belum Lengkap',
        message: 'Nama lengkap, nama panggilan, dan nomor WhatsApp wajib diisi.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final formattedPhone = phone.startsWith('0') ? phone.substring(1) : phone;

      await AuthService.instance.updateProfile(
        nama: name,
        namaPanggilan: nickname,
        whatsapp: formattedPhone,
        peran: _selectedRole,
        prodi: prodi.isNotEmpty ? prodi : _prodiHint.replaceFirst('Contoh: ', ''),
        photoUrl: _photoUrl ?? '',
      );

      if (!mounted) return;

      // Dialog sukses Apple
      await showProfileUpdatedDialog(context);

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        context,
        title: 'Gagal Memperbarui Profil',
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final email = user?.email.isNotEmpty == true ? user!.email : '-';
    final initial = _nameController.text.isNotEmpty
        ? _nameController.text.trim().substring(0, 1).toUpperCase()
        : 'P';

    return Scaffold(
      backgroundColor: const Color(0xFFFBF8F3), // AppColors.bgCanvas
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Header dengan Tombol Kembali Bulat 44x44
                      Row(
                        children: [
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFD3E0DA),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF12312E).withValues(alpha: 0.06),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 20,
                                  color: Color(0xFF12312E),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            'Edit profil',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF12312E),
                              letterSpacing: -0.22,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // 2. Avatar Bundar 88x88 dengan Tombol Kamera & Indikator Upload
                      Center(
                        child: GestureDetector(
                          onTap: _isUploadingPhoto ? null : _showPhotoOptions,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD9CC), // Peach
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF12312E).withValues(alpha: 0.08),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ClipOval(
                                  child: _photoUrl != null && _photoUrl!.isNotEmpty
                                      ? Image.network(
                                          _photoUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) => Center(
                                            child: Text(
                                              initial,
                                              style: GoogleFonts.plusJakartaSans(
                                                fontSize: 36,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF9B2C12),
                                              ),
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: Text(
                                            initial,
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 36,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF9B2C12),
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                              if (_isUploadingPhoto)
                                Container(
                                  width: 88,
                                  height: 88,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Center(
                                    child: SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.8,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    ),
                                  ),
                                ),
                              // Badge Kamera di Sudut Kanan Bawah
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF12312E),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          _isUploadingPhoto ? 'Mengunggah foto...' : 'Ketuk untuk mengganti foto',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1F7A6D),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // 3. Field: Nama Lengkap
                      Text(
                        'Nama lengkap',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: const Color(0xFFD3E0DA),
                            width: 1.5,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.person_outline_rounded,
                              size: 20,
                              color: Color(0xFF5B6E6B),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                onChanged: (_) => setState(() {}),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF12312E),
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Nama lengkapmu',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 3b. Field: Nama Panggilan (Grup Identitas Rapat)
                      Text(
                        'Nama panggilan',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: const Color(0xFFD3E0DA),
                            width: 1.5,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.badge_outlined,
                              size: 20,
                              color: Color(0xFF5B6E6B),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _nicknameController,
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(20),
                                ],
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF12312E),
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Contoh: Farrel',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Text(
                          'Ditampilkan pada sapaan di halaman Beranda (Halo, ...).',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFF5B6E6B),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 4. Selector Status di Kampus (Diletakkan di atas agar Prodi adaptif secara alami)
                      Text(
                        'Status di kampus',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildRoleChip('Mahasiswa'),
                          const SizedBox(width: 8),
                          _buildRoleChip('Dosen'),
                          const SizedBox(width: 8),
                          _buildRoleChip('Staf'),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // 5. Field Adaptif: Program Studi / Departemen / Unit Kerja
                      Text(
                        _prodiLabel,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: const Color(0xFFD3E0DA),
                            width: 1.5,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            Icon(
                              _prodiIcon,
                              size: 20,
                              color: const Color(0xFF5B6E6B),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _prodiController,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF12312E),
                                ),
                                decoration: InputDecoration(
                                  hintText: _prodiHint,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 6. Field: Nomor WhatsApp
                      Text(
                        'Nomor WhatsApp',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDE8DF),
                              borderRadius: BorderRadius.circular(26),
                              border: Border.all(
                                color: const Color(0xFFD3E0DA),
                                width: 1.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '+62',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF12312E),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              height: 52,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(
                                  color: const Color(0xFFD3E0DA),
                                  width: 1.5,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              alignment: Alignment.center,
                              child: TextField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF12312E),
                                ),
                                decoration: const InputDecoration(
                                  hintText: '81234567890',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // 7. Field: Email (Terkunci dengan Tombol Ubah Terproteksi)
                      Text(
                        'Email',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF12312E),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFEBE3), // Readonly background
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: const Color(0xFFEFE9DD),
                            width: 1.5,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.mail_outline_rounded,
                              size: 20,
                              color: Color(0xFF5B6E6B),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                email,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF5B6E6B),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Icon(
                              Icons.lock_rounded,
                              size: 16,
                              color: Color(0xFF5B6E6B),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: _showChangeEmailDialog,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F7A6D),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'Ubah',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          'Email digunakan untuk autentikasi dan pemulihan akun.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFF5B6E6B),
                          ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // 8. Tombol Simpan Perubahan
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: (_isLoading || _isUploadingPhoto) ? null : _handleSave,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1F7A6D), // Teal
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : Text(
                                  'Simpan perubahan',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // 9. Tombol Batal
                      Center(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'Batal',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF5B6E6B),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRoleChip(String role) {
    final isSelected = _selectedRole == role;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() {
          _selectedRole = role;
          // Set placeholder/default value jika masih kosong atau nilai lama
          if (role == 'Mahasiswa' && (_prodiController.text.isEmpty || _prodiController.text.contains('Jurusan') || _prodiController.text.contains('BAAK'))) {
            _prodiController.text = 'Sistem Informasi 2024';
          } else if (role == 'Dosen' && (_prodiController.text.isEmpty || _prodiController.text.contains('2024') || _prodiController.text.contains('BAAK'))) {
            _prodiController.text = 'Jurusan Teknik Informatika - FT';
          } else if (role == 'Staf' && (_prodiController.text.isEmpty || _prodiController.text.contains('2024') || _prodiController.text.contains('Teknik Informatika'))) {
            _prodiController.text = 'Subbag Kemahasiswaan BAAK';
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF12312E) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected ? const Color(0xFF12312E) : const Color(0xFFD3E0DA),
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          role,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
            color: isSelected ? const Color(0xFFFBF8F3) : const Color(0xFF12312E),
          ),
        ),
      ),
    );
  }
}
