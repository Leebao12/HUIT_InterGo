import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/app/theme.dart';
import 'package:interngo_mobile/app/theme_provider.dart';
import 'package:interngo_mobile/core/widgets/app_motion.dart';
import 'package:interngo_mobile/core/widgets/app_skeletons.dart';

void main() {
  test('InternGoTheme provides light and dark InternGoColors extensions', () {
    final lightExt = InternGoTheme.light.extension<InternGoColors>();
    final darkExt = InternGoTheme.dark.extension<InternGoColors>();

    expect(lightExt, isNotNull);
    expect(darkExt, isNotNull);
    expect(lightExt!.brightness, Brightness.light);
    expect(darkExt!.brightness, Brightness.dark);
    expect(lightExt.background, isNot(equals(darkExt.background)));
    expect(lightExt.surfaceCard, isNot(equals(darkExt.surfaceCard)));
    expect(lightExt.textPrimary, isNot(equals(darkExt.textPrimary)));
  });

  testWidgets('ThemeToggleButton switches between light and dark mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: InternGoTheme.light,
              darkTheme: InternGoTheme.dark,
              themeMode: mode,
              home: Scaffold(
                appBar: AppBar(actions: const [ThemeToggleButton()]),
                body: Builder(
                  builder: (context) => Text(
                    context.isDarkMode ? 'DARK' : 'LIGHT',
                    style: TextStyle(color: context.appColors.textPrimary),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('LIGHT'), findsOneWidget);
    await tester.tap(find.byType(ThemeToggleButton));
    await tester.pumpAndSettle();
    expect(find.text('DARK'), findsOneWidget);
  });

  testWidgets('Modern skeleton loaders render cleanly in Dark theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: InternGoTheme.light,
        darkTheme: InternGoTheme.dark,
        themeMode: ThemeMode.dark,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                AppRefreshBar(),
                ButtonLoadingDots(),
                FadeSlideIn(child: Text('Animated')),
                JobListSkeleton(itemCount: 2),
                DetailPageSkeleton(),
                ConversationListSkeleton(itemCount: 2),
                ChatThreadSkeleton(),
                DashboardSkeleton(),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Animated'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
