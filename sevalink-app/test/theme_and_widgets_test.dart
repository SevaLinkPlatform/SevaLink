import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:sevalink_app/core/themes/app_theme.dart';
import 'package:sevalink_app/providers/theme_provider.dart';
import 'package:sevalink_app/shared/widgets/seva_widgets.dart';

void main() {
  group('AppTheme & ThemeNotifier', () {
    test('lightTheme and darkTheme attach v5 SevaLinkColors extension', () {
      final lightExt = AppTheme.lightTheme.extension<SevaLinkColors>();
      final darkExt = AppTheme.darkTheme.extension<SevaLinkColors>();

      expect(lightExt, isNotNull);
      expect(darkExt, isNotNull);
      expect(lightExt!.accent, const Color(0xFFD94111));
      expect(lightExt.bodyBg, const Color(0xFFF3EFE8));
      expect(lightExt.canopyBg, const Color(0xFF1C1917));
      expect(lightExt.copper, const Color(0xFFE86F2C));
      expect(lightExt.surface2, const Color(0xFFFAF8F4));
      expect(lightExt.insetWell, const Color(0xFFEAE4DA));
      expect(lightExt.border, const Color(0xFFDFD8CC));

      expect(darkExt!.bodyBg, const Color(0xFF111113));
      expect(darkExt.cardBg, const Color(0xFF1B1B1F));
      expect(darkExt.canopyBg, const Color(0xFF171514));
      expect(darkExt.accent, const Color(0xFFE85A2C));
      expect(darkExt.copper, const Color(0xFFF28749));
      expect(darkExt.border, const Color(0xFF2D2D34));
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

    testWidgets('SevaBottomNavBar renders floating dock < 96px and triggers onTap', (tester) async {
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
      expect(tester.getSize(find.byType(SevaBottomNavBar)).height, lessThan(96));

      await tester.tap(find.text('My jobs'));
      await tester.pumpAndSettle();
      expect(selected, 1);
    });

    testWidgets('SevaHoldButton ignores 200ms tap and fires once on 900ms hold', (tester) async {
      var confirmedCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: SevaHoldButton(
                label: 'Hold to accept job',
                holdingLabel: 'Confirming...',
                icon: LucideIcons.checkCircle,
                onConfirmed: () => confirmedCount++,
              ),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(SevaHoldButton));

      // Short 200ms tap must cancel and NOT fire.
      final shortGesture = await tester.startGesture(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await shortGesture.up();
      await tester.pumpAndSettle();
      expect(confirmedCount, 0);

      // Continuous 900ms hold must fire exactly once.
      final longGesture = await tester.startGesture(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(confirmedCount, 1);
      await longGesture.up();
      await tester.pumpAndSettle();
      expect(confirmedCount, 1);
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

    testWidgets('Shared widgets and SevaCanopyHeader do not overflow on 320px at 1.35x text scale', (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 720),
              textScaler: TextScaler.linear(1.35),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SevaCanopyHeader(
                      greeting: 'Good morning, Kasun Perera — ready for today',
                      subtitle: 'Colombo 05 technician schedule and live nearby jobs',
                      locationLabel: 'Colombo 05, Havelock Town District',
                      onLocationTap: () {},
                      notificationCount: 12,
                      onNotificationTap: () {},
                      overlappingBottom: SevaCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              child: SevaTradeTile(
                                item: SevaTradeCatalog.all.first,
                                selected: true,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SevaTradeTile(
                                item: SevaTradeCatalog.all[4],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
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
                          const SevaHoldButton(
                            label: 'Hold to confirm completion with long label',
                            onConfirmed: _noop,
                          ),
                          const SizedBox(height: 12),
                          const Row(
                            children: [
                              Flexible(
                                child: SevaStatusBadge(
                                  label: 'Extremely long trade category status label',
                                  tone: SevaStatusTone.positive,
                                  icon: LucideIcons.checkCircle,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const SevaIllustration.onsiteWork(height: 100),
                        ],
                      ),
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
      expect(tester.getSize(find.byType(SevaBottomNavBar)).height, lessThan(96));
    });
  });
}

void _noop() {}
