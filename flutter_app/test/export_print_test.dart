import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dental_clinic_app/core/services/export_print_service.dart';
import 'package:dental_clinic_app/shared/providers/clinic_state_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('generates valid A4 PDF bytes for all 9 document types', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final state = container.read(clinicProvider);

    final payloads = [
      ExportPrintService.patientProfilePayload(state.patients.first),
      ExportPrintService.appointmentPayload(state.appointments.first),
      ExportPrintService.invoicePayload(state.invoices.last),
      ExportPrintService.receiptPayload(state.payments.first),
      ExportPrintService.prescriptionPayload(state.prescriptions.first),
      ExportPrintService.treatmentReportPayload(state.patients.first, state.treatments),
      ExportPrintService.doctorSchedulePayload(state.doctors.first, state.schedules),
      ExportPrintService.dailyAppointmentReportPayload(DateTime.now(), state.appointments),
      ExportPrintService.monthlyRevenueReportPayload(
        month: DateTime.now(),
        invoices: state.invoices,
        expenses: state.expenses,
      ),
    ];

    expect(payloads.length, 9);
    for (final p in payloads) {
      final pdfBytes = await ExportPrintService.buildA4Pdf(
        clinic: state.clinic,
        settings: state.settings,
        payload: p,
      );
      expect(pdfBytes.length, greaterThan(800));
      // Verify PDF file signature (%PDF-)
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    }
  });

  test('generates ESC/POS thermal printer bytes for invoice', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final state = container.read(clinicProvider);

    final escBytes = await ExportPrintService.buildThermalReceiptBytes(
      clinic: state.clinic,
      payload: ExportPrintService.invoicePayload(state.invoices.last),
    );
    expect(escBytes, isNotEmpty);
    expect(escBytes.length, greaterThan(100));
  });
}
