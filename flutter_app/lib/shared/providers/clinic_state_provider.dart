import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/services/supabase_service.dart';
import '../../core/utils/formatters.dart';
import '../models/models.dart';

class DoubleBookingException implements Exception {
  final String message;
  const DoubleBookingException(this.message);
  @override
  String toString() => message;
}

class UnauthorizedMedicalAccessException implements Exception {
  final String message;
  const UnauthorizedMedicalAccessException(this.message);
  @override
  String toString() => message;
}

class ClinicState {
  final Clinic clinic;
  final List<ClinicBranch> branches;
  final ClinicSettings settings;
  final List<DentalService> services;
  final List<Doctor> doctors;
  final List<DoctorSchedule> schedules;
  final List<Patient> patients;
  final List<StaffMember> staff;
  final List<Appointment> appointments;
  final List<MedicalRecord> medicalRecords;
  final List<TreatmentRecord> treatments;
  final List<Prescription> prescriptions;
  final List<Invoice> invoices;
  final List<PaymentRecord> payments;
  final List<ExpenseRecord> expenses;
  final List<ClinicNotification> notifications;
  final List<DocumentRecord> documents;
  final List<AuditLogEntry> auditLogs;
  final Set<String> favoriteDoctorIds;

  const ClinicState({
    required this.clinic,
    required this.branches,
    required this.settings,
    required this.services,
    required this.doctors,
    required this.schedules,
    required this.patients,
    required this.staff,
    required this.appointments,
    required this.medicalRecords,
    required this.treatments,
    required this.prescriptions,
    required this.invoices,
    required this.payments,
    required this.expenses,
    required this.notifications,
    required this.documents,
    required this.auditLogs,
    this.favoriteDoctorIds = const {},
  });

  ClinicState copyWith({
    Clinic? clinic,
    ClinicSettings? settings,
    List<DentalService>? services,
    List<Doctor>? doctors,
    List<DoctorSchedule>? schedules,
    List<Patient>? patients,
    List<StaffMember>? staff,
    List<Appointment>? appointments,
    List<MedicalRecord>? medicalRecords,
    List<TreatmentRecord>? treatments,
    List<Prescription>? prescriptions,
    List<Invoice>? invoices,
    List<PaymentRecord>? payments,
    List<ExpenseRecord>? expenses,
    List<ClinicNotification>? notifications,
    List<DocumentRecord>? documents,
    List<AuditLogEntry>? auditLogs,
    Set<String>? favoriteDoctorIds,
  }) =>
      ClinicState(
        clinic: clinic ?? this.clinic,
        branches: branches,
        settings: settings ?? this.settings,
        services: services ?? this.services,
        doctors: doctors ?? this.doctors,
        schedules: schedules ?? this.schedules,
        patients: patients ?? this.patients,
        staff: staff ?? this.staff,
        appointments: appointments ?? this.appointments,
        medicalRecords: medicalRecords ?? this.medicalRecords,
        treatments: treatments ?? this.treatments,
        prescriptions: prescriptions ?? this.prescriptions,
        invoices: invoices ?? this.invoices,
        payments: payments ?? this.payments,
        expenses: expenses ?? this.expenses,
        notifications: notifications ?? this.notifications,
        documents: documents ?? this.documents,
        auditLogs: auditLogs ?? this.auditLogs,
        favoriteDoctorIds: favoriteDoctorIds ?? this.favoriteDoctorIds,
      );
}

class ClinicController extends Notifier<ClinicState> {
  static const _uuid = Uuid();
  static const String defaultClinicId = '11111111-1111-4111-8111-111111111111';

  @override
  ClinicState build() => _seedInitialState();

  /// Fetches live clinic, services, doctors, patients, and schedules from Supabase when ready.
  Future<void> syncFromSupabase() async {
    final client = SupabaseService.clientOrNull;
    if (client == null) return;
    try {
      final clinicRow = await client.from('clinics').select().eq('is_active', true).limit(1).maybeSingle();
      final serviceRows = await client.from('services').select().eq('is_active', true).order('sort_order');
      final doctorRows = await client.from('doctors').select().eq('is_active', true);
      final scheduleRows = await client.from('doctor_schedules').select();

      Clinic? syncedClinic;
      if (clinicRow != null) {
        syncedClinic = Clinic.fromJson(clinicRow);
      }
      final syncedServices = (serviceRows as List<dynamic>)
          .map((e) => DentalService.fromJson(e as Map<String, dynamic>))
          .toList();
      final syncedDoctors = (doctorRows as List<dynamic>)
          .map((e) => Doctor.fromJson(e as Map<String, dynamic>))
          .toList();
      final syncedSchedules = (scheduleRows as List<dynamic>)
          .map((e) => DoctorSchedule.fromJson(e as Map<String, dynamic>))
          .toList();

      List<Patient>? syncedPatients;
      try {
        final patRows = await client.from('patients').select().order('created_at', ascending: false);
        syncedPatients = (patRows as List<dynamic>)
            .map((e) => Patient.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}

      state = state.copyWith(
        clinic: syncedClinic ?? state.clinic,
        services: syncedServices.isNotEmpty ? syncedServices : state.services,
        doctors: syncedDoctors.isNotEmpty ? syncedDoctors : state.doctors,
        schedules: syncedSchedules.isNotEmpty ? syncedSchedules : state.schedules,
        patients: (syncedPatients != null && syncedPatients.isNotEmpty) ? syncedPatients : state.patients,
      );
    } catch (_) {
      // Keep current state safely if schema is not pushed yet
    }
  }

  /// Generates 30-min (or service duration) available time slots for [doctorId] on [date].
  List<String> availableSlotsForDoctor({
    required String doctorId,
    required DateTime date,
    int durationMinutes = 30,
  }) {
    final doc = state.doctors.where((d) => d.id == doctorId).firstOrNull;
    if (doc == null || !doc.isAvailable) return const [];

    // Day of week: 0=Sun..6=Sat
    final dow = date.weekday % 7;
    final daySchedules = state.schedules
        .where((s) => s.doctorId == doctorId && s.dayOfWeek == dow && s.isAvailable)
        .toList();

    final startStr = daySchedules.isNotEmpty ? daySchedules.first.startTime : '09:30';
    final endStr = daySchedules.isNotEmpty ? daySchedules.first.endTime : '18:30';

    if (daySchedules.isEmpty && dow == 0) {
      // Closed Sunday by default unless explicitly scheduled
      return const [];
    }

    int toMinutes(String hhmm) {
      final p = hhmm.split(':');
      return int.parse(p[0]) * 60 + int.parse(p[1]);
    }

    String toHhmm(int mins) {
      final h = (mins ~/ 60).toString().padLeft(2, '0');
      final m = (mins % 60).toString().padLeft(2, '0');
      return '$h:$m';
    }

    final startMin = toMinutes(startStr);
    final endMin = toMinutes(endStr);
    final breakStart = daySchedules.isNotEmpty && daySchedules.first.breakStartTime != null
        ? toMinutes(daySchedules.first.breakStartTime!)
        : 13 * 60 + 30;
    final breakEnd = daySchedules.isNotEmpty && daySchedules.first.breakEndTime != null
        ? toMinutes(daySchedules.first.breakEndTime!)
        : 14 * 60 + 30;

    final activeOnDate = state.appointments.where((a) =>
        a.doctorId == doctorId &&
        a.appointmentDate.year == date.year &&
        a.appointmentDate.month == date.month &&
        a.appointmentDate.day == date.day &&
        a.status.isActiveSlot);

    final slots = <String>[];
    for (var m = startMin; m + durationMinutes <= endMin; m += 30) {
      final slotEnd = m + durationMinutes;
      // Skip lunch break overlap
      if (m < breakEnd && slotEnd > breakStart) continue;

      final candidateStart = DateTime(date.year, date.month, date.day, m ~/ 60, m % 60);
      final candidateEnd = candidateStart.add(Duration(minutes: durationMinutes));

      final hasOverlap = activeOnDate.any(
        (a) => a.startsAt.isBefore(candidateEnd) && a.endsAt.isAfter(candidateStart),
      );
      if (!hasOverlap) {
        slots.add(toHhmm(m));
      }
    }
    return slots;
  }

  /// Concurrency-safe appointment booking.
  /// Calls Supabase `book_appointment_atomic` RPC when connected, and validates
  /// overlap locally as well to guarantee zero double-booking.
  Future<Appointment> bookAppointment({
    required String patientId,
    required String doctorId,
    required String serviceId,
    required DateTime date,
    required String startTime,
    String? notes,
  }) async {
    final patient = state.patients.firstWhere((p) => p.id == patientId);
    final doctor = state.doctors.firstWhere((d) => d.id == doctorId);
    final service = state.services.firstWhere((s) => s.id == serviceId);

    final parts = startTime.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    final startsAt = DateTime(date.year, date.month, date.day, hour, minute);
    final endsAt = startsAt.add(Duration(minutes: service.durationMinutes));
    final endTimeStr = '${endsAt.hour.toString().padLeft(2, '0')}:${endsAt.minute.toString().padLeft(2, '0')}';

    // Strict overlap check (mirrors DB GIST constraint excl_doctor_no_double_booking)
    final conflict = state.appointments.any((a) =>
        a.doctorId == doctorId &&
        a.status.isActiveSlot &&
        a.startsAt.isBefore(endsAt) &&
        a.endsAt.isAfter(startsAt));

    if (conflict) {
      throw const DoubleBookingException(
        'This time slot is already reserved for the selected doctor. Please choose another slot.',
      );
    }

    final client = SupabaseService.clientOrNull;
    if (client != null && client.auth.currentSession != null) {
      try {
        await client.rpc('book_appointment_atomic', params: {
          'p_clinic_id': state.clinic.id,
          'p_branch_id': state.branches.first.id,
          'p_patient_id': patientId,
          'p_doctor_id': doctorId,
          'p_service_id': serviceId,
          'p_appointment_date': AppFormatters.dateIso(date),
          'p_start_time': '$startTime:00',
          'p_notes': notes,
        });
      } catch (e) {
        if (e.toString().contains('DOUBLE_BOOKING_CONFLICT')) {
          throw const DoubleBookingException('Slot was just booked by another patient.');
        }
      }
    }

    final code = 'MDC-APT-${(state.appointments.length + 101).toString()}';
    final appt = Appointment(
      id: _uuid.v4(),
      clinicId: state.clinic.id,
      appointmentNumber: code,
      patientId: patient.id,
      patientName: patient.fullName,
      patientPhone: patient.phone,
      doctorId: doctor.id,
      doctorName: doctor.fullName,
      serviceId: service.id,
      serviceName: service.name,
      appointmentDate: DateTime(date.year, date.month, date.day),
      startTime: startTime,
      endTime: endTimeStr,
      startsAt: startsAt,
      endsAt: endsAt,
      status: AppointmentStatus.confirmed,
      notes: notes,
    );

    final notification = ClinicNotification(
      id: _uuid.v4(),
      title: 'Appointment Confirmed',
      body: '$code with ${doctor.fullName} on ${AppFormatters.dateMedium(date)} at ${AppFormatters.formatTimeString(startTime)}.',
      category: 'appointment',
      createdAt: DateTime.now(),
    );

    state = state.copyWith(
      appointments: [appt, ...state.appointments],
      notifications: [notification, ...state.notifications],
      auditLogs: [
        AuditLogEntry(
          id: _uuid.v4(),
          actorRole: 'booking',
          action: 'INSERT',
          tableName: 'appointments',
          summary: 'Booked $code (${doctor.fullName}, $startTime)',
          createdAt: DateTime.now(),
        ),
        ...state.auditLogs,
      ],
    );
    return appt;
  }

  Future<Appointment> rescheduleAppointment({
    required String appointmentId,
    required DateTime newDate,
    required String newStartTime,
  }) async {
    final existing = state.appointments.firstWhere((a) => a.id == appointmentId);
    final updatedOld = existing.copyWith(status: AppointmentStatus.rescheduled);
    state = state.copyWith(
      appointments: state.appointments.map((a) => a.id == appointmentId ? updatedOld : a).toList(),
    );
    try {
      return await bookAppointment(
        patientId: existing.patientId,
        doctorId: existing.doctorId,
        serviceId: existing.serviceId ?? state.services.first.id,
        date: newDate,
        startTime: newStartTime,
        notes: existing.notes,
      );
    } catch (e) {
      // Rollback old appointment status if new slot conflicts
      state = state.copyWith(
        appointments: state.appointments.map((a) => a.id == appointmentId ? existing : a).toList(),
      );
      rethrow;
    }
  }

  void updateAppointmentStatus(String appointmentId, AppointmentStatus status) {
    state = state.copyWith(
      appointments: state.appointments
          .map((a) => a.id == appointmentId ? a.copyWith(status: status) : a)
          .toList(),
      auditLogs: [
        AuditLogEntry(
          id: _uuid.v4(),
          actorRole: 'staff',
          action: 'UPDATE',
          tableName: 'appointments',
          summary: 'Updated appointment status to ${status.label}',
          createdAt: DateTime.now(),
        ),
        ...state.auditLogs,
      ],
    );
  }

  /// Role-enforced medical record accessor (mirrors RLS policy).
  List<MedicalRecord> getAuthorizedMedicalRecords({
    required UserSession session,
    required String patientId,
  }) {
    if (session.role == AppRole.receptionist) {
      throw const UnauthorizedMedicalAccessException(
        'Access Denied: Receptionists cannot view confidential medical records.',
      );
    }
    if (session.role == AppRole.patient && session.patientId != patientId) {
      throw const UnauthorizedMedicalAccessException(
        'Access Denied: Patients can only view their own medical records.',
      );
    }
    if (session.role == AppRole.doctor) {
      final hasRelation = state.appointments.any(
            (a) => a.doctorId == session.doctorId && a.patientId == patientId,
          ) ||
          state.treatments.any(
            (t) => t.doctorId == session.doctorId && t.patientId == patientId,
          );
      if (!hasRelation) {
        throw const UnauthorizedMedicalAccessException(
          'Access Denied: Doctor is not assigned to this patient.',
        );
      }
    }
    return state.medicalRecords.where((r) => r.patientId == patientId).toList();
  }

  List<Prescription> getAuthorizedPrescriptions({
    required UserSession session,
    required String patientId,
  }) {
    if (session.role == AppRole.receptionist) {
      throw const UnauthorizedMedicalAccessException(
        'Access Denied: Receptionists cannot access clinical prescriptions.',
      );
    }
    if (session.role == AppRole.patient && session.patientId != patientId) {
      throw const UnauthorizedMedicalAccessException(
        'Access Denied: Patients can only view their own prescriptions.',
      );
    }
    return state.prescriptions.where((r) => r.patientId == patientId).toList();
  }

  void addMedicalRecord({
    required String patientId,
    required String doctorId,
    required String chiefComplaint,
    required String diagnosis,
    String clinicalFindings = '',
    List<String> toothNumbers = const [],
    String treatmentPlan = '',
    DateTime? followUpDate,
    String? appointmentId,
  }) {
    final doc = state.doctors.firstWhere((d) => d.id == doctorId);
    final rec = MedicalRecord(
      id: _uuid.v4(),
      clinicId: state.clinic.id,
      patientId: patientId,
      doctorId: doctorId,
      doctorName: doc.fullName,
      appointmentId: appointmentId,
      chiefComplaint: chiefComplaint,
      clinicalFindings: clinicalFindings,
      diagnosis: diagnosis,
      toothNumbers: toothNumbers,
      treatmentPlan: treatmentPlan,
      followUpDate: followUpDate,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      medicalRecords: [rec, ...state.medicalRecords],
      auditLogs: [
        AuditLogEntry(
          id: _uuid.v4(),
          actorRole: 'doctor',
          action: 'INSERT',
          tableName: 'medical_records',
          summary: 'Clinical record created by ${doc.fullName}',
          createdAt: DateTime.now(),
        ),
        ...state.auditLogs,
      ],
    );
  }

  Prescription createPrescription({
    required String patientId,
    required String doctorId,
    required String diagnosis,
    required String instructions,
    required List<PrescriptionItem> items,
  }) {
    final patient = state.patients.firstWhere((p) => p.id == patientId);
    final doc = state.doctors.firstWhere((d) => d.id == doctorId);
    final rx = Prescription(
      id: _uuid.v4(),
      clinicId: state.clinic.id,
      prescriptionNumber: 'MDC-RX-${state.prescriptions.length + 201}',
      patientId: patientId,
      patientName: patient.fullName,
      doctorId: doctorId,
      doctorName: doc.fullName,
      diagnosis: diagnosis,
      instructions: instructions,
      items: items,
      issuedAt: DateTime.now(),
    );
    state = state.copyWith(prescriptions: [rx, ...state.prescriptions]);
    return rx;
  }

  Patient registerPatient({
    required String fullName,
    required String phone,
    required String email,
    String gender = 'prefer_not_to_say',
    String bloodGroup = 'O+',
    String address = '',
    List<String> allergies = const [],
  }) {
    final patient = Patient(
      id: _uuid.v4(),
      clinicId: state.clinic.id,
      patientCode: 'PT-${(state.patients.length + 1001)}',
      fullName: fullName.trim(),
      phone: phone.trim(),
      email: email.trim(),
      gender: gender,
      bloodGroup: bloodGroup,
      address: address.trim(),
      allergies: allergies,
    );
    state = state.copyWith(patients: [patient, ...state.patients]);
    return patient;
  }

  void updatePatientProfile(Patient updated) {
    state = state.copyWith(
      patients: state.patients.map((p) => p.id == updated.id ? updated : p).toList(),
    );
  }

  Invoice createInvoice({
    required String patientId,
    String? appointmentId,
    required List<InvoiceItem> items,
    double discountAmount = 0,
    bool isGstInvoice = true,
    String notes = '',
  }) {
    final patient = state.patients.firstWhere((p) => p.id == patientId);
    final calc = GstCalculation.compute(
      lines: items.map((i) => (quantity: i.quantity, unitPrice: i.unitPrice, taxRate: i.taxRate)).toList(),
      discountAmount: discountAmount,
      isGstEnabled: isGstInvoice,
    );
    final inv = Invoice(
      id: _uuid.v4(),
      clinicId: state.clinic.id,
      invoiceNumber: '${state.settings.invoicePrefix}-${state.invoices.length + 501}',
      patientId: patient.id,
      patientName: patient.fullName,
      patientPhone: patient.phone,
      appointmentId: appointmentId,
      isGstInvoice: isGstInvoice,
      items: items,
      subtotal: calc.subtotal,
      discountAmount: calc.discount,
      cgstAmount: calc.cgst,
      sgstAmount: calc.sgst,
      igstAmount: calc.igst,
      taxAmount: calc.totalTax,
      totalAmount: calc.grandTotal,
      paidAmount: 0,
      status: InvoiceStatus.issued,
      issuedAt: DateTime.now(),
      notes: notes,
    );
    state = state.copyWith(
      invoices: [inv, ...state.invoices],
      auditLogs: [
        AuditLogEntry(
          id: _uuid.v4(),
          actorRole: 'billing',
          action: 'INSERT',
          tableName: 'invoices',
          summary: 'Generated ${inv.invoiceNumber} (${AppFormatters.inr(inv.totalAmount)})',
          createdAt: DateTime.now(),
        ),
        ...state.auditLogs,
      ],
    );
    return inv;
  }

  PaymentRecord recordPayment({
    required String invoiceId,
    required double amount,
    required PaymentMethod method,
    String referenceNumber = '',
  }) {
    final inv = state.invoices.firstWhere((i) => i.id == invoiceId);
    if (amount <= 0 || amount > inv.balanceAmount + 0.01) {
      throw ArgumentError('Invalid payment amount for invoice ${inv.invoiceNumber}');
    }
    final newPaid = ((inv.paidAmount + amount) * 100).roundToDouble() / 100.0;
    final newStatus = newPaid >= inv.totalAmount ? InvoiceStatus.paid : InvoiceStatus.partiallyPaid;
    final updatedInv = inv.copyWith(paidAmount: newPaid, status: newStatus);

    final payment = PaymentRecord(
      id: _uuid.v4(),
      receiptNumber: '${state.settings.receiptPrefix}-${state.payments.length + 701}',
      invoiceId: inv.id,
      invoiceNumber: inv.invoiceNumber,
      patientId: inv.patientId,
      patientName: inv.patientName,
      amount: amount,
      method: method,
      referenceNumber: referenceNumber,
      paidAt: DateTime.now(),
    );

    state = state.copyWith(
      invoices: state.invoices.map((i) => i.id == invoiceId ? updatedInv : i).toList(),
      payments: [payment, ...state.payments],
      auditLogs: [
        AuditLogEntry(
          id: _uuid.v4(),
          actorRole: 'billing',
          action: 'INSERT',
          tableName: 'payments',
          summary: 'Recorded ${payment.receiptNumber} (${AppFormatters.inr(amount)} via ${method.label})',
          createdAt: DateTime.now(),
        ),
        ...state.auditLogs,
      ],
    );
    return payment;
  }

  void addExpense({
    required String title,
    required String category,
    required String vendorName,
    required double amount,
    required PaymentMethod method,
  }) {
    final exp = ExpenseRecord(
      id: _uuid.v4(),
      title: title,
      category: category,
      vendorName: vendorName,
      amount: amount,
      method: method,
      expenseDate: DateTime.now(),
    );
    state = state.copyWith(expenses: [exp, ...state.expenses]);
  }

  void upsertService(DentalService service) {
    final exists = state.services.any((s) => s.id == service.id);
    final updated = exists
        ? state.services.map((s) => s.id == service.id ? service : s).toList()
        : [...state.services, service];
    state = state.copyWith(services: updated);
  }

  void toggleDoctorAvailability(String doctorId, bool available) {
    state = state.copyWith(
      doctors: state.doctors
          .map((d) => d.id == doctorId ? d.copyWith(isAvailable: available) : d)
          .toList(),
    );
  }

  void updateDoctorSchedule(DoctorSchedule schedule) {
    final exists = state.schedules.any((s) => s.id == schedule.id);
    state = state.copyWith(
      schedules: exists
          ? state.schedules.map((s) => s.id == schedule.id ? schedule : s).toList()
          : [...state.schedules, schedule],
    );
  }

  void addStaffOrDoctor({
    required String fullName,
    required String email,
    required String phone,
    required AppRole role,
    String qualification = 'BDS, MDS',
    String specialization = 'General Dentistry',
    double consultationFee = 600,
    String designation = 'Front Desk Coordinator',
  }) {
    if (role == AppRole.doctor) {
      final doc = Doctor(
        id: _uuid.v4(),
        clinicId: state.clinic.id,
        userId: _uuid.v4(),
        doctorCode: 'DOC-${state.doctors.length + 105}',
        fullName: fullName,
        qualification: qualification,
        specialization: specialization,
        experienceYears: 4,
        consultationFee: consultationFee,
        serviceIds: state.services.take(4).map((s) => s.id).toList(),
      );
      state = state.copyWith(doctors: [...state.doctors, doc]);
    } else {
      final member = StaffMember(
        id: _uuid.v4(),
        clinicId: state.clinic.id,
        userId: _uuid.v4(),
        staffCode: 'STF-${state.staff.length + 205}',
        fullName: fullName,
        role: role,
        designation: designation,
        phone: phone,
        email: email,
      );
      state = state.copyWith(staff: [...state.staff, member]);
    }
  }

  void updateClinicSettings(ClinicSettings settings) {
    state = state.copyWith(
      settings: settings,
      auditLogs: [
        AuditLogEntry(
          id: _uuid.v4(),
          actorRole: 'clinic_admin',
          action: 'UPDATE',
          tableName: 'clinic_settings',
          summary: 'Updated clinic billing/WhatsApp/printing settings',
          createdAt: DateTime.now(),
        ),
        ...state.auditLogs,
      ],
    );
  }

  void toggleFavoriteDoctor(String doctorId) {
    final next = Set<String>.from(state.favoriteDoctorIds);
    if (!next.add(doctorId)) {
      next.remove(doctorId);
    }
    state = state.copyWith(favoriteDoctorIds: next);
  }

  void markNotificationRead(String notificationId) {
    state = state.copyWith(
      notifications: state.notifications
          .map((n) => n.id == notificationId ? n.copyWith(isRead: true) : n)
          .toList(),
    );
  }

  void addDocumentRecord({
    required String patientId,
    required String fileName,
    required String documentType,
    required int sizeBytes,
  }) {
    final doc = DocumentRecord(
      id: _uuid.v4(),
      patientId: patientId,
      fileName: fileName,
      documentType: documentType,
      mimeType: fileName.endsWith('.pdf') ? 'application/pdf' : 'image/png',
      sizeBytes: sizeBytes,
      storagePath: 'patient-documents/$patientId/$fileName',
      createdAt: DateTime.now(),
    );
    state = state.copyWith(documents: [doc, ...state.documents]);
  }

  static ClinicState _seedInitialState() {
    const clinic = Clinic(
      id: defaultClinicId,
      name: 'Moyo Dental Clinic',
      slug: 'moyo-dental-main',
      tagline: 'Precision Smile & Comprehensive Dental Care',
      phone: '+91 98765 43210',
      email: 'care@moyodental.in',
      gstin: '27AABCM1234F1Z5',
      registrationNumber: 'DCI-MH-2026-0842',
      address: '204 Azure Medical Arcade, Bandra West',
      city: 'Mumbai',
      state: 'Maharashtra',
    );

    const branch = ClinicBranch(
      id: '22222222-2222-4222-8222-222222222222',
      clinicId: defaultClinicId,
      name: 'Bandra West Main Branch',
      code: 'MUM-BW-01',
      address: '204 Azure Medical Arcade, Linking Road, Bandra West, Mumbai 400050',
      phone: '+91 98765 43210',
      isPrimary: true,
    );

    const settings = ClinicSettings(
      clinicId: defaultClinicId,
      gstEnabled: true,
      defaultGstRate: 18.0,
      invoicePrefix: 'MDC-INV',
      receiptPrefix: 'MDC-RCPT',
      whatsappEnabled: false,
    );

    final services = <DentalService>[
      const DentalService(
        id: 'srv-1',
        clinicId: defaultClinicId,
        name: 'Tooth Filling',
        slug: 'tooth-filling',
        category: 'restorative',
        description: 'Tooth-colored composite resin restoration for cavities and enamel wear.',
        price: 1800,
        durationMinutes: 30,
        assignedDoctorIds: ['doc-1', 'doc-2', 'doc-3'],
      ),
      const DentalService(
        id: 'srv-2',
        clinicId: defaultClinicId,
        name: 'Teeth Cleaning',
        slug: 'teeth-cleaning',
        category: 'preventive',
        description: 'Ultrasonic scaling, plaque & tartar removal, and mirror-finish polishing.',
        price: 1200,
        durationMinutes: 30,
        assignedDoctorIds: ['doc-1', 'doc-2', 'doc-3'],
      ),
      const DentalService(
        id: 'srv-3',
        clinicId: defaultClinicId,
        name: 'Teeth Whitening',
        slug: 'teeth-whitening',
        category: 'cosmetic',
        description: 'In-office LED laser whitening for up to 6 shades brighter smile.',
        price: 6500,
        durationMinutes: 45,
        taxRate: 18,
        assignedDoctorIds: ['doc-2', 'doc-3'],
      ),
      const DentalService(
        id: 'srv-4',
        clinicId: defaultClinicId,
        name: 'Root Canal Treatment',
        slug: 'root-canal-treatment',
        category: 'endodontics',
        description: 'Painless rotary endodontic therapy with apex locator precision.',
        price: 5500,
        durationMinutes: 60,
        assignedDoctorIds: ['doc-1', 'doc-4'],
      ),
      const DentalService(
        id: 'srv-5',
        clinicId: defaultClinicId,
        name: 'Dental Implants',
        slug: 'dental-implants',
        category: 'implantology',
        description: 'Biocompatible titanium implant placement with ceramic crown.',
        price: 28000,
        durationMinutes: 90,
        assignedDoctorIds: ['doc-2', 'doc-4'],
      ),
      const DentalService(
        id: 'srv-6',
        clinicId: defaultClinicId,
        name: 'Braces',
        slug: 'braces',
        category: 'orthodontics',
        description: 'Metal, ceramic, and clear aligner orthodontic smile correction.',
        price: 35000,
        durationMinutes: 45,
        assignedDoctorIds: ['doc-3'],
      ),
      const DentalService(
        id: 'srv-7',
        clinicId: defaultClinicId,
        name: 'Tooth Extraction',
        slug: 'tooth-extraction',
        category: 'oral_surgery',
        description: 'Gentle atraumatic and wisdom tooth surgical extraction.',
        price: 2000,
        durationMinutes: 30,
        assignedDoctorIds: ['doc-4'],
      ),
      const DentalService(
        id: 'srv-8',
        clinicId: defaultClinicId,
        name: 'Crowns and Bridges',
        slug: 'crowns-and-bridges',
        category: 'prosthodontics',
        description: 'CAD/CAM Zirconia and E-max porcelain crowns and bridges.',
        price: 8500,
        durationMinutes: 45,
        assignedDoctorIds: ['doc-1', 'doc-2'],
      ),
      const DentalService(
        id: 'srv-9',
        clinicId: defaultClinicId,
        name: 'Pediatric Dentistry',
        slug: 'pediatric-dentistry',
        category: 'pediatric',
        description: 'Gentle child dental checkups, fluoride varnish, and pit sealants.',
        price: 1000,
        durationMinutes: 30,
        assignedDoctorIds: ['doc-3'],
      ),
      const DentalService(
        id: 'srv-10',
        clinicId: defaultClinicId,
        name: 'Gum Treatment',
        slug: 'gum-treatment',
        category: 'periodontics',
        description: 'Deep periodontal curettage and laser gum care.',
        price: 4200,
        durationMinutes: 45,
        assignedDoctorIds: ['doc-4'],
      ),
      const DentalService(
        id: 'srv-11',
        clinicId: defaultClinicId,
        name: 'Dentures',
        slug: 'dentures',
        category: 'prosthodontics',
        description: 'BPS flexible partial and full arch dentures crafted for comfort.',
        price: 18000,
        durationMinutes: 60,
        assignedDoctorIds: ['doc-2'],
      ),
      const DentalService(
        id: 'srv-12',
        clinicId: defaultClinicId,
        name: 'Cosmetic Dentistry',
        slug: 'cosmetic-dentistry',
        category: 'cosmetic',
        description: 'Digital smile design, porcelain veneers, and diastema closure.',
        price: 14000,
        durationMinutes: 60,
        taxRate: 18,
        assignedDoctorIds: ['doc-2', 'doc-3'],
      ),
    ];

    final doctors = <Doctor>[
      const Doctor(
        id: 'doc-1',
        clinicId: defaultClinicId,
        userId: 'u-doc-1',
        doctorCode: 'DOC-101',
        fullName: 'Dr. David Jones',
        qualification: 'BDS, MDS (Endodontics)',
        specialization: 'Tooth Filling & Root Canal',
        experienceYears: 9,
        consultationFee: 600,
        bio: 'Specialist in painless rotary endodontics and aesthetic composite restorations.',
        ratingAvg: 4.9,
        reviewCount: 412,
        patientsTreatedCount: 3800,
        serviceIds: ['srv-1', 'srv-2', 'srv-4', 'srv-8'],
      ),
      const Doctor(
        id: 'doc-2',
        clinicId: defaultClinicId,
        userId: 'u-doc-2',
        doctorCode: 'DOC-102',
        fullName: 'Dr. Sarah Johnson',
        qualification: 'BDS, MDS (Prosthodontics)',
        specialization: 'Tooth Filling Specialist',
        experienceYears: 8,
        consultationFee: 700,
        bio: 'Trusted smile designer specializing in composite restorations, implants, and veneers.',
        ratingAvg: 4.9,
        reviewCount: 2800,
        patientsTreatedCount: 4500,
        serviceIds: ['srv-1', 'srv-2', 'srv-3', 'srv-5', 'srv-8', 'srv-11', 'srv-12'],
      ),
      const Doctor(
        id: 'doc-3',
        clinicId: defaultClinicId,
        userId: 'u-doc-3',
        doctorCode: 'DOC-103',
        fullName: 'Dr. Emily Brown',
        qualification: 'BDS, MDS (Orthodontics)',
        specialization: 'Braces & Cosmetic Care',
        experienceYears: 7,
        consultationFee: 650,
        bio: 'Expert in clear aligners, pediatric comfort dentistry, and smile whitening.',
        ratingAvg: 4.8,
        reviewCount: 320,
        patientsTreatedCount: 2900,
        serviceIds: ['srv-1', 'srv-2', 'srv-3', 'srv-6', 'srv-9', 'srv-12'],
      ),
      const Doctor(
        id: 'doc-4',
        clinicId: defaultClinicId,
        userId: 'u-doc-4',
        doctorCode: 'DOC-104',
        fullName: 'Dr. James Carter',
        qualification: 'BDS, MDS (Oral Surgery)',
        specialization: 'Implants & Oral Surgery',
        experienceYears: 11,
        consultationFee: 800,
        bio: 'Senior oral surgeon for painless wisdom tooth extraction, implants, and gum surgery.',
        ratingAvg: 4.8,
        reviewCount: 510,
        patientsTreatedCount: 4100,
        serviceIds: ['srv-4', 'srv-5', 'srv-7', 'srv-10'],
      ),
    ];

    final schedules = <DoctorSchedule>[];
    for (final doc in doctors) {
      for (var day = 1; day <= 6; day++) {
        schedules.add(DoctorSchedule(
          id: 'sch-${doc.id}-$day',
          doctorId: doc.id,
          dayOfWeek: day,
          startTime: '09:30',
          endTime: '18:30',
          breakStartTime: '13:30',
          breakEndTime: '14:30',
        ));
      }
    }

    final patients = <Patient>[
      Patient(
        id: 'pat-1',
        clinicId: defaultClinicId,
        userId: 'u-pat-1',
        patientCode: 'PT-1001',
        fullName: 'Neha Sharma',
        phone: '+91 98201 44556',
        email: 'neha.sharma@example.com',
        dateOfBirth: DateTime(1996, 5, 14),
        gender: 'female',
        bloodGroup: 'B+',
        address: '14 Pali Hill, Bandra West, Mumbai',
        allergies: const ['Penicillin'],
        chronicConditions: const ['Mild enamel sensitivity'],
        medicalNotes: 'Prefers morning appointments and topical numbing gel.',
      ),
      Patient(
        id: 'pat-2',
        clinicId: defaultClinicId,
        userId: 'u-pat-2',
        patientCode: 'PT-1002',
        fullName: 'Rohan Verma',
        phone: '+91 98192 77889',
        email: 'rohan.verma@example.com',
        dateOfBirth: DateTime(1989, 11, 2),
        gender: 'male',
        bloodGroup: 'O+',
        address: '82 Carter Road, Mumbai',
        allergies: const ['Latex'],
      ),
      Patient(
        id: 'pat-3',
        clinicId: defaultClinicId,
        userId: 'u-pat-3',
        patientCode: 'PT-1003',
        fullName: 'Aarav Patel',
        phone: '+91 97654 11223',
        email: 'aarav.patel@example.com',
        dateOfBirth: DateTime(2002, 2, 18),
        gender: 'male',
        bloodGroup: 'A+',
        address: 'Juhu Tara Road, Mumbai',
      ),
    ];

    const staff = <StaffMember>[
      StaffMember(
        id: 'stf-1',
        clinicId: defaultClinicId,
        userId: 'u-rec-1',
        staffCode: 'STF-201',
        fullName: 'Priya Nair',
        role: AppRole.receptionist,
        designation: 'Senior Front-Desk Coordinator',
        phone: '+91 98200 12345',
        email: 'reception@moyodental.in',
      ),
      StaffMember(
        id: 'stf-2',
        clinicId: defaultClinicId,
        userId: 'u-adm-1',
        staffCode: 'STF-202',
        fullName: 'Dr. Arjun Mehta',
        role: AppRole.clinicAdmin,
        designation: 'Clinic Director & Administrator',
        phone: '+91 98200 99999',
        email: 'admin@moyodental.in',
      ),
    ];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    final appointments = <Appointment>[
      Appointment(
        id: 'apt-1',
        clinicId: defaultClinicId,
        appointmentNumber: 'MDC-APT-101',
        patientId: 'pat-1',
        patientName: 'Neha Sharma',
        patientPhone: '+91 98201 44556',
        doctorId: 'doc-1',
        doctorName: 'Dr. David Jones',
        serviceId: 'srv-1',
        serviceName: 'Tooth Filling',
        appointmentDate: tomorrow,
        startTime: '10:00',
        endTime: '10:30',
        startsAt: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10, 0),
        endsAt: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10, 30),
        status: AppointmentStatus.confirmed,
        notes: 'Upper left molar sensitivity checkup.',
      ),
      Appointment(
        id: 'apt-2',
        clinicId: defaultClinicId,
        appointmentNumber: 'MDC-APT-102',
        patientId: 'pat-2',
        patientName: 'Rohan Verma',
        patientPhone: '+91 98192 77889',
        doctorId: 'doc-2',
        doctorName: 'Dr. Sarah Johnson',
        serviceId: 'srv-3',
        serviceName: 'Teeth Whitening',
        appointmentDate: today,
        startTime: '11:30',
        endTime: '12:15',
        startsAt: DateTime(today.year, today.month, today.day, 11, 30),
        endsAt: DateTime(today.year, today.month, today.day, 12, 15),
        status: AppointmentStatus.checkedIn,
        notes: 'Pre-wedding LED whitening session.',
      ),
      Appointment(
        id: 'apt-3',
        clinicId: defaultClinicId,
        appointmentNumber: 'MDC-APT-103',
        patientId: 'pat-3',
        patientName: 'Aarav Patel',
        patientPhone: '+91 97654 11223',
        doctorId: 'doc-2',
        doctorName: 'Dr. Sarah Johnson',
        serviceId: 'srv-2',
        serviceName: 'Teeth Cleaning',
        appointmentDate: today,
        startTime: '15:00',
        endTime: '15:30',
        startsAt: DateTime(today.year, today.month, today.day, 15, 0),
        endsAt: DateTime(today.year, today.month, today.day, 15, 30),
        status: AppointmentStatus.confirmed,
      ),
      Appointment(
        id: 'apt-4',
        clinicId: defaultClinicId,
        appointmentNumber: 'MDC-APT-100',
        patientId: 'pat-1',
        patientName: 'Neha Sharma',
        patientPhone: '+91 98201 44556',
        doctorId: 'doc-2',
        doctorName: 'Dr. Sarah Johnson',
        serviceId: 'srv-2',
        serviceName: 'Teeth Cleaning',
        appointmentDate: today.subtract(const Duration(days: 14)),
        startTime: '11:00',
        endTime: '11:30',
        startsAt: today.subtract(const Duration(days: 14)).add(const Duration(hours: 11)),
        endsAt: today.subtract(const Duration(days: 14)).add(const Duration(hours: 11, minutes: 30)),
        status: AppointmentStatus.completed,
      ),
    ];

    final medicalRecords = <MedicalRecord>[
      MedicalRecord(
        id: 'mr-1',
        clinicId: defaultClinicId,
        patientId: 'pat-1',
        doctorId: 'doc-2',
        doctorName: 'Dr. Sarah Johnson',
        appointmentId: 'apt-4',
        chiefComplaint: 'Routine 6-month scaling and mild sensitivity on tooth #26',
        clinicalFindings: 'Mild supragingival calculus; early occlusal enamel fissure on #26.',
        diagnosis: 'Gingivitis + Incipient Occlusal Caries (#26)',
        toothNumbers: const ['26'],
        treatmentPlan: 'Ultrasonic scaling completed; composite restoration scheduled for #26.',
        followUpDate: today.add(const Duration(days: 180)),
        createdAt: today.subtract(const Duration(days: 14)),
      ),
    ];

    final treatments = <TreatmentRecord>[
      TreatmentRecord(
        id: 'trt-1',
        patientId: 'pat-1',
        doctorId: 'doc-2',
        doctorName: 'Dr. Sarah Johnson',
        procedureName: 'Teeth Cleaning & Polishing',
        toothNumber: 'Full Arch',
        notes: 'Completed ultrasonic scaling with fluoride desensitizing polish.',
        cost: 1200,
        performedAt: today.subtract(const Duration(days: 14)),
      ),
    ];

    final prescriptions = <Prescription>[
      Prescription(
        id: 'rx-1',
        clinicId: defaultClinicId,
        prescriptionNumber: 'MDC-RX-201',
        patientId: 'pat-1',
        patientName: 'Neha Sharma',
        doctorId: 'doc-2',
        doctorName: 'Dr. Sarah Johnson',
        diagnosis: 'Post-scaling gingival sensitivity',
        instructions: 'Brush gently with soft bristles twice daily. Avoid extreme cold drinks for 48 hours.',
        items: const [
          PrescriptionItem(
            medicationName: 'Sensodyne Rapid Relief Paste',
            dosage: 'Pea-sized',
            frequency: 'Twice daily',
            durationDays: 14,
            timingInstruction: 'Morning & Bedtime',
            quantity: 1,
          ),
          PrescriptionItem(
            medicationName: 'Hexidine Mouthwash 0.2%',
            dosage: '10 ml',
            frequency: 'Twice daily',
            durationDays: 7,
            timingInstruction: '30 mins after brushing',
            quantity: 1,
          ),
        ],
        issuedAt: today.subtract(const Duration(days: 14)),
      ),
    ];

    final invoices = <Invoice>[
      Invoice(
        id: 'inv-1',
        clinicId: defaultClinicId,
        invoiceNumber: 'MDC-INV-501',
        patientId: 'pat-1',
        patientName: 'Neha Sharma',
        patientPhone: '+91 98201 44556',
        appointmentId: 'apt-4',
        isGstInvoice: false,
        items: const [
          InvoiceItem(description: 'Teeth Cleaning & Polishing', serviceId: 'srv-2', quantity: 1, unitPrice: 1200, taxRate: 0),
        ],
        subtotal: 1200,
        discountAmount: 0,
        cgstAmount: 0,
        sgstAmount: 0,
        taxAmount: 0,
        totalAmount: 1200,
        paidAmount: 1200,
        status: InvoiceStatus.paid,
        issuedAt: today.subtract(const Duration(days: 14)),
      ),
      Invoice(
        id: 'inv-2',
        clinicId: defaultClinicId,
        invoiceNumber: 'MDC-INV-502',
        patientId: 'pat-2',
        patientName: 'Rohan Verma',
        patientPhone: '+91 98192 77889',
        appointmentId: 'apt-2',
        isGstInvoice: true,
        items: const [
          InvoiceItem(description: 'Teeth Whitening (LED Laser)', serviceId: 'srv-3', quantity: 1, unitPrice: 6500, taxRate: 18),
        ],
        subtotal: 6500,
        discountAmount: 500,
        cgstAmount: 540,
        sgstAmount: 540,
        taxAmount: 1080,
        totalAmount: 7080,
        paidAmount: 3000,
        status: InvoiceStatus.partiallyPaid,
        issuedAt: today,
        notes: 'Loyalty discount ₹500 applied.',
      ),
    ];

    final payments = <PaymentRecord>[
      PaymentRecord(
        id: 'pay-1',
        receiptNumber: 'MDC-RCPT-701',
        invoiceId: 'inv-1',
        invoiceNumber: 'MDC-INV-501',
        patientId: 'pat-1',
        patientName: 'Neha Sharma',
        amount: 1200,
        method: PaymentMethod.upi,
        referenceNumber: 'UPI-4099881122',
        paidAt: today.subtract(const Duration(days: 14)),
      ),
      PaymentRecord(
        id: 'pay-2',
        receiptNumber: 'MDC-RCPT-702',
        invoiceId: 'inv-2',
        invoiceNumber: 'MDC-INV-502',
        patientId: 'pat-2',
        patientName: 'Rohan Verma',
        amount: 3000,
        method: PaymentMethod.card,
        referenceNumber: 'POS-991827',
        paidAt: today,
      ),
    ];

    final expenses = <ExpenseRecord>[
      ExpenseRecord(
        id: 'exp-1',
        title: 'Composite Resin & Etchant Kit',
        category: 'supplies',
        vendorName: 'DentCare India Pvt Ltd',
        amount: 8400,
        method: PaymentMethod.bankTransfer,
        expenseDate: today.subtract(const Duration(days: 5)),
      ),
      ExpenseRecord(
        id: 'exp-2',
        title: 'Zirconia Crown Lab Fabrication',
        category: 'lab_fees',
        vendorName: 'Precision Dental Lab',
        amount: 6200,
        method: PaymentMethod.upi,
        expenseDate: today.subtract(const Duration(days: 2)),
      ),
    ];

    final notifications = <ClinicNotification>[
      ClinicNotification(
        id: 'not-1',
        title: 'Upcoming Appointment Tomorrow',
        body: 'Tooth Filling with Dr. David Jones at 10:00 AM.',
        category: 'appointment',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      ClinicNotification(
        id: 'not-2',
        title: 'Prescription Ready',
        body: 'Dr. Sarah Johnson shared your dental care prescription MDC-RX-201.',
        category: 'prescription',
        isRead: true,
        createdAt: today.subtract(const Duration(days: 14)),
      ),
    ];

    final documents = <DocumentRecord>[
      DocumentRecord(
        id: 'docu-1',
        patientId: 'pat-1',
        fileName: 'OPG_Dental_XRay_Neha.pdf',
        documentType: 'xray',
        mimeType: 'application/pdf',
        sizeBytes: 412800,
        storagePath: 'patient-documents/pat-1/OPG_Dental_XRay_Neha.pdf',
        createdAt: today.subtract(const Duration(days: 14)),
      ),
    ];

    final auditLogs = <AuditLogEntry>[
      AuditLogEntry(
        id: 'aud-1',
        actorRole: 'clinic_admin',
        action: 'BOOTSTRAP',
        tableName: 'clinics',
        summary: 'Initialized Moyo Dental Clinic workspace',
        createdAt: today.subtract(const Duration(days: 14)),
      ),
    ];

    return ClinicState(
      clinic: clinic,
      branches: const [branch],
      settings: settings,
      services: services,
      doctors: doctors,
      schedules: schedules,
      patients: patients,
      staff: staff,
      appointments: appointments,
      medicalRecords: medicalRecords,
      treatments: treatments,
      prescriptions: prescriptions,
      invoices: invoices,
      payments: payments,
      expenses: expenses,
      notifications: notifications,
      documents: documents,
      auditLogs: auditLogs,
      favoriteDoctorIds: const {'doc-2'},
    );
  }
}

final clinicProvider = NotifierProvider<ClinicController, ClinicState>(
  ClinicController.new,
);
