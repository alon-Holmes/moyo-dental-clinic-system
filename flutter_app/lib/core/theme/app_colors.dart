import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();

  // Brand Sky Blue & Cyan palette matching the reference design
  static const Color skyBlue = Color(0xFF269CD1);
  static const Color skyBlueBright = Color(0xFF2BA8DF);
  static const Color skyBlueDeep = Color(0xFF1A7EA8);
  static const Color cyanAccent = Color(0xFF3CC5E8);
  static const Color cyanTeal = Color(0xFF1C7FA2);
  static const Color softCyanTint = Color(0xFFEBF6FB);
  static const Color softSkySurface = Color(0xFFF1F8FC);

  // Light Surfaces & Neutrals
  static const Color lightBackground = Color(0xFFF4F9FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFF0F5F8);
  static const Color lightBorder = Color(0xFFE2EEF4);
  static const Color lightTextPrimary = Color(0xFF152232);
  static const Color lightTextSecondary = Color(0xFF6B7C8E);

  // Dark Surfaces & Neutrals
  static const Color darkBackground = Color(0xFF0A1520);
  static const Color darkSurface = Color(0xFF122334);
  static const Color darkSurfaceElevated = Color(0xFF192F45);
  static const Color darkBorder = Color(0xFF243E57);
  static const Color darkTextPrimary = Color(0xFFF1F7FB);
  static const Color darkTextSecondary = Color(0xFF9CB4C9);

  // Semantic Clinical Colors
  static const Color success = Color(0xFF16A34A);
  static const Color successSoft = Color(0xFFE8F8EE);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0xFFFEF6E4);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEECEC);
  static const Color whatsappGreen = Color(0xFF22C55E);
  static const Color starAmber = Color(0xFFFBBF24);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF2294C9), Color(0xFF39C1E6)],
  );

  static const LinearGradient heroHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF3EB7D2), Color(0xFF1E7B9C), Color(0xFF2990B3)],
  );

  static const LinearGradient darkCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF14293D), Color(0xFF0E1D2C)],
  );
}
