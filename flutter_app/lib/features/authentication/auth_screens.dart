import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/widgets/dental_ui_kit.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authProvider.notifier).signInWithEmail(
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
    if (ok && mounted) {
      final role = ref.read(authProvider).session?.role ?? AppRole.patient;
      context.go(_routeForRole(role));
    }
  }

  Future<void> _forgotPassword() async {
    final ctrl = TextEditingController(text: _emailCtrl.text);
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Registered Email Address'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Send Link')),
        ],
      ),
    );
    if (email != null && email.trim().isNotEmpty && mounted) {
      final msg = await ref.read(authProvider.notifier).sendPasswordReset(email);
      if (mounted && msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  String _routeForRole(AppRole role) {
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

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset('assets/images/dental_clinic_logo.jpg', width: 44, height: 44),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Moyo Dental', style: Theme.of(context).textTheme.titleLarge, overflow: TextOverflow.ellipsis),
                                  Text('Clinical & Patient Portal', style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircularIconBadge(
                        icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                        onTap: () => ref.read(themeModeProvider.notifier).toggle(),
                        tooltip: 'Toggle Theme',
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SoftClinicCard(
                    padding: const EdgeInsets.all(22),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Welcome Back', style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 4),
                          Text(
                            'Sign in with your Patient, Doctor, Receptionist, or Admin account.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 20),
                          if (auth.errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.dangerSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                auth.errorMessage!,
                                style: const TextStyle(color: AppColors.danger, fontSize: 13),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            validator: AppValidators.email,
                            decoration: const InputDecoration(
                              labelText: 'Email Address',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: _obscure,
                            validator: AppValidators.password,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _forgotPassword,
                              child: const Text('Forgot Password?'),
                            ),
                          ),
                          const SizedBox(height: 6),
                          SkyGradientButton(
                            label: 'Sign In',
                            isLoading: auth.isLoading,
                            onPressed: _submit,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: auth.isLoading
                                ? null
                                : () async {
                                    final ok = await ref.read(authProvider.notifier).signInWithGoogle();
                                    if (ok && context.mounted) {
                                      final role = ref.read(authProvider).session?.role ?? AppRole.patient;
                                      context.go(_routeForRole(role));
                                    }
                                  },
                            icon: const Icon(Icons.g_mobiledata_rounded, size: 26, color: AppColors.skyBlue),
                            label: const Text('Google Sign-In', overflow: TextOverflow.ellipsis),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('New patient?'),
                              TextButton(
                                onPressed: () => context.go('/auth/signup'),
                                child: const Text('Create Account'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!SupabaseService.isReady) ...[
                    const SizedBox(height: 18),
                    SoftClinicCard(
                      padding: const EdgeInsets.all(16),
                      color: isDark ? AppColors.darkSurfaceElevated : AppColors.softCyanTint,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.science_outlined, size: 18, color: AppColors.skyBlue),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Offline Sandbox Portals',
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.skyBlueDeep),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _DemoPortalChip(
                                label: 'Patient App',
                                icon: Icons.person_outline,
                                onTap: () {
                                  ref.read(authProvider.notifier).enterDemoRole(AppRole.patient);
                                  context.go('/patient');
                                },
                              ),
                              _DemoPortalChip(
                                label: 'Doctor Portal',
                                icon: Icons.medical_services_outlined,
                                onTap: () {
                                  ref.read(authProvider.notifier).enterDemoRole(AppRole.doctor);
                                  context.go('/doctor');
                                },
                              ),
                              _DemoPortalChip(
                                label: 'Receptionist',
                                icon: Icons.support_agent_outlined,
                                onTap: () {
                                  ref.read(authProvider.notifier).enterDemoRole(AppRole.receptionist);
                                  context.go('/receptionist');
                                },
                              ),
                              _DemoPortalChip(
                                label: 'Admin Web/App',
                                icon: Icons.admin_panel_settings_outlined,
                                onTap: () {
                                  ref.read(authProvider.notifier).enterDemoRole(AppRole.clinicAdmin);
                                  context.go('/admin');
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    SoftClinicCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      color: isDark ? AppColors.darkSurfaceElevated : AppColors.successSoft,
                      child: const Row(
                        children: [
                          Icon(Icons.cloud_done_rounded, size: 18, color: AppColors.success),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Connected to Live Supabase Auth & PostgreSQL',
                              style: TextStyle(color: AppColors.success, fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoPortalChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _DemoPortalChip({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: AppColors.skyBlue),
      label: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      onPressed: onTap,
    );
  }
}

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authProvider.notifier).registerPatient(
          fullName: _nameCtrl.text,
          email: _emailCtrl.text,
          phone: _phoneCtrl.text,
          password: _passwordCtrl.text,
        );
    if (ok && mounted) {
      context.go('/patient');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: CircularIconBadge(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => context.go('/auth/signin'),
          ),
        ),
        title: const Text('Patient Registration'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SoftClinicCard(
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Create Patient Account', style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        'Your phone number is stored as patient contact info (no paid SMS OTP required).',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      if (auth.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(auth.errorMessage!, style: const TextStyle(color: AppColors.lightTextPrimary)),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextFormField(
                        controller: _nameCtrl,
                        validator: (v) => AppValidators.requiredField(v, label: 'Full name'),
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        validator: AppValidators.email,
                        decoration: const InputDecoration(
                          labelText: 'Email Address',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        validator: AppValidators.phone,
                        decoration: const InputDecoration(
                          labelText: 'Contact Phone (+91...)',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: true,
                        validator: AppValidators.password,
                        decoration: const InputDecoration(
                          labelText: 'Password (min 8 chars)',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SkyGradientButton(
                        label: 'Create Account',
                        isLoading: auth.isLoading,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
