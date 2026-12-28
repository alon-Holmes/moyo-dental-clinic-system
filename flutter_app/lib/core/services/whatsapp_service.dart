import 'package:url_launcher/url_launcher.dart';
import '../../shared/models/models.dart';
import '../config/env_config.dart';
import '../utils/formatters.dart';
import 'supabase_service.dart';

enum WhatsAppMessageType {
  appointmentConfirmation('appointment_confirmation'),
  appointmentReminder('appointment_reminder'),
  appointmentCancellation('appointment_cancellation'),
  invoiceShare('invoice_share'),
  paymentReceipt('payment_receipt'),
  prescriptionShare('prescription_share'),
  treatmentReport('treatment_report');

  final String apiValue;
  const WhatsAppMessageType(this.apiValue);
}

class WhatsAppDispatchResult {
  final bool sentViaCloudApi;
  final bool launchedFallback;
  final String message;
  final String fallbackUrl;

  const WhatsAppDispatchResult({
    required this.sentViaCloudApi,
    required this.launchedFallback,
    required this.message,
    required this.fallbackUrl,
  });
}

class WhatsAppService {
  WhatsAppService._();

  static String normalizePhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return '91$digits';
    if (digits.isEmpty) return EnvConfig.clinicWhatsAppNumber;
    return digits;
  }

  static Uri buildClickToWhatsAppUri(String phone, String message) {
    final normalized = normalizePhone(phone);
    return Uri.parse('https://wa.me/$normalized?text=${Uri.encodeComponent(message)}');
  }

  static String formatAppointmentMessage(Appointment appt, {bool isReminder = false, bool isCancelled = false}) {
    final dateStr = AppFormatters.dateMedium(appt.appointmentDate);
    final timeStr = AppFormatters.formatTimeString(appt.startTime);
    if (isCancelled) {
      return 'Moyo Dental Clinic: Your appointment (${appt.appointmentNumber}) with ${appt.doctorName} on $dateStr at $timeStr has been cancelled.';
    }
    if (isReminder) {
      return 'Reminder from Moyo Dental Clinic: Hi ${appt.patientName}, your ${appt.serviceName} appointment (${appt.appointmentNumber}) with ${appt.doctorName} is on $dateStr at $timeStr.';
    }
    return 'Moyo Dental Clinic Confirmation: Hi ${appt.patientName}, your appointment (${appt.appointmentNumber}) for ${appt.serviceName} with ${appt.doctorName} is confirmed for $dateStr at $timeStr.';
  }

  static String formatInvoiceMessage(Invoice invoice) {
    return 'Moyo Dental Clinic Invoice ${invoice.invoiceNumber}: Dear ${invoice.patientName}, Total: ${AppFormatters.inr(invoice.totalAmount)}, Paid: ${AppFormatters.inr(invoice.paidAmount)}, Balance: ${AppFormatters.inr(invoice.balanceAmount)}. Thank you!';
  }

  static String formatReceiptMessage(PaymentRecord payment) {
    return 'Moyo Dental Clinic Payment Receipt ${payment.receiptNumber}: Received ${AppFormatters.inr(payment.amount)} via ${payment.method.label} against Invoice ${payment.invoiceNumber}. Thank you!';
  }

  static String formatPrescriptionMessage(Prescription rx) {
    final meds = rx.items.map((m) => '- ${m.medicationName} (${m.dosage}, ${m.frequency} x ${m.durationDays}d)').join('\n');
    return 'Moyo Dental Clinic Rx ${rx.prescriptionNumber} for ${rx.patientName} by ${rx.doctorName}:\nDiagnosis: ${rx.diagnosis}\n$meds';
  }

  static Future<WhatsAppDispatchResult> sendOrFallback({
    required String clinicId,
    required String recipientPhone,
    required WhatsAppMessageType type,
    required String messageBody,
    String? referenceId,
    bool openClickToChatOnUnconfigured = true,
  }) async {
    final fallbackUri = buildClickToWhatsAppUri(recipientPhone, messageBody);

    final client = SupabaseService.clientOrNull;
    if (client != null && client.auth.currentSession != null) {
      try {
        final res = await client.functions.invoke(
          'whatsapp-send',
          body: {
            'clinicId': clinicId,
            'recipientPhone': recipientPhone,
            'messageType': type.apiValue,
            'textBody': messageBody,
            'referenceId': referenceId,
          },
        );
        final data = res.data as Map<String, dynamic>?;
        if (data != null && data['sent'] == true) {
          return WhatsAppDispatchResult(
            sentViaCloudApi: true,
            launchedFallback: false,
            message: 'Sent via WhatsApp Business Cloud API',
            fallbackUrl: fallbackUri.toString(),
          );
        }
      } catch (_) {
        // Fall through safely to Click-to-WhatsApp share link
      }
    }

    var launched = false;
    if (openClickToChatOnUnconfigured) {
      try {
        launched = await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
      } catch (_) {
        launched = false;
      }
    }

    return WhatsAppDispatchResult(
      sentViaCloudApi: false,
      launchedFallback: launched,
      message: launched
          ? 'Opened WhatsApp Click-to-Chat'
          : 'WhatsApp Cloud API unconfigured; share link prepared.',
      fallbackUrl: fallbackUri.toString(),
    );
  }
}
