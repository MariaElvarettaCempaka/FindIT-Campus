import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../core/campus_locations.dart';

enum GpsResolveStatus {
  success,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  error,
}

class GpsLocationResult {
  final GpsResolveStatus status;
  final ResolvedGeoLocation? resolvedLocation;
  final String? errorMessage;

  const GpsLocationResult({
    required this.status,
    this.resolvedLocation,
    this.errorMessage,
  });

  bool get isSuccess =>
      status == GpsResolveStatus.success && resolvedLocation != null;
}

/// Service GPS real-time untuk mendeteksi lokasi pengguna & menyinkronkan filter area.
class LocationService {
  LocationService._();

  static const String defaultLocationLabel = 'UNESA Kampus Ketintang, Surabaya';

  static final ValueNotifier<String> activeLocationNotifier =
      ValueNotifier<String>(defaultLocationLabel);
  static final ValueNotifier<bool> isRealtimeGpsEnabled =
      ValueNotifier<bool>(false);
  static final ValueNotifier<ResolvedGeoLocation?> lastResolvedLocation =
      ValueNotifier<ResolvedGeoLocation?>(null);

  static StreamSubscription<Position>? _positionSubscription;
  static bool _isUpdatingStream = false;

  /// Mendeteksi koordinat GPS saat ini dan (opsional) menyalakan pembaruan real-time.
  static Future<GpsLocationResult> resolveCurrentLocation({
    bool enableRealtimeTracking = true,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const GpsLocationResult(
          status: GpsResolveStatus.serviceDisabled,
          errorMessage:
              'Layanan GPS perangkat sedang mati. Aktifkan lokasi terlebih dahulu.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const GpsLocationResult(
          status: GpsResolveStatus.permissionDenied,
          errorMessage:
              'Izin lokasi ditolak. Izinkan akses lokasi agar GPS dapat mendeteksi areamu.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return const GpsLocationResult(
          status: GpsResolveStatus.permissionDeniedForever,
          errorMessage:
              'Izin lokasi diblokir permanen. Buka Pengaturan Aplikasi untuk mengaktifkannya.',
        );
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition();
      }

      if (position == null) {
        return const GpsLocationResult(
          status: GpsResolveStatus.error,
          errorMessage:
              'Sinyal GPS belum merespons. Coba pindah ke area lebih terbuka.',
        );
      }

      final resolved = await _resolvePositionWithArea(
        position.latitude,
        position.longitude,
      );

      lastResolvedLocation.value = resolved;
      activeLocationNotifier.value = resolved.displayLabel;

      if (enableRealtimeTracking) {
        await startRealtimeTracking();
      }

      return GpsLocationResult(
        status: GpsResolveStatus.success,
        resolvedLocation: resolved,
      );
    } catch (e) {
      return GpsLocationResult(
        status: GpsResolveStatus.error,
        errorMessage: 'Gagal membaca GPS: ${e.toString()}',
      );
    }
  }

  /// Memulai pemantauan perpindahan lokasi secara real-time (setiap bergeser >= 25m).
  static Future<void> startRealtimeTracking() async {
    await _positionSubscription?.cancel();
    isRealtimeGpsEnabled.value = true;

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      ),
    ).listen(
      (position) async {
        if (_isUpdatingStream || !isRealtimeGpsEnabled.value) return;
        _isUpdatingStream = true;
        try {
          final resolved = await _resolvePositionWithArea(
            position.latitude,
            position.longitude,
          );
          if (!isRealtimeGpsEnabled.value) return;
          lastResolvedLocation.value = resolved;
          if (activeLocationNotifier.value != resolved.displayLabel) {
            activeLocationNotifier.value = resolved.displayLabel;
          }
        } catch (_) {
          // Pertahankan lokasi terakhir jika reverse geocoding sementara gagal
        } finally {
          _isUpdatingStream = false;
        }
      },
      onError: (_) {
        // Jangan crash jika stream GPS terputus sementara
      },
    );
  }

  /// Memilih lokasi manual dari daftar dan menghentikan tracking GPS otomatis.
  static Future<void> selectManualLocation(String locationLabel) async {
    await stopRealtimeTracking();
    lastResolvedLocation.value = null;
    activeLocationNotifier.value = locationLabel;
  }

  static Future<void> stopRealtimeTracking() async {
    isRealtimeGpsEnabled.value = false;
    await _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();

  /// Menentukan kampus aktif untuk filter feed (memprioritaskan hasil GPS real-time).
  static String resolveEffectiveCampus(String selectedLocation) {
    final gpsLoc = lastResolvedLocation.value;
    if (isRealtimeGpsEnabled.value && gpsLoc != null) {
      return gpsLoc.campus;
    }
    return resolveCampusFromSelection(selectedLocation);
  }

  /// True saat GPS aktif berada di luar radius kampus UNESA.
  static bool get isGpsOutsideCampus =>
      isRealtimeGpsEnabled.value &&
      (lastResolvedLocation.value?.isInsideCampus == false);

  static Future<ResolvedGeoLocation> _resolvePositionWithArea(
    double latitude,
    double longitude,
  ) async {
    final preliminary = resolveNearestLocation(latitude, longitude);
    if (preliminary.isInsideCampus) {
      return preliminary;
    }

    String? placemarkLabel =
        await _reverseGeocodeNative(latitude, longitude) ??
            await _reverseGeocodeNominatim(latitude, longitude);

    return resolveNearestLocation(
      latitude,
      longitude,
      placemarkLabel: placemarkLabel,
    );
  }

  static Future<String?> _reverseGeocodeNative(
    double latitude,
    double longitude,
  ) async {
    try {
      final placemarks = await Geocoding()
          .placemarkFromCoordinates(latitude, longitude)
          .timeout(const Duration(seconds: 5));

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        return formatGeoAreaLabel([
          (place.subLocality ?? '').trim().isNotEmpty
              ? place.subLocality
              : place.thoroughfare,
          (place.locality ?? '').trim().isNotEmpty
              ? place.locality
              : place.subAdministrativeArea,
        ]);
      }
    } catch (_) {}
    return null;
  }

  static Future<String?> _reverseGeocodeNominatim(
    double latitude,
    double longitude,
  ) async {
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/reverse',
        {
          'format': 'jsonv2',
          'lat': latitude.toString(),
          'lon': longitude.toString(),
          'zoom': '16',
          'addressdetails': '1',
        },
      );
      final response = await http.get(
        uri,
        headers: const {
          'User-Agent': 'FindIT-Campus-UNESA/1.0',
          'Accept-Language': 'id',
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final addr = decoded['address'];
          if (addr is Map<String, dynamic>) {
            return extractAreaLabelFromNominatim(addr);
          }
        }
      }
    } catch (_) {}
    return null;
  }
}
