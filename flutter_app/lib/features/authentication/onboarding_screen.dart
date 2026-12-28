import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/widgets/dental_ui_kit.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = MediaQuery.of(context).size;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetColor = isDark ? AppColors.darkSurface : Colors.white;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.heroHeaderGradient),
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxContentWidth = constraints.maxWidth > 540 ? 480.0 : constraints.maxWidth;
              return Center(
                child: SizedBox(
                  width: maxContentWidth,
                  child: Column(
                    children: [
                      Expanded(
                        flex: 56,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(28),
                                  child: Image.asset(
                                    'assets/images/tooth_hero_3d.jpg',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 44,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.topCenter,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.fromLTRB(
                                28,
                                56,
                                28,
                                24 + MediaQuery.of(context).padding.bottom,
                              ),
                              decoration: BoxDecoration(
                                color: sheetColor,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.12),
                                    blurRadius: 24,
                                    offset: const Offset(0, -6),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    children: [
                                      Text(
                                        'Connect With Trusted\nDoctors Instantly',
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                              fontSize: size.width < 360 ? 22 : 25,
                                              height: 1.22,
                                            ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Book dental specialists, view digital prescriptions, and manage family oral care in one place.',
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
                                      ),
                                    ],
                                  ),
                                  SkyGradientButton(
                                    label: 'Get Started',
                                    showSliderChevrons: true,
                                    onPressed: () {
                                      ref.read(authProvider.notifier).completeOnboarding();
                                      context.go('/auth/signin');
                                    },
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              top: -34,
                              child: Container(
                                width: 68,
                                height: 68,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.skyBlueDeep.withValues(alpha: 0.22),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.asset('assets/images/dental_implant_icon.jpg', fit: BoxFit.contain),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
