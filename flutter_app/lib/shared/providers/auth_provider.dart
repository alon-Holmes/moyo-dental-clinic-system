import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/env_config.dart';
import '../../core/services/supabase_service.dart';
import '../models/models.dart';
import 'clinic_state_provider.dart';

class AuthState {
  final UserSession? session;
  final bool isLoading;
  final String? errorMessage;
  final bool onboardingSeen;

  const AuthState({
    this.session,
    this.isLoading = false,
    this.errorMessage,
    this.onboardingSeen = false,
  });

  bool get isAuthenticated => session != null;

  AuthState copyWith({
    UserSession? session,
    bool clearSession = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    bool? onboardingSeen,
  }) =>
      AuthState(
        session: clearSession ? null : (session ?? this.session),
        isLoading: isLoading ?? this.isLoading,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        onboardingSeen: onboardingSeen ?? this.onboardingSeen,
      );
}

class AuthController extends Notifier<AuthState> {
  bool _googleInitialized = false;

  @override
  AuthState build() => const AuthState();

  void completeOnboarding() {
    state = state.copyWith(onboardingSeen: true, clearError: true);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
    AppRole? expectedRoleHint,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    if (SupabaseService.isReady) {
      try {
        final client = SupabaseService.clientOrNull!;
        final res = await client.auth.signInWithPassword(
          email: email.trim(),
          password: password,
        );
        final user = res.user;
        if (user == null) {
          state = state.copyWith(isLoading: false, errorMessage: 'Sign-in failed.');
          return false;
        }
        final session = await _loadSupabaseSession(client, user);
        state = state.copyWith(session: session, isLoading: false, onboardingSeen: true);
        return true;
      } on AuthException catch (e) {
        state = state.copyWith(isLoading: false, errorMessage: e.message);
        return false;
      } catch (e) {
        state = state.copyWith(isLoading: false, errorMessage: 'Authentication error: $e');
        return false;
      }
    }

    // Demo / Unconfigured Supabase mode: match demo credentials or role hint
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final normalized = email.trim().toLowerCase();
    AppRole resolvedRole = expectedRoleHint ?? AppRole.patient;
    if (normalized.contains('admin')) resolvedRole = AppRole.clinicAdmin;
    if (normalized.contains('doctor') || normalized.contains('sarah') || normalized.contains('david')) {
      resolvedRole = AppRole.doctor;
    }
    if (normalized.contains('reception')) resolvedRole = AppRole.receptionist;

    final demoSession = _buildDemoSessionForRole(resolvedRole, customEmail: email.trim());
    state = state.copyWith(session: demoSession, isLoading: false, onboardingSeen: true);
    return true;
  }

  Future<bool> registerPatient({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    if (SupabaseService.isReady) {
      try {
        final client = SupabaseService.clientOrNull!;
        final res = await client.auth.signUp(
          email: email.trim(),
          password: password,
          emailRedirectTo: EnvConfig.oauthRedirectUrl,
          data: {
            'full_name': fullName.trim(),
            'phone': phone.trim(),
          },
        );
        if (res.user == null) {
          state = state.copyWith(isLoading: false, errorMessage: 'Could not register account.');
          return false;
        }
        if (res.session == null) {
          state = state.copyWith(
            isLoading: false,
            errorMessage: 'Verification email sent! Please verify your inbox and sign in.',
          );
          return false;
        }
        final session = await _loadSupabaseSession(client, res.user!);
        state = state.copyWith(session: session, isLoading: false, onboardingSeen: true);
        return true;
      } on AuthException catch (e) {
        state = state.copyWith(isLoading: false, errorMessage: e.message);
        return false;
      }
    }

    // Demo sandbox registration creates a real Patient record in ClinicController
    final patient = ref.read(clinicProvider.notifier).registerPatient(
          fullName: fullName,
          phone: phone,
          email: email,
        );
    state = state.copyWith(
      isLoading: false,
      onboardingSeen: true,
      session: UserSession(
        userId: 'demo-user-${patient.id}',
        clinicId: ClinicController.defaultClinicId,
        email: email.trim(),
        fullName: fullName.trim(),
        phone: phone.trim(),
        role: AppRole.patient,
        patientId: patient.id,
        isDemoMode: true,
      ),
    );
    return true;
  }

  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);

    if (!SupabaseService.isReady) {
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            'Google Sign-In requires SUPABASE_URL, SUPABASE_ANON_KEY, and GOOGLE_WEB_CLIENT_ID in .env. Use Email Sign-In or Demo Role Switcher in offline mode.',
      );
      return false;
    }

    try {
      final client = SupabaseService.clientOrNull!;
      if (kIsWeb) {
        await client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: Uri.base.origin,
        );
        state = state.copyWith(isLoading: false);
        return true;
      }

      if (!EnvConfig.isGoogleOAuthConfigured) {
        await client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: EnvConfig.oauthRedirectUrl,
        );
        state = state.copyWith(isLoading: false);
        return true;
      }

      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize(
          clientId: EnvConfig.googleAndroidClientId.isEmpty ? null : EnvConfig.googleAndroidClientId,
          serverClientId: EnvConfig.googleWebClientId,
        );
        _googleInitialized = true;
      }

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        state = state.copyWith(isLoading: false, errorMessage: 'Missing Google ID token.');
        return false;
      }
      final res = await client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
      if (res.user == null) {
        state = state.copyWith(isLoading: false, errorMessage: 'Google authentication failed.');
        return false;
      }
      final session = await _loadSupabaseSession(client, res.user!);
      state = state.copyWith(session: session, isLoading: false, onboardingSeen: true);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: 'Google Sign-In failed: $e');
      return false;
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    if (SupabaseService.isReady) {
      try {
        await SupabaseService.clientOrNull!.auth.resetPasswordForEmail(
          email.trim(),
          redirectTo: EnvConfig.oauthRedirectUrl,
        );
        return 'Password recovery link sent to ${email.trim()}.';
      } on AuthException catch (e) {
        return e.message;
      }
    }
    return 'Demo Mode: Password recovery instructions would be emailed to ${email.trim()} via Supabase Auth.';
  }

  /// Demo-only role switcher (disabled whenever live Supabase backend is connected).
  void enterDemoRole(AppRole role) {
    if (SupabaseService.isReady) return;
    state = state.copyWith(
      session: _buildDemoSessionForRole(role),
      onboardingSeen: true,
      clearError: true,
    );
  }

  Future<void> signOut() async {
    if (SupabaseService.isReady) {
      await SupabaseService.clientOrNull?.auth.signOut();
    }
    state = state.copyWith(clearSession: true, clearError: true);
  }

  UserSession _buildDemoSessionForRole(AppRole role, {String? customEmail}) {
    switch (role) {
      case AppRole.patient:
        return UserSession(
          userId: 'u-pat-1',
          clinicId: ClinicController.defaultClinicId,
          email: customEmail ?? 'neha.sharma@example.com',
          fullName: 'Neha Sharma',
          phone: '+91 98201 44556',
          role: AppRole.patient,
          patientId: 'pat-1',
          isDemoMode: true,
        );
      case AppRole.doctor:
        return UserSession(
          userId: 'u-doc-2',
          clinicId: ClinicController.defaultClinicId,
          email: customEmail ?? 'sarah.johnson@moyodental.in',
          fullName: 'Dr. Sarah Johnson',
          phone: '+91 98200 22334',
          role: AppRole.doctor,
          doctorId: 'doc-2',
          isDemoMode: true,
        );
      case AppRole.receptionist:
        return UserSession(
          userId: 'u-rec-1',
          clinicId: ClinicController.defaultClinicId,
          email: customEmail ?? 'reception@moyodental.in',
          fullName: 'Priya Nair',
          phone: '+91 98200 12345',
          role: AppRole.receptionist,
          isDemoMode: true,
        );
      case AppRole.clinicAdmin:
      case AppRole.superAdmin:
        return UserSession(
          userId: 'u-adm-1',
          clinicId: ClinicController.defaultClinicId,
          email: customEmail ?? 'admin@moyodental.in',
          fullName: 'Dr. Arjun Mehta',
          phone: '+91 98200 99999',
          role: AppRole.clinicAdmin,
          isDemoMode: true,
        );
    }
  }

  Future<UserSession> _loadSupabaseSession(SupabaseClient client, User user) async {
    String clinicId = ClinicController.defaultClinicId;
    String? branchId;
    AppRole role = AppRole.patient;
    String fullName = (user.userMetadata?['full_name'] as String?) ?? (user.email ?? 'User');
    String? phone = user.userMetadata?['phone'] as String?;
    String? avatarUrl = user.userMetadata?['avatar_url'] as String?;
    String? patientId;
    String? doctorId;

    try {
      final member = await client
          .from('clinic_members')
          .select('clinic_id, branch_id, role')
          .eq('user_id', user.id)
          .eq('is_active', true)
          .maybeSingle();

      if (member != null) {
        clinicId = member['clinic_id'] as String? ?? clinicId;
        branchId = member['branch_id'] as String?;
        role = AppRole.fromDb(member['role'] as String?);
      }

      final profile = await client
          .from('profiles')
          .select('full_name, phone, avatar_url')
          .eq('id', user.id)
          .maybeSingle();

      if (profile != null) {
        fullName = profile['full_name'] as String? ?? fullName;
        phone = profile['phone'] as String? ?? phone;
        avatarUrl = profile['avatar_url'] as String? ?? avatarUrl;
      }

      if (role == AppRole.patient) {
        final p = await client.from('patients').select('id').eq('user_id', user.id).maybeSingle();
        patientId = p?['id'] as String?;
      } else if (role == AppRole.doctor) {
        final d = await client.from('doctors').select('id').eq('user_id', user.id).maybeSingle();
        doctorId = d?['id'] as String?;
      }

      // Sync live clinic tables without blocking auth sign-in
      ref.read(clinicProvider.notifier).syncFromSupabase();
    } catch (_) {
      // Tables may not be migrated yet; session still succeeds cleanly with safe defaults
    }

    return UserSession(
      userId: user.id,
      clinicId: clinicId,
      branchId: branchId,
      email: user.email ?? '',
      fullName: fullName,
      phone: phone,
      avatarUrl: avatarUrl,
      role: role,
      patientId: patientId,
      doctorId: doctorId,
      isDemoMode: false,
    );
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
