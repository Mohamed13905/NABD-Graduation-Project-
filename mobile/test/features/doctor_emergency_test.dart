import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/features/review/data/review_repository.dart';
import 'package:nabd_mobile/features/review/presentation/review_page.dart';

import '../harness.dart';
import 'review_flow_test.dart' show signInAs;

void main() {
  setUpAll(prepareFonts);

  testWidgets('a doctor hears of an emergency on any page and can open it', (tester) async {
    await openApp(tester, clinicSlug: 'nabd', before: (s) => s.setLanguage('en'), scale: 1.5);
    await signInAs(tester, 'sara@nabd.test');
    final reviews = tester.element(find.byType(Scaffold).first).read<ReviewRepository>();
    final id = (await tester.runAsync(reviews.list))!.first.conversationId;
    reviews.refresh(emergencyId: id);
    await settle(tester);
    expect(find.text('Emergency in your specialty'), findsOneWidget);
    await tap(tester, find.text('Open the review'));
    expect(find.text('Emergency in your specialty'), findsNothing);
    expect(find.byType(ReviewPage), findsOneWidget);

    // The same conversation can raise the alert again later.
    reviews.refresh(emergencyId: id);
    await settle(tester);
    await tap(tester, find.text('Later'));
    expect(find.byType(ReviewPage), findsOneWidget);
  });
}
