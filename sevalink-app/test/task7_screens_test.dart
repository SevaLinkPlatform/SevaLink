import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevalink_app/core/network/dio_client.dart';
import 'package:sevalink_app/core/themes/app_theme.dart';
import 'package:sevalink_app/data/models/chat_message.dart';
import 'package:sevalink_app/data/models/job.dart';
import 'package:sevalink_app/data/models/user.dart';
import 'package:sevalink_app/features/worker/screens/job_details_screen.dart';
import 'package:sevalink_app/features/worker/screens/my_jobs_screen.dart';
import 'package:sevalink_app/features/worker/screens/send_quote_screen.dart';
import 'package:sevalink_app/features/worker/screens/worker_home_screen.dart';
import 'package:sevalink_app/features/worker/screens/worker_job_timeline_screen.dart';
import 'package:sevalink_app/features/worker/screens/worker_onboarding_screen.dart';
import 'package:sevalink_app/providers/auth_provider.dart';
import 'package:sevalink_app/providers/chat_provider.dart';
import 'package:sevalink_app/providers/client_jobs_provider.dart';
import 'package:sevalink_app/providers/worker_feed_provider.dart';
import 'package:sevalink_app/providers/worker_jobs_list_provider.dart';
import 'package:sevalink_app/shared/widgets/seva_widgets.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._initialState);
  final AuthState _initialState;

  @override
  AuthState build() => _initialState;
}

class _FakeWorkerFeedNotifier extends WorkerFeedNotifier {
  _FakeWorkerFeedNotifier(this._initialState);
  final WorkerFeedState _initialState;

  @override
  WorkerFeedState build() => _initialState;

  @override
  Future<void> refresh() async {}

  @override
  Future<void> updateAvailability(bool available) async {
    state = state.copyWith(
      stats: state.stats.copyWith(isAvailable: available),
    );
  }
}

class _FakeWorkerJobsListNotifier extends WorkerJobsListNotifier {
  _FakeWorkerJobsListNotifier(this._initialState);
  final WorkerJobsListState _initialState;

  @override
  WorkerJobsListState build() => _initialState;

  @override
  Future<void> loadJobs() async {}
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);
  final dynamic Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final payload = handler(options);
    final jsonStr = jsonEncode(payload);
    return ResponseBody.fromString(
      jsonStr,
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

class _FakeDioClient implements DioClient {
  _FakeDioClient(dynamic Function(RequestOptions options) handler) {
    _dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'));
    _dio.httpClientAdapter = _StubAdapter(handler);
  }

  late final Dio _dio;

  @override
  Dio get dio => _dio;
}

AuthState _sampleWorkerAuth() {
  return AuthState(
    user: User(
      id: 201,
      email: 'nimal@example.com',
      fullName: 'Nimal Silva',
      phoneNumber: '+94771234567',
      role: 'WORKER',
    ),
    profileExtra: const ProfileExtra(
      location: 'Nugegoda, Colombo',
      latitude: 6.8649,
      longitude: 79.8997,
    ),
  );
}

Job _sampleJob({
  String urgency = 'URGENT',
  List<String> photos = const [],
  double? latitude,
  double? longitude,
}) {
  return Job(
    id: 55,
    title: 'Replace main breaker box and earth rod',
    description:
        'Need a licensed electrician to inspect the main DB board and install a new earth rod.',
    location: 'Havelock Town, Colombo 05',
    postedAt: '2h ago',
    minBudget: 3000,
    maxBudget: 6000,
    isNew: true,
    category: 'Electrician',
    distanceKm: 2.4,
    clientName: 'Kasun Perera',
    photos: photos,
    urgency: urgency,
    latitude: latitude,
    longitude: longitude,
  );
}

Widget _wrap320(Widget child, List<dynamic> overrides) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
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
  group('Task 7 Specialist Lifecycle screens at 320px @ 1.35x', () {
    testWidgets(
      'WorkerOnboardingScreen renders 8 SevaTradeCatalog tiles and rateType selector without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap320(
            const WorkerOnboardingScreen(),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleWorkerAuth()),
              ),
              jobCategoriesProvider.overrideWith(
                (ref) async => [
                  {'id': 1, 'name': 'Electrician'},
                ],
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SevaTradeTile), findsNWidgets(6));
        expect(find.text('Electrician'), findsOneWidget);
        await tester.drag(find.byType(GridView), const Offset(0, -250));
        await tester.pumpAndSettle();
        expect(find.text('Technician'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.drag(find.byType(GridView), const Offset(0, 250));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Electrician'));
        await tester.pump();
        await tester.tap(find.text('Continue'));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Per hour'), findsOneWidget);
        expect(find.text('Per task'), findsOneWidget);
        expect(find.text('Rate per hour (Rs.) *'), findsOneWidget);

        await tester.tap(find.text('Per task'));
        await tester.pump();
        expect(find.text('Rate per task (Rs.) *'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'WorkerHomeScreen renders canopy, cockpit, ongoing job, and rich job request cards without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeDio = _FakeDioClient((options) {
          if (options.path.contains('/notifications/user/')) {
            return {'notifications': <dynamic>[], 'unreadCount': 2};
          }
          return {};
        });

        final feedState = WorkerFeedState(
          jobs: [
            _sampleJob(
              urgency: 'URGENT',
              photos: ['http://localhost:8080/api/public/uploads/a.jpg'],
            ),
          ],
          stats: const WorkerStats(
            workerId: 7,
            fullName: 'Nimal Silva',
            categoryId: 1,
            categoryName: 'Electrician',
            location: 'Colombo 05',
            latitude: 6.885,
            longitude: 79.878,
            hourlyRate: '2500',
            rateType: 'PER_HOUR',
            rating: 4.9,
            totalJobs: 34,
            isAvailable: true,
            status: 'VERIFIED',
            todayEarnings: 4500,
            monthEarnings: 68000,
            weeklyEarnings: [1500, 3000, 0, 4200, 5000, 2800, 4500],
            activeJobId: 42,
            activeJobTitle: 'Repair ceiling fan regulator',
            activeJobLocation: 'Dehiwala',
            activeJobStatus: 'IN_PROGRESS',
            activeJobAgreedPrice: 3500,
          ),
        );

        await tester.pumpWidget(
          _wrap320(
            const WorkerHomeScreen(),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleWorkerAuth()),
              ),
              dioClientProvider.overrideWithValue(fakeDio),
              workerFeedProvider.overrideWith(
                () => _FakeWorkerFeedNotifier(feedState),
              ),
              conversationsProvider.overrideWith(
                (ref) async => const [
                  ChatConversation(
                    partnerId: 10,
                    partnerName: 'Kasun',
                    lastMessage: 'See you soon',
                    unreadCount: 3,
                    isOnline: true,
                  ),
                ],
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Nimal'), findsOneWidget);
        expect(find.text('Colombo 05'), findsOneWidget);
        expect(find.text('Available'), findsOneWidget);
        expect(find.text('Rs. 4,500'), findsOneWidget);
        expect(find.text('This month: Rs. 68,000'), findsOneWidget);
        expect(find.text('Per hour'), findsOneWidget);
        expect(find.text('Ongoing assignment'), findsOneWidget);
        expect(find.text('Directions'), findsOneWidget);
        expect(find.text('Update status'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('View & quote'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Open job requests'), findsOneWidget);
        expect(find.text('Urgent'), findsOneWidget);
        expect(find.text('View & quote'), findsOneWidget);
        expect(find.byType(SevaBottomNavBar), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'WorkerHomeScreen shows KYC banner and Storyset Unavailable state while keeping Cockpit visible',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeDio = _FakeDioClient((options) {
          if (options.path.contains('/notifications/user/')) {
            return {'notifications': <dynamic>[], 'unreadCount': 0};
          }
          return {};
        });

        final feedState = WorkerFeedState(
          jobs: const [],
          stats: const WorkerStats(
            workerId: 7,
            fullName: 'Nimal Silva',
            categoryId: 1,
            categoryName: 'Electrician',
            location: 'Colombo 05',
            hourlyRate: '2500',
            rateType: 'PER_TASK',
            isAvailable: false,
            status: 'PENDING',
            todayEarnings: 0,
            monthEarnings: 12000,
          ),
        );

        await tester.pumpWidget(
          _wrap320(
            const WorkerHomeScreen(),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleWorkerAuth()),
              ),
              dioClientProvider.overrideWithValue(fakeDio),
              workerFeedProvider.overrideWith(
                () => _FakeWorkerFeedNotifier(feedState),
              ),
              conversationsProvider.overrideWith((ref) async => const []),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Unavailable'), findsOneWidget);
        expect(find.text('Account verification in review'), findsOneWidget);
        expect(find.text("Today's earnings"), findsOneWidget);
        expect(find.text('Per task'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('You are currently unavailable'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('You are currently unavailable'), findsOneWidget);
        expect(find.byType(SevaIllustration), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'JobDetailsScreen renders uploaded photo gallery and iconized meta tokens without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final job = _sampleJob(
          urgency: 'URGENT',
          photos: const [
            'http://localhost:8080/api/public/uploads/one.jpg',
            'http://localhost:8080/api/public/uploads/two.jpg',
          ],
        );

        await tester.pumpWidget(
          _wrap320(
            JobDetailsScreen(job: job),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleWorkerAuth()),
              ),
              workerFeedProvider.overrideWith(
                () => _FakeWorkerFeedNotifier(const WorkerFeedState()),
              ),
            ],
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Urgent'), findsNWidgets(2));
        expect(find.text('2.4 km'), findsOneWidget);
        expect(find.text('2 photos'), findsOneWidget);
        expect(find.text('Site photos (2)'), findsOneWidget);
        expect(find.text('Rs. 3,000 – Rs. 6,000'), findsOneWidget);
        expect(find.text('Kasun Perera'), findsOneWidget);
        expect(find.text('Send quote'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SendQuoteScreen enforces KYC guard when unverified and supports budget presets + ETA chips when verified',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final job = _sampleJob();

        await tester.pumpWidget(
          _wrap320(
            SendQuoteScreen(job: job),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleWorkerAuth()),
              ),
              workerFeedProvider.overrideWith(
                () => _FakeWorkerFeedNotifier(
                  const WorkerFeedState(
                    stats: WorkerStats(workerId: 7, status: 'PENDING'),
                  ),
                ),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Verification required before quoting'), findsOneWidget);
        expect(find.text('Verification required'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrap320(
            SendQuoteScreen(job: job),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleWorkerAuth()),
              ),
              workerFeedProvider.overrideWith(
                () => _FakeWorkerFeedNotifier(
                  const WorkerFeedState(
                    stats: WorkerStats(workerId: 7, status: 'VERIFIED'),
                  ),
                ),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Min'), findsOneWidget);
        expect(find.text('Midpoint'), findsOneWidget);
        expect(find.text('Max'), findsOneWidget);
        expect(find.text('Within 2 hrs'), findsOneWidget);
        expect(find.text('Today'), findsOneWidget);
        expect(find.text('Tomorrow'), findsOneWidget);

        await tester.ensureVisible(find.text('Midpoint'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Midpoint'));
        await tester.pump();
        final amountField = tester.widget<TextFormField>(
          find.byType(TextFormField).first,
        );
        expect(amountField.controller?.text, '4500');

        await tester.ensureVisible(find.text('Tomorrow'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tomorrow'));
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'MyJobsScreen renders stadium status filters and docket cards without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final jobsState = const WorkerJobsListState(
          jobs: [
            WorkerJob(
              id: '10',
              title: 'Install bathroom water heater',
              clientName: 'Sanduni Jayawardena',
              location: 'Maharagama',
              date: '2026-10-03',
              budget: 'Rs. 4500',
              status: JobStatus.active,
              category: 'Plumber',
            ),
            WorkerJob(
              id: '11',
              title: 'Paint living room ceiling',
              clientName: 'Amal Fernando',
              location: 'Kotte',
              date: '2026-10-02',
              budget: 'Rs. 8000',
              status: JobStatus.pending,
              category: 'Painter',
            ),
            WorkerJob(
              id: '12',
              title: 'Fix AC outdoor compressor',
              clientName: 'Rohan Dias',
              location: 'Dehiwala',
              date: '2026-10-01',
              budget: 'Rs. 6500',
              status: JobStatus.completed,
              category: 'Technician',
            ),
          ],
        );

        await tester.pumpWidget(
          _wrap320(
            const MyJobsScreen(),
            [
              workerJobsListProvider.overrideWith(
                () => _FakeWorkerJobsListNotifier(jobsState),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('In progress (1)'), findsOneWidget);
        expect(find.text('Pending (1)'), findsOneWidget);
        expect(find.text('Completed (1)'), findsOneWidget);
        expect(find.text('Install bathroom water heater'), findsOneWidget);
        expect(find.text('Rs. 4,500'), findsOneWidget);

        await tester.ensureVisible(find.text('Pending (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pending (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Paint living room ceiling'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'WorkerJobTimelineScreen renders Directions launcher, compact map strip, and SevaHoldButton milestones without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeDio = _FakeDioClient((options) {
          if (options.path.endsWith('/workers/me')) {
            return {'id': 7};
          }
          if (options.path.endsWith('/timeline')) {
            return [
              {'status': 'JOB_POSTED', 'updatedAt': '2026-10-03T08:00:00'},
              {'status': 'QUOTE_RECEIVED', 'updatedAt': '2026-10-03T08:30:00'},
              {'status': 'QUOTE_ACCEPTED', 'updatedAt': '2026-10-03T09:00:00'},
              {'status': 'WORKER_EN_ROUTE', 'updatedAt': '2026-10-03T09:15:00'},
              {'status': 'WORKER_ARRIVED', 'updatedAt': '2026-10-03T09:30:00'},
              {'status': 'JOB_STARTED', 'updatedAt': '2026-10-03T09:35:00'},
              {'status': 'JOB_DONE', 'updatedAt': '2026-10-03T10:30:00'},
            ];
          }
          return {
            'id': 42,
            'title': 'Repair ceiling fan regulator',
            'status': 'ASSIGNED',
            'locationName': 'Dehiwala, Colombo',
            'budgetMin': 2500,
            'budgetMax': 4500,
            'clientPaymentConfirmed': true,
            'workerPaymentConfirmed': false,
            'client': {
              'id': 101,
              'fullName': 'Kasun Perera',
              'phoneNumber': '+94771234567',
            },
          };
        });

        await tester.pumpWidget(
          _wrap320(
            const WorkerJobTimelineScreen(jobId: 42),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleWorkerAuth()),
              ),
              dioClientProvider.overrideWithValue(fakeDio),
              workerFeedProvider.overrideWith(
                () => _FakeWorkerFeedNotifier(const WorkerFeedState()),
              ),
              workerJobsListProvider.overrideWith(
                () => _FakeWorkerJobsListNotifier(const WorkerJobsListState()),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Directions'), findsOneWidget);
        expect(find.text('Dehiwala, Colombo'), findsAtLeastNWidgets(1));
        expect(find.text('Job milestones'), findsOneWidget);
        expect(find.text('7/8'), findsOneWidget);
        expect(find.text('Dual-confirmed payment protection'), findsOneWidget);
        expect(find.byType(SevaHoldButton), findsOneWidget);
        expect(find.text('Hold to confirm payment received'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
