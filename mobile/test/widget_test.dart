import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/config/build_environment.dart';
import 'package:interngo_mobile/main.dart';

void main() {
  testWidgets('opens the public job browser in development', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appEnvironmentProvider.overrideWithValue(AppEnvironment.development),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('InternGo'), findsOneWidget);
    expect(find.text('Chọn lĩnh vực'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);
  });

  testWidgets('opens the public job browser in production without auth setup', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appEnvironmentProvider.overrideWithValue(AppEnvironment.production),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('InternGo'), findsOneWidget);
    expect(find.text('Chọn lĩnh vực'), findsOneWidget);
    expect(find.text('Kiểm tra kết nối API'), findsNothing);
  });
}
