import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/data_sharing/presentation/screens/data_sharing_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/phone_sign_in_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/contracts/presentation/screens/contract_farming_screen.dart';
import '../../features/diagnosis/presentation/screens/diagnosis_screen.dart';
import '../../features/diagnosis/presentation/screens/symptom_check_screen.dart';
import '../../features/advisory/presentation/screens/admin_experts_screen.dart';
import '../../features/credit_desk/presentation/screens/credit_desk_screen.dart';
import '../../features/advisory/presentation/screens/advisory_desk_screen.dart';
import '../../features/feasibility/presentation/screens/feasibility_screen.dart';
import '../../features/ledger/presentation/screens/ledger_screen.dart';
import '../../features/ledger/presentation/screens/sale_screen.dart';
import '../../features/ledger/presentation/screens/statement_screen.dart';
import '../../features/expert/presentation/screens/expert_list_screen.dart';
import '../../features/farm/presentation/screens/readiness_screen.dart';
import '../../features/farm_records/presentation/screens/farm_record_screen.dart';
import '../../features/financing/presentation/screens/apply_loan_screen.dart';
import '../../features/financing/presentation/screens/loan_offers_screen.dart';
import '../../features/financing/presentation/screens/loan_status_screen.dart';
import '../../features/financing/presentation/screens/repayment_dashboard_screen.dart';
import '../../features/group_buying/presentation/screens/group_buying_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/inputs/presentation/screens/input_marketplace_screen.dart';
import '../../features/inputs/presentation/screens/subsidy_tracking_screen.dart';
import '../../features/labor_management/presentation/screens/labor_dashboard_screen.dart';
import '../../features/traceability/presentation/screens/traceability_screen.dart';
import '../../features/community/presentation/screens/community_board_screen.dart';
import '../../features/iot_devices/presentation/screens/iot_dashboard_screen.dart';
import '../../features/knowledge/presentation/screens/knowledge_base_screen.dart';
import '../../features/knowledge/presentation/screens/crop_detail_screen.dart';
import '../../features/knowledge/presentation/screens/livestock_detail_screen.dart';
import '../../features/knowledge/presentation/screens/pest_disease_detail_screen.dart';
import '../../features/market_prices/presentation/screens/market_price_screen.dart';
import '../../features/marketplace/presentation/screens/marketplace_screen.dart';
import '../../features/marketplace/presentation/screens/offers_screen.dart';
import '../../features/marketplace/presentation/screens/sell_produce_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/sync_ui/presentation/screens/sync_screen.dart';
import '../../features/savings/presentation/screens/savings_group_screen.dart';
import '../../features/services/presentation/screens/services_screen.dart';
import '../../features/shell/presentation/screens/app_shell.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/weather/presentation/screens/weather_screen.dart';
import '../../features/transport/presentation/screens/transport_screen.dart';
import '../../features/government/presentation/screens/government_desk_screen.dart';

/// Set false with --dart-define=REQUIRE_AUTH=false to browse without signing in.
const requireAuth = bool.fromEnvironment('REQUIRE_AUTH', defaultValue: true);

final appRouterProvider = Provider<GoRouter>((ref) {
  // The router must be created once. Watching the auth state here would build
  // a new router (back at the splash screen) on every sign-in, which tears
  // down the screen that is mid-registration. Instead the router is told to
  // re-run its redirect when auth changes.
  final authChanged = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, _) => authChanged.value++);
  ref.onDispose(authChanged.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: authChanged,
    // Sign-in is required by default. For local testing without an account,
    // run with --dart-define=REQUIRE_AUTH=false.
    redirect: (context, state) {
      if (!requireAuth) return null;
      final authState = ref.read(authStateProvider);
      // Wait for auth to initialize
      if (authState.isLoading) return null;

      final user = authState.value;
      final loc = state.matchedLocation;

      // Unprotected routes
      if (loc == '/' || loc == '/onboarding') return null;

      final isAuthRoute = loc == '/login' || loc == '/login/phone' || loc == '/register';

      // Security Guard: Prevent unauthenticated deep-linking
      if (user == null && !isAuthRoute) {
        return '/login';
      }

      // If securely authed, don't let them hit login again
      if (user != null && isAuthRoute) {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/login/phone', builder: (context, state) => const PhoneSignInScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/marketplace',
            builder: (context, state) => const MarketplaceScreen(),
            routes: [
              GoRoute(
                path: 'sell',
                builder: (context, state) => const SellProduceScreen(),
              ),
              GoRoute(
                path: 'offers',
                builder: (context, state) => const OffersScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/financing',
            builder: (context, state) => const LoanStatusScreen(),
            routes: [
              GoRoute(
                path: 'apply',
                builder: (context, state) => const ApplyLoanScreen(),
              ),
              GoRoute(
                path: 'offers',
                builder: (context, state) => const LoanOffersScreen(),
              ),
              GoRoute(
                path: 'repayments',
                builder: (context, state) => const RepaymentDashboardScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/expert',
            builder: (context, state) => const ExpertListScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
            routes: [
              GoRoute(
                path: 'sync',
                builder: (context, state) => const SyncScreen(),
              ),
              GoRoute(
                path: 'sharing',
                builder: (context, state) => const DataSharingScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: '/services',
            builder: (context, state) => const ServicesScreen(),
          ),
          GoRoute(
            path: '/knowledge',
            builder: (context, state) => const KnowledgeBaseScreen(),
            routes: [
              GoRoute(
                path: 'crop/:id',
                builder:
                    (context, state) =>
                        CropDetailScreen(cropId: state.pathParameters['id']!),
              ),
              GoRoute(
                path: 'livestock/:id',
                builder:
                    (context, state) => LivestockDetailScreen(
                      livestockId: state.pathParameters['id']!,
                    ),
              ),
              GoRoute(
                path: 'pest/:id',
                builder:
                    (context, state) => PestDiseaseDetailScreen(
                      pestId: state.pathParameters['id']!,
                    ),
              ),
            ],
          ),
          GoRoute(
            path: '/inputs',
            builder: (context, state) => const InputMarketplaceScreen(),
            routes: [
              GoRoute(
                path: 'subsidies',
                builder: (context, state) => const SubsidyTrackingScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/savings',
            builder: (context, state) => const SavingsGroupScreen(),
          ),
          GoRoute(
            path: '/diagnosis',
            builder: (context, state) => const DiagnosisScreen(),
            routes: [
              GoRoute(
                path: 'check',
                builder: (context, state) => SymptomCheckScreen(
                  type: state.uri.queryParameters['type'] ?? 'crop',
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/weather',
            builder: (context, state) => const WeatherScreen(),
          ),
          GoRoute(
            path: '/farm-records',
            builder: (context, state) => const FarmRecordScreen(),
          ),
          GoRoute(
            path: '/labor-management',
            builder: (context, state) => const LaborDashboardScreen(),
          ),
          GoRoute(
            path: '/group-buying',
            builder: (context, state) => const GroupBuyingScreen(),
          ),
          GoRoute(
            path: '/traceability',
            builder: (context, state) => const TraceabilityScreen(),
          ),
          GoRoute(
            path: '/community',
            builder: (context, state) => const CommunityBoardScreen(),
          ),
          GoRoute(
            path: '/iot-dashboard',
            builder: (context, state) => const IotDashboardScreen(),
          ),
          GoRoute(
            path: '/market-prices',
            builder: (context, state) => const MarketPriceScreen(),
          ),
          GoRoute(
            path: '/credit-desk',
            builder: (context, state) => const CreditDeskScreen(),
          ),
          GoRoute(
            path: '/admin/experts',
            builder: (context, state) => const AdminExpertsScreen(),
          ),
          GoRoute(
            path: '/readiness',
            builder: (context, state) => const ReadinessScreen(),
          ),
          GoRoute(
            path: '/transport',
            builder: (context, state) => const TransportScreen(),
          ),
          GoRoute(
            path: '/gov-desk',
            builder: (context, state) => const GovernmentDeskScreen(),
          ),
          GoRoute(
            path: '/advisory-desk',
            builder: (context, state) => const AdvisoryDeskScreen(),
          ),
          GoRoute(
            path: '/feasibility',
            builder: (context, state) => const FeasibilityScreen(),
          ),
          GoRoute(
            path: '/statement',
            builder: (context, state) => const StatementScreen(),
          ),
          GoRoute(
            path: '/ledger',
            builder: (context, state) => const LedgerScreen(),
            routes: [
              GoRoute(
                path: 'sale',
                builder: (context, state) => const SaleScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/contracts',
            builder: (context, state) => const ContractFarmingScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
