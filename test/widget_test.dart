import 'package:flutter_test/flutter_test.dart';
import 'package:findit_campus/main.dart';
import 'package:findit_campus/services/auth_service.dart';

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
    });
  });
}
