import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Layanan Pengunggahan & Optimasi Gambar Cloudinary
/// Menggunakan akun resmi FindIT Campus:
/// - Cloud Name: igxzr7cc
/// - Upload Preset: findit_unsigned
/// - Mode: Unsigned REST API
class CloudinaryService {
  static const String cloudName = 'igxzr7cc';
  static const String uploadPreset = 'findit_unsigned';
  static const String uploadUrl =
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload';

  /// Batas ukuran maksimal gambar profil (2 MB) dan foto laporan (5 MB)
  static const int maxProfileFileSizeInBytes = 2 * 1024 * 1024;
  static const int maxFileSizeInBytes = maxProfileFileSizeInBytes;
  static const int maxReportFileSizeInBytes = 5 * 1024 * 1024;

  /// Daftar ekstensi yang diizinkan: PNG, JPG, JPEG
  static const List<String> allowedExtensions = ['png', 'jpg', 'jpeg'];

  /// Memvalidasi format dan ukuran file XFile
  static String? validateImageFile(
    XFile file,
    int byteLength, {
    int maxFileSize = maxFileSizeInBytes,
  }) {
    final fileName = file.name.toLowerCase();
    final ext = fileName.contains('.') ? fileName.split('.').last : '';

    if (ext.isNotEmpty && !allowedExtensions.contains(ext)) {
      return 'Format file tidak didukung. Harap pilih gambar berekstensi PNG, JPG, atau JPEG.';
    }

    if (byteLength > maxFileSize) {
      final maxMb = (maxFileSize / (1024 * 1024)).round();
      final sizeInMb = (byteLength / (1024 * 1024)).toStringAsFixed(1);
      return 'Ukuran file ($sizeInMb MB) melebihi batas maksimal $maxMb MB.';
    }

    return null;
  }

  /// Mengoptimalkan URL gambar terkompresi (`q_auto,f_auto`):
  /// - [isProfileAvatar] = true -> crop fokus wajah proporsional 400x400
  /// - [isProfileAvatar] = false -> pertahankan bentuk utuh barang (maks 1280px)
  static String getOptimizedImageUrl(
    String rawUrl, {
    bool isProfileAvatar = true,
    int size = 400,
  }) {
    if (!rawUrl.contains('cloudinary.com') || !rawUrl.contains('/upload/')) {
      return rawUrl;
    }
    if (rawUrl.contains('q_auto')) {
      return rawUrl;
    }
    final transformation = isProfileAvatar
        ? 'c_fill,g_face,w_$size,h_$size,q_auto,f_auto'
        : 'c_limit,w_1280,h_1280,q_auto,f_auto';
    return rawUrl.replaceFirst('/upload/', '/upload/$transformation/');
  }

  /// Alias kompatibilitas untuk optimasi avatar profil
  static String getOptimizedProfileUrl(String rawUrl, {int size = 400}) {
    return getOptimizedImageUrl(rawUrl, isProfileAvatar: true, size: size);
  }

  /// Mengunggah gambar (XFile) secara unsigned dan mengembalikan URL terkompresi otomatis.
  static Future<String> uploadImage({
    required XFile file,
    String folder = 'profiles',
    bool isProfileAvatar = true,
    int? maxFileSize,
  }) async {
    try {
      final bytes = await file.readAsBytes();
      final effectiveLimit = maxFileSize ??
          (isProfileAvatar ? maxProfileFileSizeInBytes : maxReportFileSizeInBytes);

      // Validasi awal
      final validationError = validateImageFile(
        file,
        bytes.length,
        maxFileSize: effectiveLimit,
      );
      if (validationError != null) {
        throw Exception(validationError);
      }

      final uri = Uri.parse(uploadUrl);
      final request = http.MultipartRequest('POST', uri);

      // Parameter Unsigned Upload
      request.fields['upload_preset'] = uploadPreset;
      request.fields['folder'] = folder;

      // Lampirkan file bytes multipart (kompatibel penuh dengan Flutter Web dan Native)
      final multipartFile = http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: file.name.isNotEmpty
            ? file.name
            : 'upload_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      request.files.add(multipartFile);

      final streamedResponse = await request.send().timeout(
            const Duration(seconds: 35),
            onTimeout: () => throw Exception(
              'Waktu unggah foto habis. Periksa koneksi internetmu lalu coba lagi.',
            ),
          );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final secureUrl = data['secure_url'] as String?;
        if (secureUrl != null && secureUrl.isNotEmpty) {
          return getOptimizedImageUrl(
            secureUrl,
            isProfileAvatar: isProfileAvatar,
          );
        }
        throw Exception('Server gagal memproses foto. Silakan coba lagi.');
      } else {
        final errorBody = response.body;
        debugPrint('[CloudinaryService] Gagal upload (${response.statusCode}): $errorBody');
        try {
          final errorJson = json.decode(errorBody) as Map<String, dynamic>;
          final msg = errorJson['error']?['message']?.toString();
          if (msg != null && msg.isNotEmpty) {
            throw Exception(msg);
          }
        } catch (e) {
          if (e is Exception) rethrow;
        }
        throw Exception('Gagal mengunggah foto (${response.statusCode}). Silakan coba lagi.');
      }
    } catch (e) {
      debugPrint('[CloudinaryService] Error: $e');
      rethrow;
    }
  }
}
