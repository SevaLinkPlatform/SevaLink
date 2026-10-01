import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/themes/seva_motion.dart';
import '../providers/auth_provider.dart';
import 'client_shell_screen.dart';
import '../features/auth/screens/role_selection_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/signup_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/reset_password_screen.dart';
import '../features/auth/screens/reset_success_screen.dart';
import '../features/auth/screens/email_verification_sent_screen.dart';
import '../features/splash/screens/splash_screen.dart';
import '../features/dashboard/screens/client_dashboard_screen.dart';
import '../features/worker/screens/worker_home_screen.dart';
import '../features/worker/screens/job_details_screen.dart';
import '../features/worker/screens/send_quote_screen.dart';
import '../features/worker/screens/worker_profile_screen.dart';
import '../features/profile/screens/client_profile_screen.dart';
import '../features/profile/screens/edit_client_profile_screen.dart';
import '../features/jobs/screens/client_jobs_screen.dart';
import '../features/jobs/screens/post_job_screen.dart';
import '../features/jobs/screens/quotes_received_screen.dart';
import '../features/jobs/screens/quote_details_screen.dart';
import '../features/chat/screens/chat_list_screen.dart';
import '../features/chat/screens/chat_screen.dart';
import '../features/jobs/screens/client_job_timeline_screen.dart';
import '../features/worker/screens/worker_job_timeline_screen.dart';
import '../features/worker/screens/public_worker_profile_screen.dart';
import '../data/models/job.dart';
import '../data/models/quotation_model.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;
  RouterNotifier(this._ref) {
    _ref.listen(authProvider, (previous, next) {
      notifyListeners();
    });
  }
}
final routerProvider = Provider<GoRouter>((ref) {
  final notifier = RouterNotifier(ref);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      if (state.matchedLocation == '/') return null; // Allow splash screen
      if (authState.isLoading) return null;
      
      final isLoggedIn = authState.user != null;
      final isAuthRoute = state.matchedLocation.startsWith('/auth');
      
      if (state.matchedLocation == '/check-auth') {
        if (!isLoggedIn) return '/auth/role-selection';
        return authState.user?.role == 'CLIENT' ? '/client/home' : '/worker/home';
      }

      if (!isLoggedIn && !isAuthRoute && state.matchedLocation != '/') {
        return '/auth/role-selection';
      }
      if (isLoggedIn && isAuthRoute) {
        return authState.user?.role == 'CLIENT' ? '/client/home' : '/worker/home';
      }
      return null;
    },
   
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/check-auth',
        builder: (context, state) => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
      GoRoute(
        path: '/auth/role-selection',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const RoleSelectionScreen(),
        ),
      ),
      GoRoute(
        path: '/auth/login',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: '/auth/signup',
        pageBuilder: (context, state) {
          final role = state.uri.queryParameters['role'] ?? 'CLIENT';
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: SignupScreen(role: role),
          );
        },
      ),
      GoRoute(
        path: '/auth/forgot-password',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const ForgotPasswordScreen(),
        ),
      ),
      GoRoute(
        path: '/auth/reset-password',
        pageBuilder: (context, state) {
          final email = state.extra as String? ?? '';
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: ResetPasswordScreen(email: email),
          );
        },
      ),
      GoRoute(
        path: '/auth/reset-success',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const ResetSuccessScreen(),
        ),
      ),
      GoRoute(
        path: '/auth/email-verification',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const EmailVerificationSentScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ClientShellScreen(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/home',
                pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
                  key: state.pageKey,
                  child: const ClientDashboardScreen(showBottomNav: false),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/jobs',
                pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
                  key: state.pageKey,
                  child: const ClientJobsScreen(showBottomNav: false),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/chat',
                pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
                  key: state.pageKey,
                  child: const ChatListScreen(showBottomNav: false),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/profile',
                pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
                  key: state.pageKey,
                  child: const ClientProfileScreen(showBottomNav: false),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/client/edit-profile',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const EditClientProfileScreen(),
        ),
      ),
      GoRoute(
        path: '/client/jobs/post',
        pageBuilder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: PostJobScreen(
              initialCategory: extra?['category'] as String?,
              invitedWorkerId: (extra?['invitedWorkerId'] as num?)?.toInt(),
              invitedWorkerName: extra?['invitedWorkerName'] as String?,
            ),
          );
        },
      ),
      GoRoute(
        path: '/client/jobs/:jobId/timeline',
        pageBuilder: (context, state) {
          final jobId = int.tryParse(state.pathParameters['jobId'] ?? '0') ?? 0;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: ClientJobTimelineScreen(jobId: jobId),
          );
        },
      ),
      GoRoute(
        path: '/client/jobs/:jobId/quotes',
        pageBuilder: (context, state) {
          final job = state.extra as Map<String, dynamic>? ?? {};
          final jobId = int.tryParse(state.pathParameters['jobId'] ?? '0') ?? 0;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: QuotesReceivedScreen(jobId: jobId, jobDetails: job),
          );
        },
      ),
      GoRoute(
        path: '/client/quote-details',
        pageBuilder: (context, state) {
          final quote = state.extra as Quotation;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: QuoteDetailsScreen(quotation: quote),
          );
        },
      ),
      GoRoute(
        path: '/client/chat/:userId',
        pageBuilder: (context, state) {
          final userId = int.tryParse(state.pathParameters['userId'] ?? '0') ?? 0;
          final extra = state.extra as Map<String, dynamic>?;
          final name = extra?['name'] as String? ?? 'User';
          final jobTitle = extra?['jobTitle'] as String?;
          final jobBudget = extra?['jobBudget'] as String?;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: ChatScreen(
              otherUserId: userId,
              otherUserName: name,
              jobTitle: jobTitle,
              jobBudget: jobBudget,
            ),
          );
        },
      ),
      GoRoute(
        path: '/worker/home',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const WorkerHomeScreen(),
        ),
      ),
      GoRoute(
        path: '/worker/chat',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const ChatListScreen(showBottomNav: false),
        ),
      ),
      GoRoute(
        path: '/worker/chat/:userId',
        pageBuilder: (context, state) {
          final userId = int.tryParse(state.pathParameters['userId'] ?? '0') ?? 0;
          final extra = state.extra as Map<String, dynamic>?;
          final name = extra?['name'] as String? ?? 'User';
          final jobTitle = extra?['jobTitle'] as String?;
          final jobBudget = extra?['jobBudget'] as String?;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: ChatScreen(
              otherUserId: userId,
              otherUserName: name,
              jobTitle: jobTitle,
              jobBudget: jobBudget,
            ),
          );
        },
      ),
      GoRoute(
        path: '/worker/job-details',
        pageBuilder: (context, state) {
          final job = state.extra as Job;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: JobDetailsScreen(job: job),
          );
        },
      ),
      GoRoute(
        path: '/worker/send-quote',
        pageBuilder: (context, state) {
          final job = state.extra as Job;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: SendQuoteScreen(job: job),
          );
        },
      ),
      GoRoute(
        path: '/worker/profile',
        pageBuilder: (context, state) => SevaMotion.fadeSlidePage(
          key: state.pageKey,
          child: const WorkerProfileScreen(showBackButton: true),
        ),
      ),
      GoRoute(
        path: '/worker/jobs/:jobId/timeline',
        pageBuilder: (context, state) {
          final jobId = int.tryParse(state.pathParameters['jobId'] ?? '0') ?? 0;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: WorkerJobTimelineScreen(jobId: jobId),
          );
        },
      ),
      GoRoute(
        path: '/client/worker/:workerId',
        pageBuilder: (context, state) {
          final workerId = int.tryParse(state.pathParameters['workerId'] ?? '0') ?? 0;
          return SevaMotion.fadeSlidePage(
            key: state.pageKey,
            child: PublicWorkerProfileScreen(workerId: workerId),
          );
        },
      ),
    ],
  );
});
