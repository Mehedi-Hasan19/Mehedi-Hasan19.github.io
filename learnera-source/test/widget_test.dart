import 'package:flutter_test/flutter_test.dart';
import 'package:learnera/main.dart';

void main() {
  testWidgets('Learnera loads', (tester) async {
    await tester.pumpWidget(const LearneraApp());
    expect(find.text('Learnera'), findsWidgets);
  });
}
