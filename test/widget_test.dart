import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:findit_campus/main.dart';
import 'package:findit_campus/core/campus_locations.dart';
import 'package:findit_campus/services/auth_service.dart';
import 'package:findit_campus/services/cloudinary_service.dart';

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
}
