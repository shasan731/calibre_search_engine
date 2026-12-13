import 'package:flutter_test/flutter_test.dart';
import 'package:calibre_search_engine/main.dart';
import 'package:calibre_search_engine/app_controller.dart';

void main() {
  testWidgets('app renders loading state', (tester) async {
    await tester.pumpWidget(CalibreApp(controller: AppController()));
    expect(find.text('Calibre Search'), findsOneWidget);
    expect(find.byType(CalibreApp), findsOneWidget);
  });
}
