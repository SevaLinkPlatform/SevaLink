import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:sevalink_app/core/themes/app_theme.dart';
import 'package:sevalink_app/providers/theme_provider.dart';
import 'package:sevalink_app/shared/widgets/seva_widgets.dart';

void main() {
  group('AppTheme & ThemeNotifier', () {
    test('lightTheme and darkTheme attach SevaLinkColors extension', () {
      final lightExt = AppTheme.lightTheme.extension<SevaLinkColors>();
      final darkExt = AppTheme.darkTheme.extension<SevaLinkColors>();

      expect(lightExt, isNotNull);
      expect(darkExt, isNotNull);
      expect(lightExt!.accent, const Color(0xFFD94111));
      expect(lightExt.bodyBg, const Color(0xFFF7F6F3));
      expect(darkExt!.bodyBg, const Color(0xFF161618));
    });

    test('ThemeNotifier toggles between light and dark mode', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(themeProvider), ThemeMode.light);
      await container.read(themeProvider.notifier).toggleTheme();
      expect(container.read(themeProvider), ThemeMode.dark);
      await container.read(themeProvider.notifier).setTheme(ThemeMode.light);
      expect(container.read(themeProvider), ThemeMode.light);
    });
  });

  group('Shared SevaLink UI Kit widgets', () {
    testWidgets('SevaStatusBadge.fromStatus formats status cleanly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                SevaStatusBadge.fromStatus('VERIFIED'),
                SevaStatusBadge.fromStatus('IN_PROGRESS'),
                SevaStatusBadge.fromStatus('CANCELLED'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('In progress'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
    });

    testWidgets('SevaButton invokes callback and disables while loading', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                SevaButton(label: 'Submit quote', onPressed: () => taps++),
                SevaButton(label: 'Saving', loading: true, onPressed: () => taps++),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Submit quote'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 1);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('SevaBottomNavBar renders client & worker tabs and triggers onTap', (tester) async {
      int? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            bottomNavigationBar: SevaBottomNavBar.worker(
              currentIndex: 0,
              onTap: (i) => selected = i,
              unreadChat: 3,
            ),
          ),
        ),
      );

      expect(find.text('Feed'), findsOneWidget);
      expect(find.text('My jobs'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      await tester.tap(find.text('My jobs'));
      await tester.pumpAndSettle();
      expect(selected, 1);
    });

    testWidgets('SevaEmptyState renders action button and triggers callback', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SevaEmptyState(
              icon: LucideIcons.briefcase,
              title: 'No jobs found',
              message: 'Try adjusting your filters.',
              actionLabel: 'Retry',
              onAction: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('No jobs found'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(retried, isTrue);
    });

    testWidgets('Shared widgets do not overflow on 320px width at 1.35x text scale', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.35),
            ),
            child: Scaffold(
              appBar: const SevaAppBar(
                title: 'Very long screen title that should truncate cleanly',
                subtitle: 'Long location subtitle in Colombo District, Sri Lanka',
                showBack: true,
              ),
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SevaButton(
                            label: 'Message worker now',
                            icon: LucideIcons.messageSquare,
                            onPressed: () {},
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SevaButton(
                            label: 'View quote details',
                            variant: SevaButtonVariant.secondary,
                            onPressed: () {},
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Flexible(
                          child: SevaStatusBadge(
                            label: 'Extremely long trade category status label',
                            tone: SevaStatusTone.positive,
                            icon: LucideIcons.checkCircle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: SevaBottomNavBar.worker(
                currentIndex: 1,
                onTap: (_) {},
                unreadChat: 12,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(SevaBottomNavBar)).height, lessThan(100));
    });
  });
}
