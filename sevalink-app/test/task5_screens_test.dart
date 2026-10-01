import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sevalink_app/core/themes/app_theme.dart';
import 'package:sevalink_app/data/models/notification_model.dart';
import 'package:sevalink_app/data/models/user.dart';
import 'package:sevalink_app/data/models/worker_search_result.dart';
import 'package:sevalink_app/features/dashboard/screens/client_dashboard_screen.dart';
import 'package:sevalink_app/features/dashboard/screens/notifications_drawer.dart';
import 'package:sevalink_app/features/dashboard/screens/search_screen.dart';
import 'package:sevalink_app/features/worker/screens/public_worker_profile_screen.dart';
import 'package:sevalink_app/providers/auth_provider.dart';
import 'package:sevalink_app/providers/client_dashboard_provider.dart';
import 'package:sevalink_app/providers/client_jobs_provider.dart';
import 'package:sevalink_app/providers/notification_provider.dart';
import 'package:sevalink_app/providers/search_provider.dart';
import 'package:sevalink_app/shared/widgets/seva_widgets.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._initialState);
  final AuthState _initialState;

  @override
  AuthState build() => _initialState;
}

class _FakeNotificationNotifier extends NotificationNotifier {
  _FakeNotificationNotifier(this._initialState);
  final NotificationState _initialState;

  @override
  NotificationState build() => _initialState;

  @override
  Future<void> fetchNotifications() async {}

  @override
  Future<void> markAsRead(int notificationId) async {}

  @override
  Future<void> markAllAsRead() async {}

  @override
  Future<void> clearAll() async {}
}

class _FakeSearchNotifier extends SearchNotifier {
  _FakeSearchNotifier(this._initialState);
  final SearchState _initialState;

  @override
  SearchState build() => _initialState;

  @override
  Future<void> search(
    String query, {
    String? category,
    double? lat,
    double? lng,
  }) async {}

  @override
  Future<void> searchByCategory(
    String category, {
    double? lat,
    double? lng,
  }) async {}

  @override
  Future<void> fetchSuggestions(String query) async {}

  @override
  Future<void> toggleAvailabilityFilter({double? lat, double? lng}) async {}

  @override
  void reset() {}
}

AuthState _sampleClientAuth() {
  return AuthState(
    user: User(
      id: 101,
      email: 'kasun@example.com',
      fullName: 'Kasun Perera',
      phoneNumber: '+94771234567',
      role: 'CLIENT',
    ),
    profileExtra: const ProfileExtra(
      location: 'Colombo 05',
      latitude: 6.8902,
      longitude: 79.8744,
    ),
  );
}

Widget _wrap320(Widget child, List<dynamic> overrides) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 720),
          textScaler: TextScaler.linear(1.35),
        ),
        child: child,
      ),
    ),
  );
}

void main() {
  group('Task 5 Client Home, Search, Notifications & Public Profile', () {
    testWidgets(
        'ClientDashboardScreen renders canopy, deck, quotes banner, 8 trade tiles, and Verified specialists without overflow at 320px 1.35x',
        (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeJobs = [
        {
          'id': 41,
          'title': 'Fix kitchen breaker',
          'status': 'OPEN',
          'quoteCount': 3,
          'lowestQuotePrice': 3500.0,
          'quoteWorkerNames': ['Nimal Silva', 'Amal Perera', 'Kamal Jaya'],
          'quoteWorkerAvatars': ['', '', ''],
        },
      ];

      final fakeWorkers = [
        const WorkerProfile(
          id: 7,
          name: 'Nimal Silva',
          profession: 'Electrician',
          hourlyRate: 2500,
          rateType: 'PER_HOUR',
          rating: 4.9,
          reviewCount: 42,
          isVerified: true,
          imageUrl: '',
          location: 'Colombo 03',
          latitude: 6.9096,
          longitude: 79.8527,
        ),
        const WorkerProfile(
          id: 8,
          name: 'Amal Perera',
          profession: 'Plumber',
          hourlyRate: 4500,
          rateType: 'PER_TASK',
          rating: 4.8,
          reviewCount: 19,
          isVerified: true,
          imageUrl: '',
          location: 'Dehiwala',
          distanceKm: 4.2,
        ),
      ];

      await tester.pumpWidget(
        _wrap320(
          const ClientDashboardScreen(showBottomNav: false),
          [
            authProvider.overrideWith(() => _FakeAuthNotifier(_sampleClientAuth())),
            notificationProvider.overrideWith(
              () => _FakeNotificationNotifier(
                NotificationState(unreadCount: 2),
              ),
            ),
            topWorkersProvider.overrideWith((ref) async => fakeWorkers),
            clientJobStatsProvider(101).overrideWith(
              (ref) async => {'open': 1, 'active': 0, 'done': 2, 'total': 3},
            ),
            clientJobsProvider(
              ClientJobsParams(clientId: 101, status: 'ALL'),
            ).overrideWith((ref) async => fakeJobs),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SevaCanopyHeader), findsOneWidget);
      expect(find.textContaining('Kasun'), findsOneWidget);
      expect(find.text('Colombo 05'), findsOneWidget);
      expect(find.text('Post a job'), findsOneWidget);
      expect(find.text('Active jobs'), findsOneWidget);

      // Quotes ready banner
      expect(find.text('3 quotes ready'), findsWidgets);
      expect(find.text('From Rs. 3,500'), findsOneWidget);
      expect(find.text('Compare'), findsOneWidget);

      // 8 trade tiles
      expect(find.byType(SevaTradeTile), findsNWidgets(8));

      // Verified specialists (never "pros"), no review count on Home cards, full rate unit
      expect(find.text('Verified specialists'), findsOneWidget);
      expect(find.text('Rs. 2,500'), findsOneWidget);
      expect(find.text('per hour'), findsOneWidget);
      expect(find.text('Rs. 4,500'), findsOneWidget);
      expect(find.text('per task'), findsOneWidget);
      expect(find.textContaining('42 reviews'), findsNothing);
      expect(find.textContaining('(42)'), findsNothing);
      expect(find.textContaining('/hr'), findsNothing);
    });

    testWidgets(
        'ClientDashboardScreen renders en-route live banner without budget or address',
        (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap320(
          const ClientDashboardScreen(showBottomNav: false),
          [
            authProvider.overrideWith(() => _FakeAuthNotifier(_sampleClientAuth())),
            notificationProvider.overrideWith(
              () => _FakeNotificationNotifier(NotificationState()),
            ),
            topWorkersProvider.overrideWith((ref) async => const []),
            clientJobStatsProvider(101).overrideWith(
              (ref) async => {'open': 0, 'active': 1, 'done': 0, 'total': 1},
            ),
            clientJobsProvider(
              ClientJobsParams(clientId: 101, status: 'ALL'),
            ).overrideWith((ref) async => [
                  {
                    'id': 42,
                    'status': 'ASSIGNED',
                    'latestTimelineStatus': 'WORKER_EN_ROUTE',
                    'assignedWorkerName': 'Nimal Silva',
                    'assignedWorkerAvatar': '',
                    'locationName': '45 Galle Road',
                    'agreedPrice': 5000,
                  },
                ]),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Nimal arriving'), findsOneWidget);
      expect(find.text('#SV-42 · On the way'), findsOneWidget);
      expect(find.text('Track'), findsOneWidget);
      expect(find.textContaining('45 Galle Road'), findsNothing);
      expect(find.textContaining('5,000'), findsNothing);
    });

    testWidgets(
        'ClientDashboardScreen renders in-progress live banner without budget or address',
        (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap320(
          const ClientDashboardScreen(showBottomNav: false),
          [
            authProvider.overrideWith(() => _FakeAuthNotifier(_sampleClientAuth())),
            notificationProvider.overrideWith(
              () => _FakeNotificationNotifier(NotificationState()),
            ),
            topWorkersProvider.overrideWith((ref) async => const []),
            clientJobStatsProvider(101).overrideWith(
              (ref) async => {'open': 0, 'active': 1, 'done': 0, 'total': 1},
            ),
            clientJobsProvider(
              ClientJobsParams(clientId: 101, status: 'ALL'),
            ).overrideWith((ref) async => [
                  {
                    'id': 43,
                    'status': 'IN_PROGRESS',
                    'latestTimelineStatus': 'JOB_STARTED',
                    'assignedWorkerName': 'Amal Perera',
                    'assignedWorkerAvatar': '',
                    'locationName': '12 Temple Road',
                    'agreedPrice': 7500,
                  },
                ]),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Job in progress'), findsOneWidget);
      expect(find.text('#SV-43 · Amal on site'), findsOneWidget);
      expect(find.text('View'), findsOneWidget);
      expect(find.textContaining('12 Temple Road'), findsNothing);
      expect(find.textContaining('7,500'), findsNothing);
    });

    testWidgets(
        'SearchScreen renders stadium filter chips, distance pills, and per-hour/per-task rate without overflow at 320px 1.35x',
        (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const sampleSearch = SearchState(
        status: SearchStatus.success,
        query: 'Electrician',
        results: [
          WorkerSearchResult(
            id: 7,
            name: 'Nimal Silva',
            profession: 'Electrician',
            rating: 4.9,
            hourlyRate: 2500,
            rateType: 'PER_HOUR',
            location: 'Colombo 03',
            isVerified: true,
            latitude: 6.9096,
            longitude: 79.8527,
            totalJobs: 15,
          ),
        ],
      );

      await tester.pumpWidget(
        _wrap320(
          const SearchScreen(initialCategory: 'ELECTRICIAN'),
          [
            authProvider.overrideWith(() => _FakeAuthNotifier(_sampleClientAuth())),
            searchProvider.overrideWith(() => _FakeSearchNotifier(sampleSearch)),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Nimal Silva'), findsOneWidget);
      expect(find.text('Rs. 2,500'), findsOneWidget);
      expect(find.text('per hour'), findsOneWidget);
      expect(find.textContaining('km'), findsOneWidget);
      expect(find.textContaining('/hr'), findsNothing);
    });

    testWidgets(
        'NotificationsDrawer renders cleanly without overflow at 320px 1.35x',
        (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap320(
          const Scaffold(
            body: NotificationsDrawer(),
          ),
          [
            authProvider.overrideWith(() => _FakeAuthNotifier(_sampleClientAuth())),
            notificationProvider.overrideWith(
              () => _FakeNotificationNotifier(
                NotificationState(
                  unreadCount: 1,
                  notifications: [
                    NotificationModel(
                      id: 1,
                      workerId: 101,
                      title: 'New Quote Received',
                      message: 'Nimal Silva sent a quote of Rs. 3,500 for Fix kitchen breaker.',
                      relatedJobId: 41,
                      isRead: false,
                      createdAt: DateTime.now().toIso8601String(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('New Quote Received'), findsOneWidget);
    });

    testWidgets(
        'PublicWorkerProfileScreen renders Request quote bridge button and passes exact extra payload',
        (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Object? capturedExtra;
      final router = GoRouter(
        initialLocation: '/client/worker/7',
        routes: [
          GoRoute(
            path: '/client/worker/7',
            builder: (context, state) => PublicWorkerProfileScreen(
              workerId: 7,
              initialWorker: const {
                'id': 7,
                'rating': 4.9,
                'totalJobs': 24,
                'experienceYears': 6,
                'hourlyRate': 2500,
                'rateType': 'PER_HOUR',
                'skills': 'Wiring, Breaker Panel, Solar',
                'bio': 'Licensed residential electrician.',
                'latitude': 6.9096,
                'longitude': 79.8527,
                'category': {'id': 1, 'name': 'Electrician'},
                'user': {
                  'id': 55,
                  'fullName': 'Nimal Silva',
                  'phoneNumber': '+94771112222',
                  'email': 'nimal@example.com',
                  'location': 'Colombo 03',
                },
              },
              initialReviews: const [],
            ),
          ),
          GoRoute(
            path: '/client/jobs/post',
            builder: (context, state) {
              capturedExtra = state.extra;
              return const Scaffold(body: Text('PostJobTarget'));
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(() => _FakeAuthNotifier(_sampleClientAuth())),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 720),
                textScaler: TextScaler.linear(1.35),
              ),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Nimal Silva'), findsOneWidget);
      expect(find.text('Rs. 2,500'), findsOneWidget);
      expect(find.text('per hour'), findsOneWidget);
      expect(find.textContaining('/hr'), findsNothing);
      expect(find.text('Request quote from Nimal'), findsOneWidget);

      await tester.tap(find.text('Request quote from Nimal'));
      await tester.pumpAndSettle();

      expect(find.text('PostJobTarget'), findsOneWidget);
      expect(capturedExtra, {
        'category': 'Electrician',
        'invitedWorkerId': 7,
        'invitedWorkerName': 'Nimal Silva',
      });
    });
  });
}
