import 'package:equatable/equatable.dart';
import 'enums.dart';

class Appointment extends Equatable {
  final String id;
  final String clinicId;
  final String appointmentNumber;
  final String patientId;
  final String patientName;
  final String patientPhone;
  final String doctorId;
  final String doctorName;
  final String? serviceId;
  final String serviceName;
  final DateTime appointmentDate;
  final String startTime; // "10:00"
  final String endTime; // "10:30"
  final DateTime startsAt;
  final DateTime endsAt;
  final AppointmentStatus status;
  final String? notes;

  const Appointment({
    required this.id,
    required this.clinicId,
    required this.appointmentNumber,
    required this.patientId,
    required this.patientName,
    required this.patientPhone,
    required this.doctorId,
    required this.doctorName,
    this.serviceId,
    required this.serviceName,
    required this.appointmentDate,
    required this.startTime,
    required this.endTime,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    this.notes,
  });

  Appointment copyWith({
    AppointmentStatus? status,
    DateTime? appointmentDate,
    String? startTime,
    String? endTime,
    DateTime? startsAt,
    DateTime? endsAt,
    String? notes,
  }) =>
      Appointment(
        id: id,
        clinicId: clinicId,
        appointmentNumber: appointmentNumber,
        patientId: patientId,
        patientName: patientName,
        patientPhone: patientPhone,
        doctorId: doctorId,
        doctorName: doctorName,
        serviceId: serviceId,
        serviceName: serviceName,
        appointmentDate: appointmentDate ?? this.appointmentDate,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        startsAt: startsAt ?? this.startsAt,
        endsAt: endsAt ?? this.endsAt,
        status: status ?? this.status,
        notes: notes ?? this.notes,
      );

  @override
  List<Object?> get props => [id, appointmentNumber, doctorId, startsAt, endsAt, status];
}

class MedicalRecord extends Equatable {
  final String id;
  final String clinicId;
  final String patientId;
  final String doctorId;
  final String doctorName;
  final String? appointmentId;
  final String chiefComplaint;
  final String clinicalFindings;
  final String diagnosis;
  final List<String> toothNumbers;
  final String treatmentPlan;
  final DateTime? followUpDate;
  final DateTime createdAt;

  const MedicalRecord({
    required this.id,
    required this.clinicId,
    required this.patientId,
    required this.doctorId,
    required this.doctorName,
    this.appointmentId,
    required this.chiefComplaint,
    this.clinicalFindings = '',
    required this.diagnosis,
    this.toothNumbers = const [],
    this.treatmentPlan = '',
    this.followUpDate,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [id, patientId, doctorId, diagnosis, createdAt];
}

class TreatmentRecord extends Equatable {
  final String id;
  final String patientId;
  final String doctorId;
  final String doctorName;
  final String procedureName;
  final String toothNumber;
  final String status;
  final String notes;
  final double cost;
  final DateTime performedAt;

  const TreatmentRecord({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.doctorName,
    required this.procedureName,
    this.toothNumber = '',
    this.status = 'completed',
    this.notes = '',
    required this.cost,
    required this.performedAt,
  });

  @override
  List<Object?> get props => [id, patientId, procedureName, performedAt];
}

class PrescriptionItem extends Equatable {
  final String medicationName;
  final String dosage;
  final String frequency;
  final int durationDays;
  final String timingInstruction;
  final int quantity;

  const PrescriptionItem({
    required this.medicationName,
    required this.dosage,
    required this.frequency,
    required this.durationDays,
    this.timingInstruction = 'After food',
    this.quantity = 1,
  });

  @override
  List<Object?> get props => [medicationName, dosage, frequency, durationDays];
}

class Prescription extends Equatable {
  final String id;
  final String clinicId;
  final String prescriptionNumber;
  final String patientId;
  final String patientName;
  final String doctorId;
  final String doctorName;
  final String diagnosis;
  final String instructions;
  final List<PrescriptionItem> items;
  final DateTime issuedAt;

  const Prescription({
    required this.id,
    required this.clinicId,
    required this.prescriptionNumber,
    required this.patientId,
    required this.patientName,
    required this.doctorId,
    required this.doctorName,
    required this.diagnosis,
    this.instructions = '',
    required this.items,
    required this.issuedAt,
  });

  @override
  List<Object?> get props => [id, prescriptionNumber, patientId, items];
}

class InvoiceItem extends Equatable {
  final String description;
  final String? serviceId;
  final int quantity;
  final double unitPrice;
  final double taxRate;

  const InvoiceItem({
    required this.description,
    this.serviceId,
    this.quantity = 1,
    required this.unitPrice,
    this.taxRate = 0,
  });

  double get lineBase => quantity * unitPrice;

  @override
  List<Object?> get props => [description, quantity, unitPrice, taxRate];
}

class Invoice extends Equatable {
  final String id;
  final String clinicId;
  final String invoiceNumber;
  final String patientId;
  final String patientName;
  final String patientPhone;
  final String? appointmentId;
  final bool isGstInvoice;
  final List<InvoiceItem> items;
  final double subtotal;
  final double discountAmount;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double taxAmount;
  final double totalAmount;
  final double paidAmount;
  final InvoiceStatus status;
  final DateTime issuedAt;
  final String notes;

  const Invoice({
    required this.id,
    required this.clinicId,
    required this.invoiceNumber,
    required this.patientId,
    required this.patientName,
    required this.patientPhone,
    this.appointmentId,
    required this.isGstInvoice,
    required this.items,
    required this.subtotal,
    required this.discountAmount,
    required this.cgstAmount,
    required this.sgstAmount,
    this.igstAmount = 0,
    required this.taxAmount,
    required this.totalAmount,
    required this.paidAmount,
    required this.status,
    required this.issuedAt,
    this.notes = '',
  });

  double get balanceAmount => (totalAmount - paidAmount).clamp(0.0, double.infinity);

  Invoice copyWith({double? paidAmount, InvoiceStatus? status}) => Invoice(
        id: id,
        clinicId: clinicId,
        invoiceNumber: invoiceNumber,
        patientId: patientId,
        patientName: patientName,
        patientPhone: patientPhone,
        appointmentId: appointmentId,
        isGstInvoice: isGstInvoice,
        items: items,
        subtotal: subtotal,
        discountAmount: discountAmount,
        cgstAmount: cgstAmount,
        sgstAmount: sgstAmount,
        igstAmount: igstAmount,
        taxAmount: taxAmount,
        totalAmount: totalAmount,
        paidAmount: paidAmount ?? this.paidAmount,
        status: status ?? this.status,
        issuedAt: issuedAt,
        notes: notes,
      );

  @override
  List<Object?> get props => [id, invoiceNumber, totalAmount, paidAmount, status];
}

class PaymentRecord extends Equatable {
  final String id;
  final String receiptNumber;
  final String invoiceId;
  final String invoiceNumber;
  final String patientId;
  final String patientName;
  final double amount;
  final PaymentMethod method;
  final String referenceNumber;
  final DateTime paidAt;

  const PaymentRecord({
    required this.id,
    required this.receiptNumber,
    required this.invoiceId,
    required this.invoiceNumber,
    required this.patientId,
    required this.patientName,
    required this.amount,
    required this.method,
    this.referenceNumber = '',
    required this.paidAt,
  });

  @override
  List<Object?> get props => [id, receiptNumber, invoiceId, amount, paidAt];
}

class ExpenseRecord extends Equatable {
  final String id;
  final String title;
  final String category;
  final String vendorName;
  final double amount;
  final PaymentMethod method;
  final DateTime expenseDate;

  const ExpenseRecord({
    required this.id,
    required this.title,
    required this.category,
    required this.vendorName,
    required this.amount,
    required this.method,
    required this.expenseDate,
  });

  @override
  List<Object?> get props => [id, title, amount, expenseDate];
}

class ClinicNotification extends Equatable {
  final String id;
  final String title;
  final String body;
  final String category;
  final bool isRead;
  final DateTime createdAt;

  const ClinicNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    this.isRead = false,
    required this.createdAt,
  });

  ClinicNotification copyWith({bool? isRead}) => ClinicNotification(
        id: id,
        title: title,
        body: body,
        category: category,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
      );

  @override
  List<Object?> get props => [id, isRead, createdAt];
}

class AuditLogEntry extends Equatable {
  final String id;
  final String actorRole;
  final String action;
  final String tableName;
  final String summary;
  final DateTime createdAt;

  const AuditLogEntry({
    required this.id,
    required this.actorRole,
    required this.action,
    required this.tableName,
    required this.summary,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [id, action, createdAt];
}
