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

  /// Batas ukuran maksimal gambar profil: 2 MB (dalam bytes)
  static const int maxFileSizeInBytes = 2 * 1024 * 1024;

  /// Daftar ekstensi yang diizinkan: PNG, JPG, JPEG
  static const List<String> allowedExtensions = ['png', 'jpg', 'jpeg'];

  /// Memvalidasi format dan ukuran file XFile
  static String? validateImageFile(XFile file, int byteLength) {
    final fileName = file.name.toLowerCase();
    final ext = fileName.contains('.') ? fileName.split('.').last : '';

    if (!allowedExtensions.contains(ext)) {
      return 'Format file tidak didukung. Harap pilih gambar berekstensi PNG, JPG, atau JPEG.';
    }

    if (byteLength > maxFileSizeInBytes) {
      final sizeInMb = (byteLength / (1024 * 1024)).toStringAsFixed(1);
      return 'Ukuran file ($sizeInMb MB) melebihi batas maksimal 2 MB.';
    }

    return null;
  }

  /// Mengoptimalkan URL Cloudinary untuk avatar profil:
  /// - c_fill,g_face,w_400,h_400: Deteksi wajah otomatis (AI smart crop) dan crop proporsional 400x400
  /// - q_auto: Kompresi cerdas Cloudinary (mengurangi ukuran file hingga 80% tanpa mengurangi ketajaman)
  /// - f_auto: Format gambar otomatis tercanggih (WebP/AVIF pada browser & HP yang mendukung)
  static String getOptimizedProfileUrl(String rawUrl, {int size = 400}) {
    if (!rawUrl.contains('cloudinary.com') || !rawUrl.contains('/upload/')) {
      return rawUrl;
    }
    if (rawUrl.contains('q_auto') || rawUrl.contains('c_fill')) {
      return rawUrl;
    }
    final transformation = 'c_fill,g_face,w_$size,h_$size,q_auto,f_auto';
    return rawUrl.replaceFirst('/upload/', '/upload/$transformation/');
  }

  /// Mengunggah gambar (XFile) ke Cloudinary secara unsigned
  /// Mengembalikan URL gambar HTTPS terkompresi & teroptimasi (q_auto, f_auto, face crop)
  static Future<String> uploadImage({
    required XFile file,
    String folder = 'profiles',
  }) async {
    try {
      final bytes = await file.readAsBytes();

      // Validasi awal
      final validationError = validateImageFile(file, bytes.length);
      if (validationError != null) {
        throw Exception(validationError);
      }

      final uri = Uri.parse(uploadUrl);
      final request = http.MultipartRequest('POST', uri);

      // Parameter Unsigned Cloudinary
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

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final secureUrl = data['secure_url'] as String?;
        if (secureUrl != null && secureUrl.isNotEmpty) {
          // Selalu kembalikan URL yang sudah terkompresi & dioptimasi otomatis
          return getOptimizedProfileUrl(secureUrl);
        }
        throw Exception('Cloudinary tidak mengembalikan tautan gambar yang valid.');
      } else {
        final errorBody = response.body;
        debugPrint('[CloudinaryService] Gagal upload (${response.statusCode}): $errorBody');
        try {
          final errorJson = json.decode(errorBody) as Map<String, dynamic>;
          final msg = errorJson['error']?['message'] ?? 'Gagal mengunggah gambar ke server.';
          throw Exception(msg);
        } catch (_) {
          throw Exception('Gagal mengunggah gambar ke Cloudinary (Status ${response.statusCode}).');
        }
      }
    } catch (e) {
      debugPrint('[CloudinaryService] Error: $e');
      rethrow;
    }
  }
}
