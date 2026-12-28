enum AppRole {
  superAdmin('super_admin', 'Super Admin'),
  clinicAdmin('clinic_admin', 'Clinic Admin'),
  doctor('doctor', 'Doctor'),
  receptionist('receptionist', 'Receptionist'),
  patient('patient', 'Patient');

  final String dbValue;
  final String label;
  const AppRole(this.dbValue, this.label);

  static AppRole fromDb(String? val) {
    return AppRole.values.firstWhere(
      (e) => e.dbValue == val,
      orElse: () => AppRole.patient,
    );
  }

  bool get isAdmin => this == AppRole.superAdmin || this == AppRole.clinicAdmin;
  bool get isClinical => this == AppRole.doctor || isAdmin;
  bool get canAccessBilling => this == AppRole.receptionist || isAdmin;
}

enum AppointmentStatus {
  pending('pending', 'Pending'),
  confirmed('confirmed', 'Confirmed'),
  checkedIn('checked_in', 'Checked In'),
  inProgress('in_progress', 'In Progress'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled'),
  noShow('no_show', 'No Show'),
  rescheduled('rescheduled', 'Rescheduled');

  final String dbValue;
  final String label;
  const AppointmentStatus(this.dbValue, this.label);

  static AppointmentStatus fromDb(String? val) {
    return AppointmentStatus.values.firstWhere(
      (e) => e.dbValue == val,
      orElse: () => AppointmentStatus.confirmed,
    );
  }

  bool get isActiveSlot =>
      this != AppointmentStatus.cancelled &&
      this != AppointmentStatus.noShow &&
      this != AppointmentStatus.rescheduled;
}

enum InvoiceStatus {
  draft('draft', 'Draft'),
  issued('issued', 'Issued'),
  partiallyPaid('partially_paid', 'Partially Paid'),
  paid('paid', 'Paid'),
  overdue('overdue', 'Overdue'),
  cancelled('cancelled', 'Cancelled'),
  refunded('refunded', 'Refunded');

  final String dbValue;
  final String label;
  const InvoiceStatus(this.dbValue, this.label);

  static InvoiceStatus fromDb(String? val) {
    return InvoiceStatus.values.firstWhere(
      (e) => e.dbValue == val,
      orElse: () => InvoiceStatus.issued,
    );
  }
}

enum PaymentMethod {
  cash('cash', 'Cash'),
  upi('upi', 'UPI'),
  card('card', 'Card'),
  bankTransfer('bank_transfer', 'Bank Transfer'),
  insurance('insurance', 'Insurance'),
  other('other', 'Other');

  final String dbValue;
  final String label;
  const PaymentMethod(this.dbValue, this.label);

  static PaymentMethod fromDb(String? val) {
    return PaymentMethod.values.firstWhere(
      (e) => e.dbValue == val,
      orElse: () => PaymentMethod.upi,
    );
  }
}
