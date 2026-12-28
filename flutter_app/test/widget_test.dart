import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dental_clinic_app/core/services/export_print_service.dart';
import 'package:dental_clinic_app/features/export_print/document_export_sheet.dart';
import 'package:dental_clinic_app/main.dart';
import 'package:dental_clinic_app/shared/providers/clinic_state_provider.dart';

void main() {
  testWidgets('End-to-end Onboarding, Patient Portal, Booking & Responsive Desktop Admin Web',
      (WidgetTester tester) async {
    // 1. Mobile viewport test
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const ProviderScope(child: DentalClinicApp()));
    await tester.pumpAndSettle();

    expect(find.textContaining('Connect With Trusted'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    await tester.tap(find.text('Patient App'));
    await tester.pumpAndSettle();

    expect(find.text('Hi, Neha!'), findsOneWidget);
    expect(find.text('Upcoming Appointment'), findsOneWidget);
    expect(find.text('Our Services'), findsOneWidget);
    expect(find.text('Doctors near you'), findsOneWidget);

    // Navigate to Profile tab & scroll past bottom bar to tap Logout
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Medical History & Allergies'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -800));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Logout'));
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    // 2. Desktop Web Admin responsive layout test (1280x800)
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Admin Web/App'));
    await tester.pumpAndSettle();

    expect(find.text('Clinic Admin & Analytics Panel'), findsOneWidget);
    expect(find.text('Monthly Revenue'), findsOneWidget);
    expect(find.text('Doctors & Staff'), findsOneWidget);
  });

  testWidgets('DocumentExportSheet renders branded card for PNG & PDF export',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final invoice = container.read(clinicProvider).invoices.last;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: DocumentExportSheet(
              payload: ExportPrintService.invoicePayload(invoice),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Export & Print'), findsOneWidget);
    expect(find.text('Download PDF'), findsOneWidget);
    expect(find.text('Export PNG'), findsOneWidget);
    expect(find.text('Print A4'), findsOneWidget);
    expect(find.text('Thermal Print'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
  });
}
