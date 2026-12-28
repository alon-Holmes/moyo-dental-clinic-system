import 'package:equatable/equatable.dart';
import 'enums.dart';

class Clinic extends Equatable {
  final String id;
  final String name;
  final String slug;
  final String tagline;
  final String phone;
  final String email;
  final String gstin;
  final String registrationNumber;
  final String address;
  final String city;
  final String state;
  final String currencySymbol;

  const Clinic({
    required this.id,
    required this.name,
    required this.slug,
    required this.tagline,
    required this.phone,
    required this.email,
    required this.gstin,
    required this.registrationNumber,
    required this.address,
    required this.city,
    required this.state,
    this.currencySymbol = '₹',
  });

  factory Clinic.fromJson(Map<String, dynamic> json) => Clinic(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Moyo Dental Clinic',
        slug: json['slug'] as String? ?? 'moyo-dental-main',
        tagline: json['tagline'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        gstin: json['gstin'] as String? ?? '',
        registrationNumber: json['registration_number'] as String? ?? '',
        address: json['address'] as String? ?? '',
        city: json['city'] as String? ?? '',
        state: json['state'] as String? ?? '',
        currencySymbol: json['currency_symbol'] as String? ?? '₹',
      );

  @override
  List<Object?> get props => [id, name, slug, gstin];
}

class ClinicBranch extends Equatable {
  final String id;
  final String clinicId;
  final String name;
  final String code;
  final String address;
  final String phone;
  final bool isPrimary;

  const ClinicBranch({
    required this.id,
    required this.clinicId,
    required this.name,
    required this.code,
    required this.address,
    required this.phone,
    this.isPrimary = false,
  });

  factory ClinicBranch.fromJson(Map<String, dynamic> json) => ClinicBranch(
        id: json['id'] as String,
        clinicId: json['clinic_id'] as String,
        name: json['name'] as String,
        code: json['code'] as String,
        address: json['address'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        isPrimary: json['is_primary'] as bool? ?? false,
      );

  @override
  List<Object?> get props => [id, clinicId, code];
}

class ClinicSettings extends Equatable {
  final String clinicId;
  final bool gstEnabled;
  final double defaultGstRate;
  final String invoicePrefix;
  final String receiptPrefix;
  final int defaultSlotDurationMinutes;
  final bool whatsappEnabled;
  final String whatsappPhoneNumberId;
  final bool whatsappSendConfirmations;
  final bool whatsappSendReminders;
  final String printPaperSize;
  final String invoiceFooterNote;

  const ClinicSettings({
    required this.clinicId,
    this.gstEnabled = true,
    this.defaultGstRate = 18.0,
    this.invoicePrefix = 'MDC-INV',
    this.receiptPrefix = 'MDC-RCPT',
    this.defaultSlotDurationMinutes = 30,
    this.whatsappEnabled = false,
    this.whatsappPhoneNumberId = '',
    this.whatsappSendConfirmations = true,
    this.whatsappSendReminders = true,
    this.printPaperSize = 'A4',
    this.invoiceFooterNote = 'Thank you for choosing Moyo Dental Clinic.',
  });

  ClinicSettings copyWith({
    bool? gstEnabled,
    double? defaultGstRate,
    String? invoicePrefix,
    String? receiptPrefix,
    int? defaultSlotDurationMinutes,
    bool? whatsappEnabled,
    String? whatsappPhoneNumberId,
    bool? whatsappSendConfirmations,
    bool? whatsappSendReminders,
    String? printPaperSize,
    String? invoiceFooterNote,
  }) =>
      ClinicSettings(
        clinicId: clinicId,
        gstEnabled: gstEnabled ?? this.gstEnabled,
        defaultGstRate: defaultGstRate ?? this.defaultGstRate,
        invoicePrefix: invoicePrefix ?? this.invoicePrefix,
        receiptPrefix: receiptPrefix ?? this.receiptPrefix,
        defaultSlotDurationMinutes: defaultSlotDurationMinutes ?? this.defaultSlotDurationMinutes,
        whatsappEnabled: whatsappEnabled ?? this.whatsappEnabled,
        whatsappPhoneNumberId: whatsappPhoneNumberId ?? this.whatsappPhoneNumberId,
        whatsappSendConfirmations: whatsappSendConfirmations ?? this.whatsappSendConfirmations,
        whatsappSendReminders: whatsappSendReminders ?? this.whatsappSendReminders,
        printPaperSize: printPaperSize ?? this.printPaperSize,
        invoiceFooterNote: invoiceFooterNote ?? this.invoiceFooterNote,
      );

  factory ClinicSettings.fromJson(Map<String, dynamic> json) => ClinicSettings(
        clinicId: json['clinic_id'] as String,
        gstEnabled: json['gst_enabled'] as bool? ?? true,
        defaultGstRate: (json['default_gst_rate'] as num?)?.toDouble() ?? 18.0,
        invoicePrefix: json['invoice_prefix'] as String? ?? 'MDC-INV',
        receiptPrefix: json['receipt_prefix'] as String? ?? 'MDC-RCPT',
        defaultSlotDurationMinutes: (json['default_slot_duration_minutes'] as num?)?.toInt() ?? 30,
        whatsappEnabled: json['whatsapp_enabled'] as bool? ?? false,
        whatsappPhoneNumberId: json['whatsapp_phone_number_id'] as String? ?? '',
        whatsappSendConfirmations: json['whatsapp_send_confirmations'] as bool? ?? true,
        whatsappSendReminders: json['whatsapp_send_reminders'] as bool? ?? true,
        printPaperSize: json['print_paper_size'] as String? ?? 'A4',
        invoiceFooterNote: json['invoice_footer_note'] as String? ?? '',
      );

  @override
  List<Object?> get props => [clinicId, gstEnabled, whatsappEnabled, printPaperSize];
}

class UserSession extends Equatable {
  final String userId;
  final String clinicId;
  final String? branchId;
  final String email;
  final String fullName;
  final String? phone;
  final String? avatarUrl;
  final AppRole role;
  final String? patientId;
  final String? doctorId;
  final bool isDemoMode;

  const UserSession({
    required this.userId,
    required this.clinicId,
    this.branchId,
    required this.email,
    required this.fullName,
    this.phone,
    this.avatarUrl,
    required this.role,
    this.patientId,
    this.doctorId,
    this.isDemoMode = false,
  });

  UserSession copyWith({String? fullName, String? phone, String? avatarUrl, AppRole? role}) => UserSession(
        userId: userId,
        clinicId: clinicId,
        branchId: branchId,
        email: email,
        fullName: fullName ?? this.fullName,
        phone: phone ?? this.phone,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        role: role ?? this.role,
        patientId: patientId,
        doctorId: doctorId,
        isDemoMode: isDemoMode,
      );

  @override
  List<Object?> get props => [userId, clinicId, role, email, isDemoMode];
}

class StaffMember extends Equatable {
  final String id;
  final String clinicId;
  final String userId;
  final String staffCode;
  final String fullName;
  final AppRole role;
  final String designation;
  final String phone;
  final String email;
  final bool isActive;

  const StaffMember({
    required this.id,
    required this.clinicId,
    required this.userId,
    required this.staffCode,
    required this.fullName,
    required this.role,
    required this.designation,
    required this.phone,
    required this.email,
    this.isActive = true,
  });

  factory StaffMember.fromJson(Map<String, dynamic> json) => StaffMember(
        id: json['id'] as String,
        clinicId: json['clinic_id'] as String,
        userId: json['user_id'] as String,
        staffCode: json['staff_code'] as String? ?? '',
        fullName: json['full_name'] as String? ?? '',
        role: AppRole.fromDb(json['role'] as String?),
        designation: json['designation'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        isActive: json['is_active'] as bool? ?? true,
      );

  @override
  List<Object?> get props => [id, staffCode, role, isActive];
}
