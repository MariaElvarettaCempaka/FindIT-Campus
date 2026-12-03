import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Model data Pengguna FindIT Campus sesuai ERD
/// Table: Users
/// - User ID (uid) : String (PK)
/// - Nama          : String
/// - NamaPanggilan : String (Sapaan singkat di Beranda)
/// - Email         : String
/// - Whattsapp     : String
/// - Peran         : String ('Mahasiswa', 'Dosen', 'Staf')
/// - Prodi         : String (e.g. 'Sistem Informasi 2024')
/// - Photourl      : String
/// - Totalpostingan: int
/// - Laporanaktif  : int
/// - Laporanselesai: int
/// - Created_at    : Timestamp
/// - Updated_at    : Timestamp
class UserModel {
  final String uid;
  final String nama;
  final String namaPanggilan;
  final String email;
  final String whatsapp;
  final String peran; // 'Mahasiswa', 'Dosen', 'Staf'
  final String prodi; // e.g. 'Sistem Informasi 2024'
  final String photoUrl;
  final int totalPostingan;
  final int laporanAktif;
  final int laporanSelesai;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  const UserModel({
    required this.uid,
    required this.nama,
    this.namaPanggilan = '',
    required this.email,
    required this.whatsapp,
    this.peran = 'Mahasiswa',
    this.prodi = 'Sistem Informasi 2024',
    this.photoUrl = '',
    this.totalPostingan = 0,
    this.laporanAktif = 0,
    this.laporanSelesai = 0,
    this.createdAt,
    this.updatedAt,
  });

  /// Sapaan singkat untuk header Beranda (`"Halo, <sapaan>"`).
  /// Memprioritaskan [namaPanggilan], lalu fallback ke kata pertama [nama].
  String get sapaan {
    final nick = namaPanggilan.trim();
    if (nick.isNotEmpty) return nick;
    return extractDefaultNickname(nama);
  }

  /// Mengambil kata pertama dari nama lengkap sebagai fallback nama panggilan.
  static String extractDefaultNickname(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'Mahasiswa UNESA';
    final firstWord = trimmed.split(RegExp(r'\s+')).first;
    return firstWord.isNotEmpty ? firstWord : 'Mahasiswa UNESA';
  }

  /// Factory yang aman membaca data Firestore baik yang mengikuti ERD
  /// maupun format legacy/mock Firestore sebelumnya (nomorWhatsApp, fotoProfil, dll)
  factory UserModel.fromMap(String uid, Map<String, dynamic> map) {
    int parseInt(dynamic val, [int fallback = 0]) {
      if (val is int) return val;
      if (val is num) return val.toInt();
      if (val is String) return int.tryParse(val) ?? fallback;
      return fallback;
    }

    Timestamp? parseTimestamp(dynamic val) {
      if (val is Timestamp) return val;
      if (val is DateTime) return Timestamp.fromDate(val);
      return null;
    }

    return UserModel(
      uid: uid,
      nama: (map['nama'] ?? map['Nama'] ?? 'Pengguna').toString(),
      namaPanggilan: (map['namaPanggilan'] ??
              map['nama_panggilan'] ??
              map['NamaPanggilan'] ??
              map['nickname'] ??
              '')
          .toString(),
      email: (map['email'] ?? map['Email'] ?? '').toString(),
      whatsapp: (map['whatsapp'] ??
              map['Whattsapp'] ??
              map['nomorWhatsApp'] ??
              map['phone'] ??
              '')
          .toString(),
      peran: (map['peran'] ?? map['Peran'] ?? 'Mahasiswa').toString(),
      prodi: (map['prodi'] ?? map['Prodi'] ?? 'Sistem Informasi 2024').toString(),
      photoUrl: (map['photoUrl'] ??
              map['Photourl'] ??
              map['fotoProfil'] ??
              '')
          .toString(),
      totalPostingan: parseInt(
        map['totalPostingan'] ?? map['Totalpostingan'] ?? map['total_postingan'],
        0,
      ),
      laporanAktif: parseInt(
        map['laporanAktif'] ?? map['Laporanaktif'] ?? map['laporan_aktif'],
        0,
      ),
      laporanSelesai: parseInt(
        map['laporanSelesai'] ?? map['Laporanselesai'] ?? map['laporan_selesai'],
        0,
      ),
      createdAt: parseTimestamp(map['createdAt'] ?? map['Created_at']),
      updatedAt: parseTimestamp(map['updatedAt'] ?? map['Updated_at']),
    );
  }

  /// Konversi ke map Firestore yang memenuhi standar ERD
  /// sekaligus mempertahankan kompatibilitas mundur untuk tim lain
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'nama': nama,
      'namaPanggilan': namaPanggilan,
      'email': email,
      'whatsapp': whatsapp,
      'nomorWhatsApp': whatsapp, // Kompatibilitas mundur
      'peran': peran,
      'prodi': prodi,
      'photoUrl': photoUrl,
      'fotoProfil': photoUrl, // Kompatibilitas mundur
      'totalPostingan': totalPostingan,
      'laporanAktif': laporanAktif,
      'laporanSelesai': laporanSelesai,
      if (createdAt != null) 'createdAt': createdAt,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  UserModel copyWith({
    String? nama,
    String? namaPanggilan,
    String? email,
    String? whatsapp,
    String? peran,
    String? prodi,
    String? photoUrl,
    int? totalPostingan,
    int? laporanAktif,
    int? laporanSelesai,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    return UserModel(
      uid: uid,
      nama: nama ?? this.nama,
      namaPanggilan: namaPanggilan ?? this.namaPanggilan,
      email: email ?? this.email,
      whatsapp: whatsapp ?? this.whatsapp,
      peran: peran ?? this.peran,
      prodi: prodi ?? this.prodi,
      photoUrl: photoUrl ?? this.photoUrl,
      totalPostingan: totalPostingan ?? this.totalPostingan,
      laporanAktif: laporanAktif ?? this.laporanAktif,
      laporanSelesai: laporanSelesai ?? this.laporanSelesai,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Service autentikasi Firebase & Cloud Firestore untuk FindIT Campus
class AuthService extends ChangeNotifier {
  static final AuthService instance = AuthService._internal();
  AuthService._internal() {
    _initAuthListener();
  }

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DocumentSnapshot>? _userDocSubscription;

  bool get _isFirebaseConfigured {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  FirebaseAuth? get _auth {
    try {
      if (_isFirebaseConfigured) {
        return FirebaseAuth.instance;
      }
    } catch (e) {
      debugPrint('[AuthService] FirebaseAuth instance belum tersedia: $e');
    }
    return null;
  }

  FirebaseFirestore? get _firestore {
    try {
      if (_isFirebaseConfigured) {
        return FirebaseFirestore.instance;
      }
    } catch (e) {
      debugPrint('[AuthService] FirebaseFirestore instance belum tersedia: $e');
    }
    return null;
  }

  UserModel? _currentUser;
  bool _isGuest = false;

  bool get isGuest =>
      _isGuest ||
      (_auth != null &&
          (_auth!.currentUser == null || _auth!.currentUser!.isAnonymous));
  bool get isLoggedIn =>
      !isGuest &&
      (_currentUser != null ||
          (_auth?.currentUser != null && !_auth!.currentUser!.isAnonymous));
  UserModel? get currentUser => _currentUser;

  String? get currentUid => _auth?.currentUser?.uid ?? _currentUser?.uid;

  String get currentDisplayName {
    if (_currentUser != null && _currentUser!.nama.trim().isNotEmpty) {
      return _currentUser!.nama.trim();
    }
    final fbName = _auth?.currentUser?.displayName;
    if (fbName != null && fbName.trim().isNotEmpty) {
      return fbName.trim();
    }
    return 'Civitas UNESA';
  }

  String get currentRole {
    if (_currentUser != null && _currentUser!.peran.trim().isNotEmpty) {
      return _currentUser!.peran.trim();
    }
    return 'Mahasiswa UNESA';
  }

  String? get currentPhotoUrl {
    if (_currentUser != null && _currentUser!.photoUrl.trim().isNotEmpty) {
      return _currentUser!.photoUrl.trim();
    }
    return _auth?.currentUser?.photoURL;
  }

  /// Nama sapaan real-time untuk header Beranda ("Halo, ...")
  String get displaySapaan {
    if (_isGuest) return 'Tamu UNESA';
    if (_currentUser != null) return _currentUser!.sapaan;
    final fbName = _auth?.currentUser?.displayName;
    if (fbName != null && fbName.trim().isNotEmpty) {
      return UserModel.extractDefaultNickname(fbName);
    }
    return 'Mahasiswa UNESA';
  }

  /// Inisialisasi listener realtime auth & profil Firestore
  void _initAuthListener() {
    try {
      final auth = _auth;
      if (auth != null) {
        // Cek awal jika sudah ada currentUser dari session sebelumnya
        final initialUser = auth.currentUser;
        if (initialUser != null) {
          if (initialUser.isAnonymous) {
            _isGuest = true;
            _currentUser = null;
          } else {
            _isGuest = false;
            _currentUser = UserModel(
              uid: initialUser.uid,
              nama: initialUser.displayName ??
                  (initialUser.email?.split('@').first ?? 'Pengguna'),
              email: initialUser.email ?? '',
              whatsapp: '',
              photoUrl: initialUser.photoURL ?? '',
            );
            _listenToUserDoc(initialUser.uid, initialUser);
          }
        }

        _authSubscription = auth.authStateChanges().listen((firebaseUser) {
          if (firebaseUser == null) {
            _userDocSubscription?.cancel();
            _userDocSubscription = null;
            if (!_isGuest) {
              _currentUser = null;
              notifyListeners();
            }
          } else if (firebaseUser.isAnonymous) {
            _userDocSubscription?.cancel();
            _userDocSubscription = null;
            _isGuest = true;
            _currentUser = null;
            notifyListeners();
          } else {
            _isGuest = false;
            _listenToUserDoc(firebaseUser.uid, firebaseUser);
          }
        });
      }
    } catch (e) {
      debugPrint('[AuthService] Gagal pasang auth listener: $e');
    }
  }

  void _listenToUserDoc(String uid, User firebaseUser) {
    _userDocSubscription?.cancel();
    final firestore = _firestore;
    if (firestore == null) return;

    _userDocSubscription = firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(
      (doc) {
        if (doc.exists && doc.data() != null) {
          _currentUser = UserModel.fromMap(uid, doc.data()!);
        } else {
          _currentUser = UserModel(
            uid: uid,
            nama: firebaseUser.displayName ??
                (firebaseUser.email?.split('@').first ?? 'Pengguna'),
            email: firebaseUser.email ?? '',
            whatsapp: '',
            photoUrl: firebaseUser.photoURL ?? '',
          );
        }
        notifyListeners();
      },
      onError: (e) {
        debugPrint('[AuthService] Error streaming user document: $e');
      },
    );
  }

  /// Stream realtime profil pengguna yang sedang login
  Stream<UserModel?> getUserStream([String? targetUid]) {
    final uid = targetUid ?? _auth?.currentUser?.uid ?? _currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.value(_currentUser);
    }
    final firestore = _firestore;
    if (firestore == null) {
      return Stream.value(_currentUser);
    }

    return firestore.collection('users').doc(uid).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        final user = UserModel.fromMap(doc.id, doc.data()!);
        _currentUser = user;
        return user;
      }
      return _currentUser;
    });
  }

  /// Masuk dengan email & password
  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    _isGuest = false;
    final auth = _auth;
    final firestore = _firestore;

    if (auth == null) {
      // Mode offline / mock
      _currentUser = UserModel(
        uid: 'user_${DateTime.now().millisecondsSinceEpoch}',
        nama: email.contains('@') ? email.split('@').first : 'Pengguna FindIt',
        email: email.trim(),
        whatsapp: '081234567890',
        peran: 'Mahasiswa',
        prodi: 'Sistem Informasi 2024',
      );
      notifyListeners();
      return _currentUser!;
    }

    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final uid = credential.user!.uid;
      if (firestore != null) {
        try {
          final doc = await firestore.collection('users').doc(uid).get();
          if (doc.exists && doc.data() != null) {
            _currentUser = UserModel.fromMap(uid, doc.data()!);
            notifyListeners();
            return _currentUser!;
          } else {
            // Jika dokumen belum ada di Firestore (misal dibuat via Firebase Auth Console)
            final newUser = UserModel(
              uid: uid,
              nama: credential.user?.displayName ??
                  (email.contains('@') ? email.split('@').first : 'Pengguna'),
              email: email.trim(),
              whatsapp: '',
              peran: 'Mahasiswa',
              prodi: 'Sistem Informasi 2024',
              photoUrl: credential.user?.photoURL ?? '',
            );
            await firestore.collection('users').doc(uid).set(newUser.toMap());
            _currentUser = newUser;
            notifyListeners();
            return newUser;
          }
        } catch (e) {
          debugPrint('[AuthService] Gagal fetch user doc saat login: $e');
        }
      }

      _currentUser = UserModel(
        uid: uid,
        nama: credential.user?.displayName ??
            (email.contains('@') ? email.split('@').first : 'Pengguna'),
        email: email.trim(),
        whatsapp: '',
        peran: 'Mahasiswa',
        prodi: 'Sistem Informasi 2024',
        photoUrl: credential.user?.photoURL ?? '',
      );
      notifyListeners();
      return _currentUser!;
    } on FirebaseAuthException catch (e) {
      debugPrint('[AuthService] Login FirebaseAuthException: ${e.code} - ${e.message}');
      throw _getHumanReadableAuthError(e);
    } catch (e) {
      debugPrint('[AuthService] Login error: $e');
      rethrow;
    }
  }

  /// Masuk sebagai Tamu (Guest Mode — hanya baca/jelajah, posting wajib login)
  Future<void> signInAsGuest() async {
    _isGuest = true;
    _currentUser = null;
    final auth = _auth;
    if (auth != null) {
      try {
        if (auth.currentUser != null && !auth.currentUser!.isAnonymous) {
          await auth.signOut();
        }
        if (auth.currentUser == null) {
          await auth.signInAnonymously();
        }
      } catch (e) {
        debugPrint('[AuthService] Guest anonymous auth notice: $e');
      }
    }
    notifyListeners();
  }

  /// Daftar akun baru
  Future<UserModel> register({
    required String nama,
    String namaPanggilan = '',
    required String email,
    required String password,
    required String whatsapp,
    String peran = 'Mahasiswa',
    String prodi = 'Sistem Informasi 2024',
  }) async {
    _isGuest = false;
    final auth = _auth;
    final firestore = _firestore;
    final cleanNickname = namaPanggilan.trim().isNotEmpty
        ? namaPanggilan.trim()
        : UserModel.extractDefaultNickname(nama);

    if (auth == null) {
      final newUser = UserModel(
        uid: 'user_${DateTime.now().millisecondsSinceEpoch}',
        nama: nama.trim(),
        namaPanggilan: cleanNickname,
        email: email.trim(),
        whatsapp: whatsapp.trim(),
        peran: peran,
        prodi: prodi,
        totalPostingan: 0,
        laporanAktif: 0,
        laporanSelesai: 0,
      );
      _currentUser = newUser;
      notifyListeners();
      return newUser;
    }

    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final uid = credential.user!.uid;
      try {
        await credential.user?.updateDisplayName(nama.trim());
      } catch (_) {}

      final newUser = UserModel(
        uid: uid,
        nama: nama.trim(),
        namaPanggilan: cleanNickname,
        email: email.trim(),
        whatsapp: whatsapp.trim(),
        peran: peran,
        prodi: prodi,
        photoUrl: '',
        totalPostingan: 0,
        laporanAktif: 0,
        laporanSelesai: 0,
      );

      if (firestore != null) {
        try {
          await firestore.collection('users').doc(uid).set(newUser.toMap());
        } catch (e) {
          debugPrint('[AuthService] Gagal set doc user saat register: $e');
        }
      }

      _currentUser = newUser;
      notifyListeners();
      return newUser;
    } on FirebaseAuthException catch (e) {
      debugPrint('[AuthService] Register FirebaseAuthException: ${e.code} - ${e.message}');
      throw _getHumanReadableAuthError(e);
    } catch (e) {
      debugPrint('[AuthService] Register error: $e');
      rethrow;
    }
  }

  /// Kirim tautan reset password
  Future<void> sendPasswordReset({required String email}) async {
    final auth = _auth;
    if (auth != null) {
      try {
        await auth.sendPasswordResetEmail(email: email.trim());
        return;
      } on FirebaseAuthException catch (e) {
        debugPrint('[AuthService] Reset password FirebaseAuthException: ${e.code}');
        throw _getHumanReadableAuthError(e);
      } catch (e) {
        debugPrint('[AuthService] Reset password error: $e');
        rethrow;
      }
    }
    await Future.delayed(const Duration(milliseconds: 600));
  }

  /// Ubah kata sandi pengguna secara langsung di aplikasi
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final auth = _auth;
    if (auth != null && auth.currentUser != null) {
      final user = auth.currentUser!;
      final email = user.email;
      if (email == null || email.isEmpty) {
        throw Exception('Email pengguna tidak ditemukan.');
      }

      try {
        // Re-autentikasi pengguna dengan kata sandi saat ini untuk keamanan
        final credential = EmailAuthProvider.credential(
          email: email,
          password: currentPassword.trim(),
        );
        await user.reauthenticateWithCredential(credential);

        // Update kata sandi baru
        await user.updatePassword(newPassword.trim());
        return;
      } on FirebaseAuthException catch (e) {
        debugPrint('[AuthService] changePassword FirebaseAuthException: ${e.code} - ${e.message}');
        if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          throw Exception('Kata sandi saat ini tidak sesuai. Silakan periksa kembali.');
        } else if (e.code == 'weak-password') {
          throw Exception('Kata sandi baru terlalu lemah (minimal 6 karakter).');
        } else if (e.code == 'requires-recent-login') {
          throw Exception('Demi keamanan, silakan keluar dan masuk kembali sebelum memperbarui kata sandi.');
        }
        throw Exception(_getHumanReadableAuthError(e));
      } catch (e) {
        debugPrint('[AuthService] changePassword error: $e');
        rethrow;
      }
    }

    // Mock / offline fallback
    await Future.delayed(const Duration(milliseconds: 600));
    if (currentPassword.isEmpty) {
      throw Exception('Kata sandi saat ini tidak boleh kosong.');
    }
    if (newPassword.length < 6) {
      throw Exception('Kata sandi baru minimal 6 karakter.');
    }
  }

  /// Perbarui profil pengguna
  Future<void> updateProfile({
    required String nama,
    String? namaPanggilan,
    required String whatsapp,
    required String peran,
    String? prodi,
    String? photoUrl,
  }) async {
    final auth = _auth;
    final firestore = _firestore;

    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(
        nama: nama.trim(),
        namaPanggilan: namaPanggilan?.trim(),
        whatsapp: whatsapp.trim(),
        peran: peran.trim(),
        prodi: prodi?.trim(),
        photoUrl: photoUrl?.trim(),
      );
      notifyListeners();
    }

    if (auth != null && auth.currentUser != null) {
      try {
        await auth.currentUser?.updateDisplayName(nama.trim());
        if (photoUrl != null && photoUrl.trim().isNotEmpty) {
          await auth.currentUser?.updatePhotoURL(photoUrl.trim());
        }
      } catch (_) {}

      final uid = auth.currentUser!.uid;
      if (firestore != null) {
        try {
          final updateData = <String, dynamic>{
            'nama': nama.trim(),
            if (namaPanggilan != null) 'namaPanggilan': namaPanggilan.trim(),
            'whatsapp': whatsapp.trim(),
            'nomorWhatsApp': whatsapp.trim(), // Kompatibilitas mundur
            'peran': peran.trim(),
            'updatedAt': FieldValue.serverTimestamp(),
          };
          if (prodi != null && prodi.trim().isNotEmpty) {
            updateData['prodi'] = prodi.trim();
          }
          if (photoUrl != null) {
            updateData['photoUrl'] = photoUrl.trim();
            updateData['Photourl'] = photoUrl.trim(); // Standar ERD Users.Photourl
            updateData['fotoProfil'] = photoUrl.trim(); // Kompatibilitas mundur
          }

          await firestore.collection('users').doc(uid).set(
            updateData,
            SetOptions(merge: true),
          );
        } catch (e) {
          debugPrint('[AuthService] Gagal update doc user di Firestore: $e');
          rethrow;
        }
      }
    }
  }

  /// Keluar / Logout
  Future<void> signOut() async {
    final auth = _auth;
    if (auth != null) {
      try {
        await auth.signOut();
      } catch (_) {}
    }
    _userDocSubscription?.cancel();
    _userDocSubscription = null;
    _isGuest = false;
    _currentUser = null;
    notifyListeners();
  }

  /// Helper pesan error bahasa Indonesia yang jelas & ramah
  String _getHumanReadableAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'Akun dengan email ini belum terdaftar.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau kata sandi salah. Silakan periksa kembali.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan login atau gunakan email lain.';
      case 'invalid-email':
        return 'Format email tidak valid (contoh: nama@email.com).';
      case 'weak-password':
        return 'Kata sandi terlalu lemah (minimal 6 karakter).';
      case 'requires-recent-login':
        return 'Demi keamanan, silakan keluar dan masuk kembali sebelum memperbarui kata sandi.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan. Hubungi admin kampus.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Silakan coba lagi beberapa saat.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa jaringan kamu.';
      default:
        return e.message ?? 'Terjadi kendala autentikasi (${e.code}).';
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _userDocSubscription?.cancel();
    super.dispose();
  }
}
