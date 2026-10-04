import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevalink_app/core/themes/app_theme.dart';
import 'package:sevalink_app/features/chat/screens/chat_screen.dart';
import 'package:sevalink_app/shared/widgets/seva_widgets.dart';

Widget _wrapNarrow(Widget child, {ThemeData? theme}) {
  return ProviderScope(
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 740),
          textScaler: TextScaler.linear(1.35),
        ),
        child: child,
      ),
    ),
  );
}

void main() {
  group('v5 redesign flows at 320px @ 1.35x text scale', () {
    testWidgets('SevaCanopyHeader, 8 trade tiles, and floating dock stay overflow-free',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var navIndex = 0;
      await tester.pumpWidget(
        _wrapNarrow(
          StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      SevaCanopyHeader(
                        greeting: 'Good evening, Manusha',
                        subtitle: 'Trusted specialists for every home need',
                        locationLabel: 'Colombo 05 · Havelock Town',
                        onLocationTap: () {},
                        notificationCount: 12,
                        onNotificationTap: () {},
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: GridView.count(
                          crossAxisCount: 4,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.72,
                          children: SevaTradeCatalog.all
                              .map(
                                (item) => SevaTradeTile(
                                  item: item,
                                  selected: item.key == 'electrician',
                                  onTap: () {},
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SevaHoldButton(
                          label: 'Hold to confirm specialist arrival',
                          onConfirmed: () {},
                        ),
                      ),
                    ],
                  ),
                ),
                bottomNavigationBar: SevaBottomNavBar.client(
                  currentIndex: navIndex,
                  unreadChat: 3,
                  onTap: (i) => setState(() => navIndex = i),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(SevaBottomNavBar)).height,
        lessThan(96),
      );
      expect(find.text('Electrician'), findsOneWidget);
      expect(find.text('Technician'), findsOneWidget);
    });

    testWidgets('ChatScreen renders pinned job context strip and quick replies cleanly',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapNarrow(
          const ChatScreen(
            otherUserId: 99,
            otherUserName: 'Kasun Perera',
            jobTitle: 'Main distribution board rewiring',
            jobBudget: 'Rs. 3,500 – 5,000',
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.text('Main distribution board rewiring'), findsOneWidget);
      expect(find.text('Rs. 3,500 – 5,000'), findsOneWidget);
      expect(find.text('On my way'), findsOneWidget);
      expect(find.text('Arrived at location'), findsOneWidget);
    });

    testWidgets('Dark theme renders SevaCanopyHeader and SevaTradeTile cleanly',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapNarrow(
          Scaffold(
            body: Column(
              children: [
                SevaCanopyHeader(
                  greeting: 'Good morning, Kasun',
                  subtitle: 'Master Electrician · NIC Verified',
                  locationLabel: 'Nugegoda',
                  onLocationTap: () {},
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SevaTradeTile(
                    item: SevaTradeCatalog.all.first,
                    selected: true,
                    onTap: () {},
                  ),
                ),
              ],
            ),
            bottomNavigationBar: SevaBottomNavBar.worker(
              currentIndex: 0,
              unreadChat: 1,
              onTap: (_) {},
            ),
          ),
          theme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
