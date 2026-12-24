import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/widgets/auto_text.dart';

void main() {
  test('text runs in the direction of its own language', () {
    expect(directionOf('اشرب الماء'), TextDirection.rtl);
    expect(directionOf('Drink water'), TextDirection.ltr);
    expect(directionOf(' '), isNull);
  });

  test('joined facts are isolated from each other', () {
    expect(joinFacts(['نبض AI', '20:08']), '\u2068نبض AI\u2069 · \u206820:08\u2069');
  });
}
