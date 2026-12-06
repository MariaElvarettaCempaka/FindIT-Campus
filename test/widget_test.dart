import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:findit_campus/main.dart';
import 'package:findit_campus/core/campus_locations.dart';
import 'package:findit_campus/models/report_item_model.dart';
import 'package:findit_campus/screens/post/post_report_screen.dart';
import 'package:findit_campus/screens/search/search_screen.dart';
import 'package:findit_campus/services/category_service.dart';
import 'package:findit_campus/services/auth_service.dart';
import 'package:findit_campus/services/cloudinary_service.dart';
import 'package:findit_campus/services/notification_service.dart';
import 'package:findit_campus/widgets/location_command_palette.dart';

void main() {
  testWidgets('FindIT Campus smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const FindITCampusApp());
    expect(find.byType(FindITCampusApp), findsOneWidget);
    // Majukan timer splash screen agar timer selesai dengan bersih
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pump(const Duration(milliseconds: 2500));
  });

  group('UserModel & AuthService nama panggilan', () {
    test('sapaan memprioritaskan namaPanggilan lalu fallback kata pertama nama', () {
      const userWithNickname = UserModel(
        uid: 'u1',
        nama: 'Farrel Farica Firjaturazza',
        namaPanggilan: 'Rell',
        email: 'farrel@unesa.ac.id',
        whatsapp: '81234567890',
      );
      expect(userWithNickname.sapaan, 'Rell');

      const legacyUser = UserModel(
        uid: 'u2',
        nama: 'Rani Putri Maharani',
        email: 'rani@unesa.ac.id',
        whatsapp: '81234567890',
      );
      expect(legacyUser.sapaan, 'Rani');

      const emptyUser = UserModel(
        uid: 'u3',
        nama: '',
        email: 'anon@unesa.ac.id',
        whatsapp: '',
      );
      expect(emptyUser.sapaan, 'Mahasiswa UNESA');
    });

    test('fromMap dan toMap menyimpan serta membaca namaPanggilan', () {
      final model = UserModel.fromMap('u4', {
        'nama': 'Maria Elvaretta',
        'namaPanggilan': 'Maria',
        'email': 'maria@unesa.ac.id',
        'whatsapp': '8123456789',
      });
      expect(model.namaPanggilan, 'Maria');
      expect(model.toMap()['namaPanggilan'], 'Maria');
    });

    test('register dan updateProfile memicu listener real-time untuk displaySapaan', () async {
      int notifications = 0;
      void listener() => notifications++;
      AuthService.instance.addListener(listener);
      addTearDown(() => AuthService.instance.removeListener(listener));

      await AuthService.instance.register(
        nama: 'Rani Putri Maharani',
        namaPanggilan: 'Rani',
        email: 'rani.test@unesa.ac.id',
        password: 'password123',
        whatsapp: '81234567890',
      );
      expect(AuthService.instance.displaySapaan, 'Rani');
      expect(notifications, greaterThanOrEqualTo(1));

      await AuthService.instance.updateProfile(
        nama: 'Rani Putri Maharani',
        namaPanggilan: 'Nini',
        whatsapp: '81234567890',
        peran: 'Mahasiswa',
      );
      expect(AuthService.instance.displaySapaan, 'Nini');

      await AuthService.instance.signInAsGuest();
      expect(AuthService.instance.isGuest, isTrue);
      expect(AuthService.instance.isLoggedIn, isFalse);
      expect(AuthService.instance.displaySapaan, 'Tamu UNESA');
    });
  });

  group('CloudinaryService validasi & kompresi', () {
    test('validasi ekstensi dan batas ukuran profil (2 MB) serta laporan (5 MB)', () {
      final jpg = XFile('foto.jpg');
      final gif = XFile('anim.gif');

      expect(
        CloudinaryService.validateImageFile(jpg, 1024 * 1024),
        isNull,
      );
      expect(
        CloudinaryService.validateImageFile(
          jpg,
          3 * 1024 * 1024,
          maxFileSize: CloudinaryService.maxProfileFileSizeInBytes,
        ),
        contains('2 MB'),
      );
      expect(
        CloudinaryService.validateImageFile(
          jpg,
          3 * 1024 * 1024,
          maxFileSize: CloudinaryService.maxReportFileSizeInBytes,
        ),
        isNull,
      );
      expect(
        CloudinaryService.validateImageFile(
          jpg,
          6 * 1024 * 1024,
          maxFileSize: CloudinaryService.maxReportFileSizeInBytes,
        ),
        contains('5 MB'),
      );
      expect(CloudinaryService.validateImageFile(gif, 1024), contains('PNG'));
    });

    test('transformasi kompresi membedakan foto profil dan foto laporan', () {
      const raw = 'https://res.cloudinary.com/igxzr7cc/image/upload/v123/sample.jpg';
      final profileUrl = CloudinaryService.getOptimizedImageUrl(raw, isProfileAvatar: true);
      final reportUrl = CloudinaryService.getOptimizedImageUrl(raw, isProfileAvatar: false);

      expect(profileUrl, contains('c_fill,g_face,w_400,h_400,q_auto,f_auto'));
      expect(reportUrl, contains('c_limit,w_1280,h_1280,q_auto,f_auto'));
      expect(reportUrl, isNot(contains('g_face')));
    });
  });

  group('CampusLocations filter hotspot & kampus', () {
    test('filter hotspot Kantin hanya menampilkan laporan di Kantin/Food Court', () {
      expect(
        matchesSelectedLocation(
          'Kantin Pusat & Food Court',
          campus: 'Ketintang',
          locationName: 'Kantin Pusat & Food Court Ketintang',
          campusLocationId: 'kantin_ketintang',
        ),
        isTrue,
      );
      expect(
        matchesSelectedLocation(
          'Kantin Pusat & Food Court',
          campus: 'Ketintang',
          locationName: 'Gedung E1 FT Lantai 2',
          campusLocationId: 'ft_e1',
        ),
        isFalse,
      );
      expect(
        matchesSelectedLocation(
          'UNESA Kampus Ketintang, Surabaya',
          campus: 'Ketintang',
          locationName: 'Gedung E1 FT Lantai 2',
        ),
        isTrue,
      );
    });
  });

  group('ReportItemModel konversi FoundDetailScreen (Orang 4)', () {
    test('toFoundItemMap menyertakan id, userId, statusLabel, dan isCompleted', () {
      final model = ReportItemModel(
        id: 'rep_99',
        userId: 'uid_ayu',
        title: 'Piala Lomba',
        category: 'Lainnya',
        location: 'Kantin Pusat Ketintang',
        campus: 'Ketintang',
        date: '29 Nov 2026',
        timeAgo: '10 menit lalu',
        timeSession: 'Siang (11.00 - 15.00)',
        description: 'Piala warna emas',
        reporterName: 'Ayu Artha',
        reporterPhone: '08123456789',
        isLost: false,
        status: 'Selesai',
        resolvedDate: '29 Nov 2026',
      );

      final map = model.toFoundItemMap();
      expect(map['id'], 'rep_99');
      expect(map['userId'], 'uid_ayu');
      expect(map['status'], 'Selesai');
      expect(map['statusLabel'], 'Selesai');
      expect(map['isCompleted'], isTrue);
      expect(map['timeSession'], 'Siang (11.00 - 15.00)');
    });
  });

  group('CampusLocations GPS real-time resolver', () {
    test('koordinat dekat Perpustakaan Ketintang mendeteksi hotspot dan kampus Ketintang', () {
      final resolved = resolveNearestLocation(-7.31505, 112.72775);
      expect(resolved.isInsideCampus, isTrue);
      expect(resolved.campus, 'Ketintang');
      expect(resolved.nearestHotspot?.id, 'perpus_ketintang');
      expect(resolveCampusFromSelection(resolved.displayLabel), 'Ketintang');
      expect(resolveSelectedHotspotKey(resolved.displayLabel), 'perpus');
    });

    test('koordinat dekat GOR Bima mendeteksi hotspot dan kampus Lidah Wetan', () {
      final resolved = resolveNearestLocation(-7.30395, 112.67255);
      expect(resolved.isInsideCampus, isTrue);
      expect(resolved.campus, 'Lidah Wetan');
      expect(resolved.nearestHotspot?.id, 'gor_bima');
      expect(resolveCampusFromSelection(resolved.displayLabel), 'Lidah Wetan');
      expect(resolveSelectedHotspotKey(resolved.displayLabel), 'gor');
    });

    test('koordinat di luar radius kampus memakai placemark asli tanpa embel-embel kampus', () {
      final resolved = resolveNearestLocation(
        -7.3600,
        112.7300,
        placemarkLabel: 'Waru, Sidoarjo',
      );
      expect(resolved.isInsideCampus, isFalse);
      expect(resolved.campus, 'Ketintang');
      expect(resolved.displayLabel, 'Waru, Sidoarjo');
      expect(
        matchesSelectedLocation(
          resolved.displayLabel,
          campus: 'Ketintang',
          locationName: 'Gedung E1 FT',
          overrideCampus: resolved.campus,
          ignoreHotspot: true,
        ),
        isTrue,
      );
    });

    test('extractAreaLabelFromNominatim memformat nama kecamatan dan kota dengan ringkas', () {
      expect(
        extractAreaLabelFromNominatim({
          'suburb': 'Rungkut',
          'city': 'Surabaya',
          'state': 'Jawa Timur',
        }),
        'Rungkut, Surabaya',
      );
      expect(
        extractAreaLabelFromNominatim({
          'village': 'Ketintang',
          'city': 'Surabaya',
        }),
        'Ketintang, Surabaya',
      );
    });
  });

  group('NotificationService real-time builder & timeline', () {
    test('resolveTimeSection dan formatTimeAgo mengelompokkan hari dengan akurat', () {
      final now = DateTime(2026, 11, 29, 18, 0);
      expect(
        NotificationService.resolveTimeSection(
          DateTime(2026, 11, 29, 17, 45),
          now: now,
        ),
        'HARI INI',
      );
      expect(
        NotificationService.formatTimeAgo(
          DateTime(2026, 11, 29, 17, 45),
          now: now,
        ),
        '15 menit lalu',
      );
      expect(
        NotificationService.resolveTimeSection(
          DateTime(2026, 11, 28, 14, 15),
          now: now,
        ),
        'KEMARIN',
      );
      expect(
        NotificationService.resolveTimeSection(
          DateTime(2026, 11, 25, 10, 0),
          now: now,
        ),
        'PEKAN LALU',
      );
    });

    test('buildNotificationsFromReports menghasilkan notifikasi riil, readIds, dan dismissedIds', () {
      final now = DateTime(2026, 11, 29, 18, 0);
      final userReportOld = ReportItemModel(
        id: 'rep_u1',
        userId: 'u_me',
        title: 'KTM UNESA',
        category: 'KTM',
        location: 'Perpustakaan Pusat',
        campus: 'Ketintang',
        date: '27 Nov 2026',
        timeAgo: '2 hari lalu',
        timeSession: 'Siang (11.00 - 15.00)',
        description: 'Kartu hilang',
        reporterName: 'Farrel',
        reporterPhone: '08123',
        isLost: true,
        isOwner: true,
        status: 'Dalam Proses',
        createdAt: DateTime(2026, 11, 27, 15, 0),
      );

      final foundCampusSpot = ReportItemModel(
        id: 'rep_f1',
        userId: 'u_other',
        title: 'Kunci Motor',
        category: 'Kunci',
        location: 'Parkir FT',
        campus: 'Ketintang',
        date: '29 Nov 2026',
        timeAgo: '20 menit lalu',
        timeSession: 'Sore (15.00 - 18.00)',
        description: 'Dititipkan ke satpam',
        reporterName: 'Budi',
        reporterPhone: '08129',
        isLost: false,
        isOwner: false,
        storageType: 'satpam',
        storageLabel: 'Pos Satpam FT',
        createdAt: DateTime(2026, 11, 29, 17, 40),
      );

      final notifs = NotificationService.buildNotificationsFromReports(
        userReports: [userReportOld],
        campusFoundReports: [foundCampusSpot],
        readIds: {'campus_spot_rep_f1'},
        dismissedIds: {'my_active_rep_u1'},
        now: now,
      );

      // my_active_rep_u1 ter-dismiss, tersisa pengingat >= 2 hari & broadcast pos satpam
      expect(notifs.length, 2);
      expect(notifs.first.id, 'campus_spot_rep_f1');
      expect(notifs.first.isRead, isTrue);
      expect(notifs.first.category, AppNotificationCategory.campusBroadcast);
      expect(notifs.last.id, 'my_reminder_rep_u1');
      expect(notifs.last.isRead, isFalse);
      expect(notifs.last.timeSection, 'PEKAN LALU');
    });
  });

  group('SearchScreen mergeRecentSearchQuery', () {
    test('menempatkan query terbaru di depan, dedup case-insensitive, dan batasi 8 item', () {
      final initial = ['KTM', 'Kunci', 'Dompet', 'Charger', 'Payung', 'Jaket', 'Botol', 'Helm'];
      final updated = mergeRecentSearchQuery(initial, '  kunci  ');
      expect(updated.first, 'kunci');
      expect(updated.length, 8);
      expect(updated.where((e) => e.toLowerCase() == 'kunci').length, 1);

      final added = mergeRecentSearchQuery(initial, 'Kacamata');
      expect(added.first, 'Kacamata');
      expect(added.length, 8);
      expect(added.contains('Helm'), isFalse);

      expect(mergeRecentSearchQuery(initial, '   '), initial);
    });
  });

  group('LocationCommandPalette shouldCountReportForLocation', () {
    test('memfilter hitungan sesuai konteks Beranda (hilang) dan Ditemukan (temuan)', () {
      final lostActive = {'status': 'Dalam Proses', 'isLost': true};
      final foundActive = {'status': 'Dalam Proses', 'isLost': false};
      final lostResolved = {'status': 'Selesai', 'isLost': true};

      expect(shouldCountReportForLocation(lostActive, filterIsLost: true), isTrue);
      expect(shouldCountReportForLocation(foundActive, filterIsLost: true), isFalse);

      expect(shouldCountReportForLocation(lostActive, filterIsLost: false), isFalse);
      expect(shouldCountReportForLocation(foundActive, filterIsLost: false), isTrue);

      expect(shouldCountReportForLocation(lostActive, filterIsLost: null), isTrue);
      expect(shouldCountReportForLocation(foundActive, filterIsLost: null), isTrue);
      expect(shouldCountReportForLocation(lostResolved, filterIsLost: null), isFalse);
    });
  });

  group('PostReportScreen mergeCustomCategory', () {
    test('menyisipkan kategori kustom sebelum Lainnya dan menghindari duplikat', () {
      const base = ['Dompet', 'HP', 'Kunci', 'KTM', 'Lainnya'];
      final added = mergeCustomCategory(base, '  tumbler ');
      expect(added, ['Dompet', 'HP', 'Kunci', 'KTM', 'Tumbler', 'Lainnya']);

      final dup = mergeCustomCategory(added, 'TUMBLER');
      expect(dup, added);
    });
  });

  group('CategoryService normalisasi, auto-replace Enter, & Top N aktif', () {
    test('normalizeCategoryLabel merapikan Title Case dan menjaga akronim HP/KTM', () {
      expect(normalizeCategoryLabel('  dompet kulit  '), 'Dompet Kulit');
      expect(normalizeCategoryLabel('hp'), 'HP');
      expect(normalizeCategoryLabel('ktm'), 'KTM');
    });

    test('resolveCategoryOnEnter otomatis memperbaiki prefix dan typo saat Enter', () {
      const known = ['Dompet', 'Tumbler', 'HP', 'Kunci', 'KTM'];
      expect(resolveCategoryOnEnter('tumb', known), 'Tumbler');
      expect(resolveCategoryOnEnter('tumblerr', known), 'Tumbler');
      expect(resolveCategoryOnEnter('dmopet', known), 'Dompet');
      expect(resolveCategoryOnEnter('kacamata baru', known), 'Kacamata Baru');
    });

    test('buildTopActiveCategories hanya mengambil kategori laporan aktif terpopuler', () {
      ReportItemModel makeItem(String id, String cat, {bool done = false}) =>
          ReportItemModel(
            id: id,
            userId: 'u1',
            title: 'Barang $id',
            category: cat,
            location: 'Ketintang',
            campus: 'Ketintang',
            date: '04 Des 2026',
            timeAgo: '1m lalu',
            description: '-',
            reporterName: 'User',
            reporterPhone: '081234567890',
            status: done ? 'Selesai' : 'Dalam Proses',
          );

      final reports = [
        makeItem('1', 'Tumbler'),
        makeItem('2', 'tumbler'),
        makeItem('3', 'Dompet'),
        makeItem('4', 'Payung', done: true), // selesai: tidak masuk filter aktif
      ];
      expect(buildTopActiveCategories(reports), ['Semua', 'Tumbler', 'Dompet', 'Lainnya']);
    });
  });
}
