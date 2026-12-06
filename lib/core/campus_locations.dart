import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

/// Master Data Lokasi & Hotspot Kampus UNESA (Ketintang & Lidah Wetan)
/// Digunakan untuk Smart Autocomplete, Tagging Kampus, dan Filter Laporan.
/// Sesuai ERD Collection: campus_locations
class CampusLocation {
  final String id;
  final String name;
  final String campus; // 'Ketintang' atau 'Lidah Wetan'
  final String area;
  final List<String> keywords;
  final double? latitude;
  final double? longitude;

  const CampusLocation({
    required this.id,
    required this.name,
    required this.campus,
    required this.area,
    this.keywords = const [],
    this.latitude,
    this.longitude,
  });

  /// Factory untuk mem-parsing DocumentSnapshot dari Firestore
  factory CampusLocation.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CampusLocation.fromMap(data, doc.id);
  }

  /// Factory dari Map standar
  factory CampusLocation.fromMap(Map<String, dynamic> data, [String? docId]) {
    final rawKeywords = data['keywords'];
    List<String> parsedKeywords = [];
    if (rawKeywords is List) {
      parsedKeywords = rawKeywords.map((e) => e.toString()).toList();
    }

    return CampusLocation(
      id: docId ?? data['id']?.toString() ?? '',
      name: data['name']?.toString() ?? '',
      campus: data['campus']?.toString() ?? 'Ketintang',
      area: data['area']?.toString() ?? '',
      keywords: parsedKeywords,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble() ??
          (data['longtitude'] as num?)?.toDouble(),
    );
  }

  /// Konversi ke Map untuk disimpan di Firestore
  Map<String, dynamic> toFirestoreMap() {
    return {
      'name': name,
      'campus': campus,
      'area': area,
      'keywords': keywords,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
    };
  }
}

/// Service untuk mengelola Master Data Lokasi Kampus di Firestore
class CampusLocationService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final CollectionReference _locationsRef =
      _firestore.collection('campus_locations');

  /// Stream daftar lokasi kampus dari Firestore dengan fallback ke master lokal
  static Stream<List<CampusLocation>> getCampusLocationsStream({String? campus}) {
    Query query = _locationsRef;
    if (campus != null && campus.isNotEmpty) {
      query = query.where('campus', isEqualTo: campus);
    }

    return query.snapshots().map((snapshot) {
      if (snapshot.docs.isEmpty) {
        // Fallback ke master data unesaCampusLocations jika Firestore masih kosong
        if (campus != null && campus.isNotEmpty) {
          return unesaCampusLocations
              .where((loc) => loc.campus.toLowerCase() == campus.toLowerCase())
              .toList();
        }
        return unesaCampusLocations;
      }
      return snapshot.docs.map((doc) => CampusLocation.fromFirestore(doc)).toList();
    });
  }

  /// Helper untuk melakukan seeding master data ke Firestore (bisa dijalankan sekali oleh tim)
  static Future<void> seedDefaultLocations() async {
    final batch = _firestore.batch();
    for (final loc in unesaCampusLocations) {
      final docRef = _locationsRef.doc(loc.id);
      batch.set(docRef, loc.toFirestoreMap(), SetOptions(merge: true));
    }
    await batch.commit();
  }
}

/// Daftar Master Hotspot Kampus UNESA (beserta koordinat GPS referensi)
const List<CampusLocation> unesaCampusLocations = [
  // --- KAMPUS KETINTANG ---
  CampusLocation(
    id: 'ft_e1',
    name: 'Gedung E1 Fakultas Teknik (FT)',
    campus: 'Ketintang',
    area: 'Fakultas Teknik • Area Kuliah & Dosen',
    keywords: ['ft', 'teknik', 'e1', 'dekanat ft', 'mesin', 'sipil', 'elektro', 'informatika'],
    latitude: -7.3156,
    longitude: 112.7269,
  ),
  CampusLocation(
    id: 'ft_e11_lab',
    name: 'Gedung E11 Lab Komputer & Multimedia FT',
    campus: 'Ketintang',
    area: 'Fakultas Teknik • Ruang Praktikum Lab',
    keywords: ['lab', 'komputer', 'e11', 'multimedia', 'jaringan', 'ti'],
    latitude: -7.3164,
    longitude: 112.7263,
  ),
  CampusLocation(
    id: 'perpus_ketintang',
    name: 'Perpustakaan Pusat UNESA Ketintang',
    campus: 'Ketintang',
    area: 'Gedung Perpustakaan, Lt. 1 & 2',
    keywords: ['perpus', 'perpustakaan', 'buku', 'ruang baca', 'sirkulasi'],
    latitude: -7.3150,
    longitude: 112.7277,
  ),
  CampusLocation(
    id: 'kantin_ketintang',
    name: 'Kantin Pusat & Food Court Ketintang',
    campus: 'Ketintang',
    area: 'Pujasera Utama & Area Kasir',
    keywords: ['kantin', 'makan', 'food court', 'pujasera', 'kopi'],
    latitude: -7.3153,
    longitude: 112.7282,
  ),
  CampusLocation(
    id: 'rektorat_lama',
    name: 'Gedung Rektorat Lama Ketintang',
    campus: 'Ketintang',
    area: 'Pusat Administrasi & Layanan Mahasiswa',
    keywords: ['rektorat', 'baa', 'bak', 'keuangan', 'kemahasiswaan'],
    latitude: -7.3145,
    longitude: 112.7289,
  ),
  CampusLocation(
    id: 'masjid_ketintang',
    name: 'Masjid Baitul Makmur Ketintang',
    campus: 'Ketintang',
    area: 'Selasar Utama & Area Tempat Wudhu',
    keywords: ['masjid', 'mushola', 'sholat', 'baitul makmur', 'wudhu'],
    latitude: -7.3140,
    longitude: 112.7286,
  ),
  CampusLocation(
    id: 'feb_fisipol',
    name: 'Gedung G7 FEB & FISIPOL Ketintang',
    campus: 'Ketintang',
    area: 'Fakultas Ekonomika dan Bisnis & Ilmu Sosial',
    keywords: ['feb', 'fisipol', 'ekonomi', 'bisnis', 'g7', 'akuntansi', 'manajemen'],
    latitude: -7.3134,
    longitude: 112.7294,
  ),
  CampusLocation(
    id: 'fmipa_c1',
    name: 'Gedung C1 FMIPA Ketintang',
    campus: 'Ketintang',
    area: 'Fakultas Matematika & Ilmu Pengetahuan Alam',
    keywords: ['fmipa', 'c1', 'matematika', 'fisika', 'kimia', 'biologi', 'sains'],
    latitude: -7.3148,
    longitude: 112.7297,
  ),
  CampusLocation(
    id: 'vokasi_ketintang',
    name: 'Gedung Program Pendidikan Vokasi Ketintang',
    campus: 'Ketintang',
    area: 'Gedung Kesenian & Vokasi Terpadu',
    keywords: ['vokasi', 'd4', 'terapan', 'bengkel'],
    latitude: -7.3159,
    longitude: 112.7291,
  ),
  CampusLocation(
    id: 'parkir_ketintang',
    name: 'Area Parkir Motor & Mobil Ketintang',
    campus: 'Ketintang',
    area: 'Parkir Barat & Pos Satpam Gerbang Utama',
    keywords: ['parkir', 'motor', 'helm', 'pos satpam', 'gerbang'],
    latitude: -7.3151,
    longitude: 112.7262,
  ),
  CampusLocation(
    id: 'gazebo_ft',
    name: 'Gazebo Depan Gedung E1 FT Ketintang',
    campus: 'Ketintang',
    area: 'Taman Santai & Tempat Duduk Mahasiswa',
    keywords: ['gazebo', 'taman', 'e1', 'depan ft', 'tempat nongkrong'],
    latitude: -7.3154,
    longitude: 112.7271,
  ),

  // --- KAMPUS LIDAH WETAN ---
  CampusLocation(
    id: 'fbs_k10',
    name: 'Gedung K10 Fakultas Bahasa dan Seni (FBS)',
    campus: 'Lidah Wetan',
    area: 'Fakultas Bahasa & Seni • Gedung K10',
    keywords: ['fbs', 'k10', 'bahasa', 'seni', 'sastra', 'desain', 'musik'],
    latitude: -7.3022,
    longitude: 112.6754,
  ),
  CampusLocation(
    id: 'fip_o5',
    name: 'Gedung O5 Fakultas Ilmu Pendidikan (FIP)',
    campus: 'Lidah Wetan',
    area: 'Fakultas Ilmu Pendidikan • Gedung O5',
    keywords: ['fip', 'o5', 'pendidikan', 'pgsd', 'bk', 'paud'],
    latitude: -7.3033,
    longitude: 112.6749,
  ),
  CampusLocation(
    id: 'rektorat_lidah',
    name: 'Gedung Rektorat Baru Lidah Wetan',
    campus: 'Lidah Wetan',
    area: 'Kantor Pusat Pimpinan UNESA',
    keywords: ['rektorat baru', 'kantor rektor', 'lantai 1', 'lobi'],
    latitude: -7.3016,
    longitude: 112.6736,
  ),
  CampusLocation(
    id: 'danau_lidah',
    name: 'Area Danau & Jogging Track UNESA',
    campus: 'Lidah Wetan',
    area: 'Depan Rektorat Baru Lidah Wetan',
    keywords: ['danau', 'jogging', 'taman danau', 'dermaga', 'pinggir danau'],
    latitude: -7.3021,
    longitude: 112.6731,
  ),
  CampusLocation(
    id: 'gor_bima',
    name: 'GOR Bima & Lapangan Olahraga Lidah Wetan',
    campus: 'Lidah Wetan',
    area: 'Tribun Penonton, Loker, & Lapangan Basket/Futsal',
    keywords: ['gor', 'bima', 'futsal', 'basket', 'lapangan', 'olahraga', 'stadion'],
    latitude: -7.3039,
    longitude: 112.6725,
  ),
  CampusLocation(
    id: 'fik_u1',
    name: 'Gedung U1 Fakultas Ilmu Keolahragaan (FIK)',
    campus: 'Lidah Wetan',
    area: 'Fakultas Ilmu Keolahragaan dan Kesehatan',
    keywords: ['fik', 'fikk', 'olahraga', 'u1', 'senam', 'kolam renang'],
    latitude: -7.3034,
    longitude: 112.6719,
  ),
  CampusLocation(
    id: 'masjid_lidah',
    name: 'Masjid Baitul Muttaqin / Al-Ittihad Lidah Wetan',
    campus: 'Lidah Wetan',
    area: 'Masjid Kampus Lidah Wetan',
    keywords: ['masjid lidah', 'mushola', 'sholat', 'tempat wudhu'],
    latitude: -7.3014,
    longitude: 112.6727,
  ),
  CampusLocation(
    id: 'kantin_fbs',
    name: 'Kantin Kejujuran FBS Lidah Wetan',
    campus: 'Lidah Wetan',
    area: 'Kantin Belakang Gedung Seni Rupa',
    keywords: ['kantin fbs', 'kantin kejujuran', 'makan', 'minum'],
    latitude: -7.3026,
    longitude: 112.6758,
  ),
  CampusLocation(
    id: 'gkb_lidah',
    name: 'Gedung Kuliah Bersama (GKB) Lidah Wetan',
    campus: 'Lidah Wetan',
    area: 'Lantai 1-7 • Ruang Kuliah Umum Mahasiswa',
    keywords: ['gkb', 'kuliah bersama', 'ruang kelas', 'lantai 2', 'lantai 3'],
    latitude: -7.3029,
    longitude: 112.6741,
  ),
  CampusLocation(
    id: 'labschool_lidah',
    name: 'Kompleks Lab School UNESA Lidah Wetan',
    campus: 'Lidah Wetan',
    area: 'Sekolah Laboratorium UNESA',
    keywords: ['lab school', 'labschool', 'sd', 'smp', 'sma'],
    latitude: -7.3009,
    longitude: 112.6762,
  ),
];

/// Lokasi dinamis tambahan yang disinkronkan dari Firestore `campus_locations`.
List<CampusLocation> dynamicCampusLocations = [];

/// Fungsi Pencarian Cerdas Lokasi Kampus (gabungan Firestore + lokal).
List<CampusLocation> searchCampusLocations(String query) {
  final seen = <String>{};
  final combined = <CampusLocation>[];
  for (final loc in [...dynamicCampusLocations, ...unesaCampusLocations]) {
    if (seen.add(loc.name.toLowerCase())) {
      combined.add(loc);
    }
  }

  final q = query.trim().toLowerCase();
  if (q.isEmpty) return combined.take(6).toList();

  return combined.where((loc) {
    if (loc.name.toLowerCase().contains(q)) return true;
    if (loc.area.toLowerCase().contains(q)) return true;
    if (loc.campus.toLowerCase().contains(q)) return true;
    return loc.keywords.any((k) => k.toLowerCase().contains(q));
  }).toList();
}

/// Deteksi Otomatis Kampus dari Teks Bebas (Smart Scanner)
String detectCampusFromText(String text, {String fallbackCampus = 'Ketintang'}) {
  final lower = text.toLowerCase();

  // Deteksi Keyword Kampus Ketintang
  const ketintangKeys = [
    'ketintang',
    'ft',
    'feb',
    'fisipol',
    'fmipa',
    'vokasi',
    'e1',
    'e11',
    'g7',
    'c1',
    'baitul makmur',
    'teknik',
  ];
  for (final key in ketintangKeys) {
    if (lower.contains(key)) return 'Ketintang';
  }

  // Deteksi Keyword Kampus Lidah Wetan
  const lidahKeys = [
    'lidah',
    'fbs',
    'fip',
    'fik',
    'fikk',
    'fish',
    'danau',
    'gor bima',
    'bima',
    'k10',
    'o5',
    'u1',
    'al-ittihad',
    'lab school',
    'labschool',
  ];
  for (final key in lidahKeys) {
    if (lower.contains(key)) return 'Lidah Wetan';
  }

  return fallbackCampus;
}

/// Mengambil nama kampus induk dari pilihan di Location Command Palette.
String resolveCampusFromSelection(String selectedLocation) {
  final lower = selectedLocation.toLowerCase();
  if (lower.contains('(kampus magetan)')) return 'Magetan';
  if (lower.contains('(kampus lidah wetan)')) return 'Lidah Wetan';
  if (lower.contains('(kampus ketintang)')) return 'Ketintang';
  if (lower.contains('magetan')) {
    return 'Magetan';
  }
  if (lower.contains('lidah') ||
      lower.contains('gor') ||
      lower.contains('bima') ||
      lower.contains('danau') ||
      lower.contains('fbs') ||
      lower.contains('fip') ||
      lower.contains('fik') ||
      lower.contains('labschool') ||
      lower.contains('lab school')) {
    return 'Lidah Wetan';
  }
  return 'Ketintang';
}

/// Hasil pemetaan koordinat GPS terhadap hotspot/kampus UNESA terdekat.
class ResolvedGeoLocation {
  final double latitude;
  final double longitude;
  final String campus;
  final CampusLocation? nearestHotspot;
  final double distanceToCampusMeters;
  final bool isInsideCampus;
  final String displayLabel;
  final String? realAreaName;

  const ResolvedGeoLocation({
    required this.latitude,
    required this.longitude,
    required this.campus,
    required this.distanceToCampusMeters,
    required this.isInsideCampus,
    required this.displayLabel,
    this.nearestHotspot,
    this.realAreaName,
  });
}

/// Titik pusat masing-masing kampus UNESA (termasuk Kampus 5 Magetan).
const Map<String, List<double>> _campusAnchors = {
  'Ketintang': [-7.3149, 112.7284],
  'Lidah Wetan': [-7.3025, 112.6743],
  'Magetan': [-7.6486, 111.3347],
};

/// Menghitung jarak Haversine (dalam meter) antara dua koordinat.
double calculateDistanceMeters(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  const earthRadiusMeters = 6371000.0;
  final dLat = (lat2 - lat1) * math.pi / 180.0;
  final dLon = (lon2 - lon1) * math.pi / 180.0;
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180.0) *
          math.cos(lat2 * math.pi / 180.0) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusMeters * c;
}

/// Memetakan koordinat GPS real-time ke hotspot/kampus terdekat atau alamat area asli.
ResolvedGeoLocation resolveNearestLocation(
  double latitude,
  double longitude, {
  String? placemarkLabel,
  double hotspotRadiusMeters = 350.0,
  double campusRadiusMeters = 1500.0,
}) {
  CampusLocation? bestHotspot;
  double bestHotspotDist = double.infinity;

  for (final loc in unesaCampusLocations) {
    if (loc.latitude == null || loc.longitude == null) continue;
    final dist = calculateDistanceMeters(
      latitude,
      longitude,
      loc.latitude!,
      loc.longitude!,
    );
    if (dist < bestHotspotDist) {
      bestHotspotDist = dist;
      bestHotspot = loc;
    }
  }

  String nearestCampus = 'Ketintang';
  double nearestCampusDist = double.infinity;
  for (final entry in _campusAnchors.entries) {
    final dist = calculateDistanceMeters(
      latitude,
      longitude,
      entry.value[0],
      entry.value[1],
    );
    if (dist < nearestCampusDist) {
      nearestCampusDist = dist;
      nearestCampus = entry.key;
    }
  }

  if (bestHotspot != null && bestHotspotDist <= hotspotRadiusMeters) {
    final distLabel = '${bestHotspotDist.round()} m';
    return ResolvedGeoLocation(
      latitude: latitude,
      longitude: longitude,
      campus: bestHotspot.campus,
      nearestHotspot: bestHotspot,
      distanceToCampusMeters: bestHotspotDist,
      isInsideCampus: true,
      displayLabel: '${bestHotspot.name} ($distLabel)',
    );
  }

  if (nearestCampusDist <= campusRadiusMeters) {
    return ResolvedGeoLocation(
      latitude: latitude,
      longitude: longitude,
      campus: nearestCampus,
      nearestHotspot: bestHotspot,
      distanceToCampusMeters: nearestCampusDist,
      isInsideCampus: true,
      displayLabel: 'UNESA Kampus $nearestCampus',
    );
  }

  final cleanedArea = (placemarkLabel ?? '').trim();
  final areaText = cleanedArea.isNotEmpty
      ? cleanedArea
      : '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';

  return ResolvedGeoLocation(
    latitude: latitude,
    longitude: longitude,
    campus: nearestCampus,
    nearestHotspot: bestHotspot,
    distanceToCampusMeters: nearestCampusDist,
    isInsideCampus: false,
    realAreaName: areaText,
    displayLabel: areaText,
  );
}

/// Menggabungkan potongan alamat non-kosong secara unik (maks. 2 bagian agar ringkas).
String? formatGeoAreaLabel(List<String?> candidates) {
  final parts = <String>[];
  for (final raw in candidates) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) continue;
    final alreadyExists =
        parts.any((p) => p.toLowerCase() == clean.toLowerCase());
    if (!alreadyExists) {
      parts.add(clean);
      if (parts.length == 2) break;
    }
  }
  return parts.isEmpty ? null : parts.join(', ');
}

/// Mengekstrak nama wilayah ringkas dari respons reverse geocoding OpenStreetMap Nominatim.
String? extractAreaLabelFromNominatim(Map<String, dynamic> address) {
  final areaPart = address['suburb']?.toString() ??
      address['village']?.toString() ??
      address['neighbourhood']?.toString() ??
      address['city_district']?.toString() ??
      address['road']?.toString();
  final cityPart = address['city']?.toString() ??
      address['town']?.toString() ??
      address['county']?.toString() ??
      address['state_district']?.toString() ??
      address['state']?.toString();
  return formatGeoAreaLabel([areaPart, cityPart]);
}

/// Mendeteksi apakah pilihan lokasi adalah hotspot spesifik (mis. Kantin, Perpus, GKB)
/// alih-alih seluruh kampus utama.
String? resolveSelectedHotspotKey(String selectedLocation) {
  final lower = selectedLocation.toLowerCase();
  if (lower.contains('perpus')) return 'perpus';
  if (lower.contains('kantin') || lower.contains('food court') || lower.contains('pujasera')) {
    return 'kantin';
  }
  if (lower.contains('gkb') || lower.contains('kuliah bersama')) return 'gkb';
  if (lower.contains('gor') || lower.contains('bima') || lower.contains('olahraga')) return 'gor';
  if (lower.contains('masjid') || lower.contains('baitul makmur')) return 'masjid';
  if (lower.contains('parkir')) return 'parkir';
  return null;
}

/// Label singkat lokasi terpilih untuk header/banner statistik.
String formatLocationFilterLabel(
  String selectedLocation, {
  String? overrideCampus,
  bool ignoreHotspot = false,
}) {
  if (!ignoreHotspot && resolveSelectedHotspotKey(selectedLocation) != null) {
    return selectedLocation.trim();
  }
  return overrideCampus ?? resolveCampusFromSelection(selectedLocation);
}

/// Mengecek apakah sebuah laporan cocok dengan lokasi (kampus atau hotspot spesifik)
/// yang dipilih pengguna pada Location Command Palette.
bool matchesSelectedLocation(
  String selectedLocation, {
  required String campus,
  required String locationName,
  String? campusLocationId,
  String? overrideCampus,
  bool ignoreHotspot = false,
}) {
  final hotspotKey =
      ignoreHotspot ? null : resolveSelectedHotspotKey(selectedLocation);
  if (hotspotKey == null) {
    final targetCampus =
        (overrideCampus ?? resolveCampusFromSelection(selectedLocation))
            .toLowerCase();
    return campus.toLowerCase().contains(targetCampus);
  }

  final locLower = locationName.toLowerCase();
  final idLower = (campusLocationId ?? '').toLowerCase();
  switch (hotspotKey) {
    case 'perpus':
      return idLower.contains('perpus') || locLower.contains('perpus');
    case 'kantin':
      return idLower.contains('kantin') ||
          locLower.contains('kantin') ||
          locLower.contains('food court') ||
          locLower.contains('pujasera');
    case 'gkb':
      return idLower.contains('gkb') ||
          locLower.contains('gkb') ||
          locLower.contains('kuliah bersama');
    case 'gor':
      return idLower.contains('gor') ||
          locLower.contains('gor') ||
          locLower.contains('bima') ||
          locLower.contains('lapangan');
    case 'masjid':
      return idLower.contains('masjid') ||
          locLower.contains('masjid') ||
          locLower.contains('baitul makmur') ||
          locLower.contains('mushola');
    case 'parkir':
      return idLower.contains('parkir') || locLower.contains('parkir');
    default:
      return true;
  }
}

