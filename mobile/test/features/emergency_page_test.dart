import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/contracts/care_dtos.dart';
import 'package:nabd_mobile/features/triage/presentation/emergency.dart';

import '../harness.dart';
import 'triage_repository_test.dart' show conversationJson;

/// Opens the alert over the app at a chosen moment. The demo ENT doctor works Sunday to Thursday, 10:00 to 18:00 in Cairo.
Future<void> alertAt(WidgetTester tester, DateTime now, {String specialty = 'ent'}) async {
  await openApp(tester, clinicSlug: 'nabd', before: (s) => s.setLanguage('en'));
  final conversation = ConversationDto.fromJson({
    ...conversationJson(status: 'pending_doctor_review', isEmergency: true),
    'specialtyKey': specialty,
  });
  final navigator = Navigator.of(tester.element(find.byType(Scaffold).first));
  navigator
      .push(
        MaterialPageRoute<void>(
          builder: (_) => EmergencyPage(conversation: conversation, now: now),
        ),
      )
      .ignore();
  await settle(tester);
}

void main() {
  setUpAll(prepareFonts);

  testWidgets('at 2 a.m. it says the clinic is closed, and offers only 123', (tester) async {
    await alertAt(tester, DateTime.utc(2027, 1, 4));
    expect(find.text('Call 123'), findsOneWidget);
    expect(find.textContaining('ENT is closed now and opens on'), findsOneWidget);
    expect(find.textContaining('10:00'), findsOneWidget);
    expect(find.text('Call the clinic'), findsNothing);
  });

  testWidgets('in working hours the clinic’s number comes after 123', (tester) async {
    await alertAt(tester, DateTime.utc(2027, 1, 4, 9));
    expect(find.textContaining('ENT is open now'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Call 123')).dy, lessThan(tester.getTopLeft(find.text('Call the clinic')).dy));
  });

  testWidgets('without known hours it still says not to wait', (tester) async {
    await alertAt(tester, DateTime.utc(2027, 1, 4, 9), specialty: 'unknown');
    expect(find.text('Call 123'), findsOneWidget);
    expect(find.text('No working hours are listed for ENT. Do not wait for it.'), findsOneWidget);
  });
}
