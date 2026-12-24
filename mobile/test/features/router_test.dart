import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/app/router.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';

void main() {
  test('Smart Physical Therapy opens only for those who may use it', () {
    String? go(UserRole role, String location, {bool can = false}) =>
        redirectFor(role: role, hasClinic: true, location: location, canUsePhysicalTherapy: can);
    expect(go(UserRole.patient, '/patient/physio'), '/patient');
    expect(go(UserRole.patient, '/patient/physio/1'), '/patient');
    expect(go(UserRole.doctor, '/doctor/physio/prescribe'), '/doctor');
    expect(go(UserRole.patient, '/patient/physio', can: true), isNull);
    expect(go(UserRole.patient, '/doctor/physio', can: true), '/patient');
    expect(go(UserRole.doctor, '/doctor/physio', can: true), isNull);
  });

  test('each role stays under its own home', () {
    String? go(UserRole role, String to) => redirectFor(role: role, hasClinic: true, location: to);
    expect(go(UserRole.patient, '/patient/triage'), isNull);
    expect(go(UserRole.patient, '/doctor'), '/patient');
    expect(go(UserRole.patient, '/patients'), '/patient');
    expect(go(UserRole.doctor, '/patient/triage'), '/doctor');
    expect(go(UserRole.doctor, '/login'), '/doctor');
    expect(go(UserRole.admin, '/doctor'), '/staff');
    expect(go(UserRole.platformAdmin, '/patient'), '/staff');
  });

  test('visitors choose a clinic, then sign in', () {
    String? go(String to, {required bool clinic}) => redirectFor(role: null, hasClinic: clinic, location: to);
    expect(go('/login', clinic: false), '/clinic');
    expect(go('/clinic', clinic: false), isNull);
    expect(go('/patient', clinic: true), '/login');
    expect(go('/register', clinic: true), isNull);
    expect(redirectFor(role: null, hasClinic: false, hasSeenWelcome: false, location: '/login'), '/welcome');
    expect(redirectFor(role: UserRole.patient, hasClinic: true, hasSeenWelcome: false, location: '/patient'), isNull);
  });
}
