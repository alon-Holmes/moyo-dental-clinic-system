import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../features/admin/admin_dashboard_screen.dart';
import '../../features/authentication/auth_screens.dart';
import '../../features/authentication/onboarding_screen.dart';
import '../../features/doctor/doctor_dashboard_screen.dart';
import '../../features/patient/patient_shell_screen.dart';
import '../../features/receptionist/receptionist_dashboard_screen.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/auth_provider.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (_, _) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  String homeForRole(AppRole role) {
    switch (role) {
      case AppRole.patient:
        return '/patient';
      case AppRole.doctor:
        return '/doctor';
      case AppRole.receptionist:
        return '/receptionist';
      case AppRole.clinicAdmin:
      case AppRole.superAdmin:
        return '/admin';
    }
  }

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (BuildContext context, GoRouterState state) {
      final auth = ref.read(authProvider);
      final path = state.uri.path;
      final session = auth.session;

      if (session == null) {
        if (path == '/' && auth.onboardingSeen) return '/auth/signin';
        if (path == '/' || path.startsWith('/auth')) return null;
        return auth.onboardingSeen ? '/auth/signin' : '/';
      }

      final expectedHome = homeForRole(session.role);
      if (path == '/' || path.startsWith('/auth')) {
        return expectedHome;
      }
      if (path.startsWith('/admin') && !session.role.isAdmin) {
        return expectedHome;
      }
      if (path.startsWith('/doctor') && session.role != AppRole.doctor && !session.role.isAdmin) {
        return expectedHome;
      }
      if (path.startsWith('/receptionist') && session.role != AppRole.receptionist && !session.role.isAdmin) {
        return expectedHome;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/auth/signin',
        builder: (_, _) => const SignInScreen(),
      ),
      GoRoute(
        path: '/auth/signup',
        builder: (_, _) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/patient',
        builder: (_, _) => const PatientShellScreen(),
      ),
      GoRoute(
        path: '/doctor',
        builder: (_, _) => const DoctorDashboardScreen(),
      ),
      GoRoute(
        path: '/receptionist',
        builder: (_, _) => const ReceptionistDashboardScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, _) => const AdminDashboardScreen(),
      ),
    ],
  );
});
