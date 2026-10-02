import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevalink_app/core/network/dio_client.dart';
import 'package:sevalink_app/core/themes/app_theme.dart';
import 'package:sevalink_app/data/models/quotation_model.dart';
import 'package:sevalink_app/data/models/user.dart';
import 'package:sevalink_app/features/jobs/screens/client_job_timeline_screen.dart';
import 'package:sevalink_app/features/jobs/screens/client_jobs_screen.dart';
import 'package:sevalink_app/features/jobs/screens/post_job_screen.dart';
import 'package:sevalink_app/features/jobs/screens/quote_details_screen.dart';
import 'package:sevalink_app/features/jobs/screens/quotes_received_screen.dart';
import 'package:sevalink_app/features/jobs/screens/rate_worker_screen.dart';
import 'package:sevalink_app/providers/auth_provider.dart';
import 'package:sevalink_app/providers/client_jobs_provider.dart';
import 'package:sevalink_app/providers/quotation_provider.dart';
import 'package:sevalink_app/shared/widgets/seva_widgets.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._initialState);
  final AuthState _initialState;

  @override
  AuthState build() => _initialState;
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
      location: 'Nugegoda, Colombo',
      latitude: 6.8649,
      longitude: 79.8997,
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
          size: Size(320, 740),
          textScaler: TextScaler.linear(1.35),
        ),
        child: child,
      ),
    ),
  );
}

void main() {
  group('Task 6 Customer Job Lifecycle screens at 320px @ 1.35x', () {
    testWidgets(
      'PostJobScreen renders 8 trades, urgency pills, prefilled location, budget presets, and invite banner without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap320(
            const PostJobScreen(
              initialCategory: 'Electrician',
              invitedWorkerId: 7,
              invitedWorkerName: 'Nimal Silva',
            ),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleClientAuth()),
              ),
              jobCategoriesProvider.overrideWith(
                (ref) async => [
                  {'id': 1, 'name': 'Electrician'},
                  {'id': 2, 'name': 'Plumber'},
                ],
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sending direct quote request to Nimal Silva'), findsOneWidget);
        expect(find.text('Electrician'), findsOneWidget);
        expect(find.text('Technician'), findsOneWidget);
        expect(find.text('Urgent today'), findsOneWidget);
        expect(find.text('Nugegoda, Colombo'), findsOneWidget);
        expect(find.text('Rs. 1,500 – Rs. 3,000'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ClientJobsScreen renders stadium filter tabs and quote preview cards with full Rs. format and zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final openJobs = [
          {
            'id': 41,
            'title': 'Replace main circuit breaker panel',
            'description': 'Main MCB trips whenever AC compressor starts.',
            'categoryName': 'Electrician',
            'status': 'OPEN',
            'urgency': 'URGENT',
            'budgetMin': 4500.0,
            'budgetMax': 8000.0,
            'quoteCount': 3,
            'lowestQuotePrice': 5200.0,
            'quoteWorkerNames': ['Nimal Silva', 'Amal Perera'],
            'quoteWorkerAvatars': ['', ''],
          },
        ];

        await tester.pumpWidget(
          _wrap320(
            const ClientJobsScreen(showBottomNav: false),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleClientAuth()),
              ),
              clientJobStatsProvider(101).overrideWith(
                (ref) async => {'total': 4, 'open': 1, 'active': 2, 'done': 1},
              ),
              clientJobsProvider(
                ClientJobsParams(clientId: 101, status: 'OPEN'),
              ).overrideWith((ref) async => openJobs),
              clientJobsProvider(
                ClientJobsParams(clientId: 101, status: 'COMPLETED'),
              ).overrideWith((ref) async => const []),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Open'), findsAtLeastNWidgets(1));
        expect(find.text('In progress'), findsOneWidget);
        expect(find.text('Rs. 4,500 – Rs. 8,000'), findsOneWidget);
        expect(find.text('From Rs. 5,200'), findsOneWidget);
        expect(find.textContaining('4.5K'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'QuotesReceivedScreen separates job title from budget capsule, sorts, hides Within budget text for green icon badge, and uses icon+token meta',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final quotes = [
          const Quotation(
            id: 1,
            jobPostId: 41,
            jobTitle: 'Fix kitchen wiring',
            workerId: 7,
            workerUserId: 77,
            workerName: 'Nimal Silva',
            workerAvatar: '',
            workerProfession: 'Electrician',
            workerRating: 4.9,
            workerReviewCount: 42,
            workerLocation: 'Dehiwala',
            workerExperienceYears: 8,
            workerSkills: 'Wiring, Breakers',
            workerTotalJobs: 110,
            workerBio: 'Master electrician',
            workerLatitude: 6.8511,
            workerLongitude: 79.8659,
            message: 'Can complete today with 1-year warranty.',
            proposedPrice: 4500,
            eta: '2 hours',
            status: 'PENDING',
            createdAt: '',
          ),
          const Quotation(
            id: 2,
            jobPostId: 41,
            jobTitle: 'Fix kitchen wiring',
            workerId: 8,
            workerUserId: 88,
            workerName: 'Kamal Perera',
            workerAvatar: '',
            workerProfession: 'Electrician',
            workerRating: 4.6,
            workerReviewCount: 19,
            workerLocation: 'Maharagama',
            workerExperienceYears: 5,
            workerSkills: 'Wiring',
            workerTotalJobs: 40,
            workerBio: 'Licensed technician',
            workerLatitude: 6.848,
            workerLongitude: 79.9265,
            message: 'Available tomorrow morning.',
            proposedPrice: 3800,
            eta: '3 hours',
            status: 'PENDING',
            createdAt: '',
          ),
        ];

        await tester.pumpWidget(
          _wrap320(
            const QuotesReceivedScreen(
              jobId: 41,
              jobDetails: {
                'id': 41,
                'title': 'Fix kitchen wiring',
                'categoryName': 'Electrician',
                'budgetMin': 3500.0,
                'budgetMax': 6000.0,
                'latitude': 6.8649,
                'longitude': 79.8997,
              },
            ),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleClientAuth()),
              ),
              jobQuotationsProvider(41).overrideWith((ref) async => quotes),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Fix kitchen wiring'), findsOneWidget);
        expect(find.text('Rs. 3,500 – Rs. 6,000'), findsOneWidget);
        expect(find.text('Recommended'), findsOneWidget);
        expect(find.text('Lowest quote'), findsOneWidget);
        expect(find.text('Highest rated'), findsOneWidget);
        expect(find.text('Within budget'), findsNothing);
        expect(find.bySemanticsLabel('Within budget'), findsNWidgets(2));
        expect(find.text('Rs. 4,500'), findsOneWidget);
        expect(find.text('per task'), findsNWidgets(2));
        expect(find.text('4.9'), findsOneWidget);
        expect(find.text('2 hours'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'QuoteDetailsScreen formats currency cleanly and renders without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const quote = Quotation(
          id: 1,
          jobPostId: 41,
          jobTitle: 'Fix kitchen wiring',
          workerId: 7,
          workerUserId: 77,
          workerName: 'Nimal Silva',
          workerAvatar: '',
          workerProfession: 'Electrician',
          workerRating: 4.9,
          workerReviewCount: 42,
          workerLocation: 'Dehiwala',
          workerExperienceYears: 8,
          workerSkills: 'Wiring, Breakers',
          workerTotalJobs: 110,
          workerBio: 'Master electrician',
          message: 'Includes full breaker check.',
          proposedPrice: 4500,
          eta: '2 hours',
          status: 'PENDING',
          createdAt: '',
        );

        await tester.pumpWidget(
          _wrap320(
            const QuoteDetailsScreen(quotation: quote),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleClientAuth()),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Rs. 4,500'), findsOneWidget);
        expect(find.text('per task'), findsOneWidget);
        expect(find.text('Accept quote'), findsOneWidget);
        expect(find.text('Decline'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ClientJobTimelineScreen renders 96px map strip, onsite_work timer, 8 milestones, and SevaHoldButton payment confirmation without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeDio = _FakeDioClient((options) {
          if (options.path.endsWith('/timeline')) {
            return [
              {'status': 'JOB_POSTED', 'updatedAt': '2026-10-02T09:00:00'},
              {'status': 'QUOTE_RECEIVED', 'updatedAt': '2026-10-02T09:10:00'},
              {'status': 'QUOTE_ACCEPTED', 'updatedAt': '2026-10-02T09:20:00'},
              {'status': 'WORKER_EN_ROUTE', 'updatedAt': '2026-10-02T09:30:00'},
              {'status': 'WORKER_ARRIVED', 'updatedAt': '2026-10-02T09:45:00'},
              {'status': 'JOB_STARTED', 'updatedAt': '2026-10-02T09:50:00'},
              {'status': 'JOB_DONE', 'updatedAt': '2026-10-02T10:30:00'},
            ];
          }
          if (options.path.endsWith('/assigned-worker')) {
            return {
              'id': 7,
              'rating': 4.9,
              'latitude': 6.8511,
              'longitude': 79.8659,
              'user': {
                'id': 77,
                'fullName': 'Nimal Silva',
                'phoneNumber': '+94771234567',
              },
            };
          }
          return {
            'id': 41,
            'title': 'Fix kitchen wiring',
            'status': 'ASSIGNED',
            'locationName': 'Nugegoda, Colombo',
            'clientPaymentConfirmed': false,
            'workerPaymentConfirmed': true,
          };
        });

        await tester.pumpWidget(
          _wrap320(
            const ClientJobTimelineScreen(jobId: 41),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleClientAuth()),
              ),
              dioClientProvider.overrideWithValue(fakeDio),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Expand map'), findsOneWidget);
        expect(find.text('Job milestones'), findsOneWidget);
        expect(find.text('7/8'), findsOneWidget);
        expect(find.text('Dual-confirmed payment protection'), findsOneWidget);
        expect(find.byType(SevaHoldButton), findsOneWidget);
        expect(find.text('Hold to confirm payment'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'RateWorkerScreen renders 5-star selector and 1-tap compliment tags and submits tags in POST /api/reviews',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        Map<String, dynamic>? postedReviewPayload;
        final fakeDio = _FakeDioClient((options) {
          if (options.path.endsWith('/reviews/check')) {
            return {'hasReviewed': false};
          }
          if (options.path.endsWith('/reviews') && options.method == 'POST') {
            postedReviewPayload = Map<String, dynamic>.from(options.data as Map);
            return {'id': 99};
          }
          return {};
        });

        await tester.pumpWidget(
          _wrap320(
            const RateWorkerScreen(
              workerId: 7,
              jobId: 41,
              workerName: 'Nimal Silva',
            ),
            [
              authProvider.overrideWith(
                () => _FakeAuthNotifier(_sampleClientAuth()),
              ),
              dioClientProvider.overrideWithValue(fakeDio),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Punctual'), findsOneWidget);
        expect(find.text('Neat workmanship'), findsOneWidget);
        expect(find.text('Transparent pricing'), findsOneWidget);
        expect(find.text('Courteous'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Rate 5 stars'));
        await tester.pump();
        await tester.ensureVisible(find.text('Punctual'));
        await tester.tap(find.text('Punctual'));
        await tester.ensureVisible(find.text('Courteous'));
        await tester.tap(find.text('Courteous'));
        await tester.pump();

        final submitFinder = find.text('Submit review');
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(postedReviewPayload, isNotNull);
        expect(postedReviewPayload!['rating'], 5);
        expect(postedReviewPayload!['tags'], 'Punctual,Courteous');
        expect(tester.takeException(), isNull);
      },
    );
  });
}
