import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dental_clinic_app/core/services/whatsapp_service.dart';
import 'package:dental_clinic_app/core/utils/formatters.dart';
import 'package:dental_clinic_app/core/utils/validators.dart';
import 'package:dental_clinic_app/shared/models/models.dart';
import 'package:dental_clinic_app/shared/providers/clinic_state_provider.dart';

void main() {
  group('Currency & GST Billing Calculations', () {
    test('formats INR currency with ₹ symbol', () {
      expect(AppFormatters.inr(6500), '₹6,500.00');
      expect(AppFormatters.inr(125000, showDecimals: false), '₹1,25,000');
    });

    test('computes intra-state CGST + SGST with discount accurately', () {
      final calc = GstCalculation.compute(
        lines: [
          (quantity: 1, unitPrice: 6500.0, taxRate: 18.0),
          (quantity: 2, unitPrice: 1200.0, taxRate: 0.0),
        ],
        discountAmount: 890.0,
        isGstEnabled: true,
        isInterState: false,
      );
      expect(calc.subtotal, 8900.0);
      expect(calc.discount, 890.0);
      expect(calc.taxableAmount, 8010.0);
      // 10% discount reduces 1170 tax by 10% -> 1053.0 (526.5 + 526.5)
      expect(calc.totalTax, 1053.0);
      expect(calc.cgst, 526.5);
      expect(calc.sgst, 526.5);
      expect(calc.igst, 0.0);
      expect(calc.grandTotal, 9063.0);
    });

    test('computes Non-GST invoice with zero tax', () {
      final calc = GstCalculation.compute(
        lines: [(quantity: 1, unitPrice: 5500.0, taxRate: 18.0)],
        isGstEnabled: false,
      );
      expect(calc.totalTax, 0.0);
      expect(calc.grandTotal, 5500.0);
    });
  });

  group('Appointment Booking, Scheduling & Double-Booking Guard', () {
    test('prevents overlapping double booking for same doctor and slot', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(clinicProvider.notifier);
      final targetDate = DateTime.now().add(const Duration(days: 3));
      // Ensure weekday (Mon-Sat)
      final bookDate = targetDate.weekday == DateTime.sunday
          ? targetDate.add(const Duration(days: 1))
          : targetDate;

      final first = await ctrl.bookAppointment(
        patientId: 'pat-1',
        doctorId: 'doc-2',
        serviceId: 'srv-1', // 30 min
        date: bookDate,
        startTime: '10:00',
      );
      expect(first.status, AppointmentStatus.confirmed);

      // Concurrent/duplicate booking at 10:00 or overlapping 10:15 must throw DoubleBookingException
      await expectLater(
        ctrl.bookAppointment(
          patientId: 'pat-2',
          doctorId: 'doc-2',
          serviceId: 'srv-1',
          date: bookDate,
          startTime: '10:00',
        ),
        throwsA(isA<DoubleBookingException>()),
      );

      await expectLater(
        ctrl.bookAppointment(
          patientId: 'pat-2',
          doctorId: 'doc-2',
          serviceId: 'srv-1',
          date: bookDate,
          startTime: '10:15',
        ),
        throwsA(isA<DoubleBookingException>()),
      );

      // Booked slot 10:00 should no longer appear in available slots
      final openSlots = ctrl.availableSlotsForDoctor(doctorId: 'doc-2', date: bookDate);
      expect(openSlots.contains('10:00'), isFalse);
      expect(openSlots.contains('10:30'), isTrue);
    });
  });

  group('Role-Based Access Control (RBAC) for Medical Records', () {
    test('blocks receptionist and unassigned doctor; allows assigned doctor and self-patient', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ctrl = container.read(clinicProvider.notifier);

      const receptionist = UserSession(
        userId: 'u-rec-1',
        clinicId: ClinicController.defaultClinicId,
        email: 'reception@moyodental.in',
        fullName: 'Priya Nair',
        role: AppRole.receptionist,
      );
      expect(
        () => ctrl.getAuthorizedMedicalRecords(session: receptionist, patientId: 'pat-1'),
        throwsA(isA<UnauthorizedMedicalAccessException>()),
      );

      // Dr. James Carter (doc-4) has no appointments/treatments with pat-1
      const unassignedDoctor = UserSession(
        userId: 'u-doc-4',
        clinicId: ClinicController.defaultClinicId,
        email: 'james@moyodental.in',
        fullName: 'Dr. James Carter',
        role: AppRole.doctor,
        doctorId: 'doc-4',
      );
      expect(
        () => ctrl.getAuthorizedMedicalRecords(session: unassignedDoctor, patientId: 'pat-1'),
        throwsA(isA<UnauthorizedMedicalAccessException>()),
      );

      // Dr. Sarah Johnson (doc-2) IS assigned to pat-1
      const assignedDoctor = UserSession(
        userId: 'u-doc-2',
        clinicId: ClinicController.defaultClinicId,
        email: 'sarah@moyodental.in',
        fullName: 'Dr. Sarah Johnson',
        role: AppRole.doctor,
        doctorId: 'doc-2',
      );
      final records = ctrl.getAuthorizedMedicalRecords(session: assignedDoctor, patientId: 'pat-1');
      expect(records, isNotEmpty);

      // Cross-patient access blocked for another patient
      const otherPatient = UserSession(
        userId: 'u-pat-2',
        clinicId: ClinicController.defaultClinicId,
        email: 'rohan@example.com',
        fullName: 'Rohan Verma',
        role: AppRole.patient,
        patientId: 'pat-2',
      );
      expect(
        () => ctrl.getAuthorizedMedicalRecords(session: otherPatient, patientId: 'pat-1'),
        throwsA(isA<UnauthorizedMedicalAccessException>()),
      );
    });
  });

  group('Payments, Validators & WhatsApp Helpers', () {
    test('records partial then full payment and blocks overpayment', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ctrl = container.read(clinicProvider.notifier);

      final inv = ctrl.createInvoice(
        patientId: 'pat-1',
        items: const [InvoiceItem(description: 'Root Canal', unitPrice: 5000, taxRate: 0)],
        isGstInvoice: false,
      );
      expect(inv.totalAmount, 5000.0);
      expect(inv.status, InvoiceStatus.issued);

      ctrl.recordPayment(invoiceId: inv.id, amount: 2000, method: PaymentMethod.upi);
      var updated = container.read(clinicProvider).invoices.firstWhere((i) => i.id == inv.id);
      expect(updated.status, InvoiceStatus.partiallyPaid);
      expect(updated.balanceAmount, 3000.0);

      expect(
        () => ctrl.recordPayment(invoiceId: inv.id, amount: 3500, method: PaymentMethod.cash),
        throwsArgumentError,
      );

      ctrl.recordPayment(invoiceId: inv.id, amount: 3000, method: PaymentMethod.card);
      updated = container.read(clinicProvider).invoices.firstWhere((i) => i.id == inv.id);
      expect(updated.status, InvoiceStatus.paid);
      expect(updated.balanceAmount, 0.0);
    });

    test('validates emails, phones, passwords, and GSTINs', () {
      expect(AppValidators.email('bad-email'), isNotNull);
      expect(AppValidators.email('patient@moyodental.in'), isNull);
      expect(AppValidators.password('1234'), isNotNull);
      expect(AppValidators.password('StrongPass123'), isNull);
      expect(AppValidators.gstinOptional('27AABCM1234F1Z5'), isNull);
      expect(AppValidators.gstinOptional('INVALID'), isNotNull);
    });

    test('builds valid Click-to-WhatsApp URI', () {
      final uri = WhatsAppService.buildClickToWhatsAppUri('9820144556', 'Hello Moyo');
      expect(uri.scheme, 'https');
      expect(uri.host, 'wa.me');
      expect(uri.path, '/919820144556');
    });
  });
}
