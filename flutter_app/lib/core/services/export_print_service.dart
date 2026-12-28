import 'dart:typed_data';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../shared/models/models.dart';
import '../utils/formatters.dart';

enum ExportDocumentType {
  patientProfile('Patient Profile'),
  appointmentDetails('Appointment Details'),
  invoice('Tax Invoice'),
  paymentReceipt('Payment Receipt'),
  prescription('Dental Prescription'),
  treatmentReport('Treatment Report'),
  doctorSchedule('Doctor Schedule'),
  dailyAppointmentReport('Daily Appointment Report'),
  monthlyRevenueReport('Monthly Revenue Report');

  final String title;
  const ExportDocumentType(this.title);
}

class ExportDocumentPayload {
  final ExportDocumentType type;
  final String referenceNumber;
  final String? recipientPhone;
  final String? subtitle;
  final List<({String label, String value})> metadata;
  final List<String> tableHeaders;
  final List<List<String>> tableRows;
  final List<({String label, String value, bool bold})> summaryLines;
  final String? notes;
  final bool containsConfidentialClinicalData;

  const ExportDocumentPayload({
    required this.type,
    required this.referenceNumber,
    this.recipientPhone,
    this.subtitle,
    this.metadata = const [],
    this.tableHeaders = const [],
    this.tableRows = const [],
    this.summaryLines = const [],
    this.notes,
    this.containsConfidentialClinicalData = false,
  });
}

class ExportPrintService {
  ExportPrintService._();

  static const PdfColor _skyBlue = PdfColor.fromInt(0xFF269CD1);
  static const PdfColor _softTint = PdfColor.fromInt(0xFFEBF6FB);
  static const PdfColor _border = PdfColor.fromInt(0xFFD9EAF3);
  static const PdfColor _darkText = PdfColor.fromInt(0xFF152232);
  static const PdfColor _mutedText = PdfColor.fromInt(0xFF5D7082);

  static Future<Uint8List?> _tryLoadLogo() async {
    try {
      final data = await rootBundle.load('assets/images/dental_clinic_logo.jpg');
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  static Future<pw.ThemeData?> _tryLoadUnicodeTheme() async {
    try {
      final regularData = await rootBundle.load('assets/fonts/DejaVuSans.ttf');
      final boldData = await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf');
      return pw.ThemeData.withFont(
        base: pw.Font.ttf(regularData),
        bold: pw.Font.ttf(boldData),
      );
    } catch (_) {
      return null;
    }
  }

  static String _sanitizeThermal(String input) {
    return input
        .replaceAll('₹', 'Rs.')
        .replaceAll('•', '-')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ');
  }

  /// Generates a branded A4 PDF with clinic logo, header, tables, footer & page numbering.
  static Future<Uint8List> buildA4Pdf({
    required Clinic clinic,
    required ClinicSettings settings,
    required ExportDocumentPayload payload,
  }) async {
    final pdfTheme = await _tryLoadUnicodeTheme();
    final doc = pw.Document(
      title: '${payload.type.title} - ${payload.referenceNumber}',
      author: clinic.name,
      theme: pdfTheme,
    );

    final logoBytes = await _tryLoadLogo();
    final logoImage = logoBytes != null ? pw.MemoryImage(logoBytes) : null;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 34),
        header: (context) => _buildHeader(clinic, payload, logoImage),
        footer: (context) => _buildFooter(context, clinic, settings, payload),
        build: (context) => [
          pw.SizedBox(height: 14),
          if (payload.containsConfidentialClinicalData)
            pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.only(bottom: 12),
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFFEF6E4),
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: const PdfColor.fromInt(0xFFF59E0B)),
              ),
              child: pw.Text(
                'CONFIDENTIAL CLINICAL RECORD - Authorized Patient & Dental Care Use Only',
                style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _darkText),
              ),
            ),
          if (payload.metadata.isNotEmpty) ...[
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: _softTint,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: _border),
              ),
              child: pw.Wrap(
                spacing: 24,
                runSpacing: 8,
                children: payload.metadata
                    .map(
                      (m) => pw.SizedBox(
                        width: 220,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(m.label.toUpperCase(), style: const pw.TextStyle(fontSize: 8, color: _mutedText)),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              m.value.isEmpty ? '-' : m.value,
                              style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: _darkText),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            pw.SizedBox(height: 16),
          ],
          if (payload.tableHeaders.isNotEmpty)
            pw.TableHelper.fromTextArray(
              headers: payload.tableHeaders,
              data: payload.tableRows,
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9.5,
              ),
              headerDecoration: const pw.BoxDecoration(color: _skyBlue),
              cellStyle: const pw.TextStyle(fontSize: 9.5, color: _darkText),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF8FCFE)),
              border: pw.TableBorder.all(color: _border, width: 0.6),
            ),
          if (payload.summaryLines.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Container(
                width: 240,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: _border),
                ),
                child: pw.Column(
                  children: payload.summaryLines
                      .map(
                        (s) => pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(vertical: 3),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                s.label,
                                style: pw.TextStyle(
                                  fontSize: s.bold ? 11 : 9.5,
                                  fontWeight: s.bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                                  color: s.bold ? _skyBlue : _mutedText,
                                ),
                              ),
                              pw.Text(
                                s.value,
                                style: pw.TextStyle(
                                  fontSize: s.bold ? 11.5 : 9.5,
                                  fontWeight: s.bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                                  color: _darkText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          ],
          if (payload.notes != null && payload.notes!.trim().isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: _border),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Notes & Instructions', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _skyBlue)),
                  pw.SizedBox(height: 4),
                  pw.Text(payload.notes!, style: const pw.TextStyle(fontSize: 9.5, color: _darkText)),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildHeader(
    Clinic clinic,
    ExportDocumentPayload payload,
    pw.MemoryImage? logo,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 12),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _skyBlue, width: 1.5)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            children: [
              if (logo != null)
                pw.Container(
                  width: 44,
                  height: 44,
                  margin: const pw.EdgeInsets.only(right: 12),
                  child: pw.Image(logo),
                ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(clinic.name, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _skyBlue)),
                  pw.Text('${clinic.address}, ${clinic.city}', style: const pw.TextStyle(fontSize: 8.5, color: _mutedText)),
                  pw.Text('Ph: ${clinic.phone} | GSTIN: ${clinic.gstin} | Reg: ${clinic.registrationNumber}',
                      style: const pw.TextStyle(fontSize: 8, color: _mutedText)),
                ],
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(payload.type.title.toUpperCase(), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _darkText)),
              pw.Text('Ref: ${payload.referenceNumber}', style: const pw.TextStyle(fontSize: 9.5, color: _skyBlue)),
              pw.Text('Date: ${AppFormatters.dateMedium(DateTime.now())}', style: const pw.TextStyle(fontSize: 8.5, color: _mutedText)),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(
    pw.Context context,
    Clinic clinic,
    ClinicSettings settings,
    ExportDocumentPayload payload,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              '${clinic.name} • ${settings.invoiceFooterNote}',
              style: const pw.TextStyle(fontSize: 8, color: _mutedText),
            ),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _skyBlue),
          ),
        ],
      ),
    );
  }

  /// Opens native print preview (A4) on Android / Web / Desktop.
  static Future<void> printA4Document({
    required Clinic clinic,
    required ClinicSettings settings,
    required ExportDocumentPayload payload,
  }) async {
    final bytes = await buildA4Pdf(clinic: clinic, settings: settings, payload: payload);
    await Printing.layoutPdf(
      name: '${payload.referenceNumber}.pdf',
      onLayout: (_) async => bytes,
    );
  }

  /// Shares PDF or PNG bytes via Android Share Sheet / Web share.
  static Future<void> shareBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? subject,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, name: fileName, mimeType: mimeType)],
        subject: subject,
      ),
    );
  }

  /// Generates ESC/POS bytes for 58mm / 80mm Bluetooth thermal receipt printers.
  static Future<List<int>> buildThermalReceiptBytes({
    required Clinic clinic,
    required ExportDocumentPayload payload,
    PaperSize paperSize = PaperSize.mm80,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(paperSize, profile);
    final bytes = <int>[];

    bytes.addAll(generator.text(
      _sanitizeThermal(clinic.name),
      styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2),
    ));
    bytes.addAll(generator.text(
      _sanitizeThermal('${clinic.city} | ${clinic.phone}'),
      styles: const PosStyles(align: PosAlign.center),
    ));
    bytes.addAll(generator.text(
      _sanitizeThermal('GSTIN: ${clinic.gstin}'),
      styles: const PosStyles(align: PosAlign.center),
    ));
    bytes.addAll(generator.hr());
    bytes.addAll(generator.text(
      _sanitizeThermal('${payload.type.title} (${payload.referenceNumber})'),
      styles: const PosStyles(bold: true),
    ));

    for (final meta in payload.metadata) {
      bytes.addAll(generator.text(_sanitizeThermal('${meta.label}: ${meta.value}')));
    }
    bytes.addAll(generator.hr());

    for (final row in payload.tableRows) {
      bytes.addAll(generator.text(_sanitizeThermal(row.join(' | '))));
    }
    if (payload.summaryLines.isNotEmpty) {
      bytes.addAll(generator.hr());
      for (final s in payload.summaryLines) {
        bytes.addAll(generator.row([
          PosColumn(text: _sanitizeThermal(s.label), width: 7, styles: PosStyles(bold: s.bold)),
          PosColumn(text: _sanitizeThermal(s.value), width: 5, styles: PosStyles(align: PosAlign.right, bold: s.bold)),
        ]));
      }
    }
    bytes.addAll(generator.hr());
    bytes.addAll(generator.text('Thank you for visiting Moyo Dental!', styles: const PosStyles(align: PosAlign.center)));
    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());
    return bytes;
  }

  static Future<List<BluetoothInfo>> scanPairedThermalPrinters() async {
    try {
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) return const [];
      return await PrintBluetoothThermal.pairedBluetooths;
    } catch (_) {
      return const [];
    }
  }

  static Future<bool> printToThermalBluetooth({
    required String macAddress,
    required Clinic clinic,
    required ExportDocumentPayload payload,
  }) async {
    try {
      final connected = await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
      if (!connected) return false;
      final bytes = await buildThermalReceiptBytes(clinic: clinic, payload: payload);
      return await PrintBluetoothThermal.writeBytes(bytes);
    } catch (_) {
      return false;
    }
  }

  // --- Convenience Builders for all 9 Required Report Types ---

  static ExportDocumentPayload invoicePayload(Invoice inv) => ExportDocumentPayload(
        type: ExportDocumentType.invoice,
        referenceNumber: inv.invoiceNumber,
        recipientPhone: inv.patientPhone,
        metadata: [
          (label: 'Patient Name', value: inv.patientName),
          (label: 'Patient Phone', value: inv.patientPhone),
          (label: 'Billing Type', value: inv.isGstInvoice ? 'GST Tax Invoice' : 'Non-GST Bill'),
          (label: 'Status', value: inv.status.label),
          (label: 'Issued Date', value: AppFormatters.dateMedium(inv.issuedAt)),
        ],
        tableHeaders: const ['Description', 'Qty', 'Rate (INR)', 'GST %', 'Amount (INR)'],
        tableRows: inv.items
            .map((item) => [
                  item.description,
                  item.quantity.toString(),
                  AppFormatters.inr(item.unitPrice),
                  '${item.taxRate.toStringAsFixed(0)}%',
                  AppFormatters.inr(item.lineBase),
                ])
            .toList(),
        summaryLines: [
          (label: 'Subtotal', value: AppFormatters.inr(inv.subtotal), bold: false),
          if (inv.discountAmount > 0)
            (label: 'Discount', value: '-${AppFormatters.inr(inv.discountAmount)}', bold: false),
          if (inv.isGstInvoice) ...[
            (label: 'CGST', value: AppFormatters.inr(inv.cgstAmount), bold: false),
            (label: 'SGST', value: AppFormatters.inr(inv.sgstAmount), bold: false),
          ],
          (label: 'Grand Total', value: AppFormatters.inr(inv.totalAmount), bold: true),
          (label: 'Paid Amount', value: AppFormatters.inr(inv.paidAmount), bold: false),
          (label: 'Balance Due', value: AppFormatters.inr(inv.balanceAmount), bold: true),
        ],
        notes: inv.notes,
      );

  static ExportDocumentPayload receiptPayload(PaymentRecord p, {String? phone}) => ExportDocumentPayload(
        type: ExportDocumentType.paymentReceipt,
        referenceNumber: p.receiptNumber,
        recipientPhone: phone,
        metadata: [
          (label: 'Patient', value: p.patientName),
          (label: 'Invoice Ref', value: p.invoiceNumber),
          (label: 'Payment Method', value: p.method.label),
          (label: 'Transaction Ref', value: p.referenceNumber.isEmpty ? 'Counter Payment' : p.referenceNumber),
          (label: 'Paid On', value: AppFormatters.dateMedium(p.paidAt)),
        ],
        tableHeaders: const ['Receipt #', 'Invoice #', 'Mode', 'Amount Paid'],
        tableRows: [
          [p.receiptNumber, p.invoiceNumber, p.method.label, AppFormatters.inr(p.amount)],
        ],
        summaryLines: [
          (label: 'Total Received', value: AppFormatters.inr(p.amount), bold: true),
        ],
      );

  static ExportDocumentPayload prescriptionPayload(Prescription rx, {String? phone}) => ExportDocumentPayload(
        type: ExportDocumentType.prescription,
        referenceNumber: rx.prescriptionNumber,
        recipientPhone: phone,
        containsConfidentialClinicalData: true,
        metadata: [
          (label: 'Patient', value: rx.patientName),
          (label: 'Prescribed By', value: rx.doctorName),
          (label: 'Diagnosis', value: rx.diagnosis),
          (label: 'Issued On', value: AppFormatters.dateMedium(rx.issuedAt)),
        ],
        tableHeaders: const ['Medication', 'Dosage', 'Frequency', 'Days', 'Timing'],
        tableRows: rx.items
            .map((m) => [
                  m.medicationName,
                  m.dosage,
                  m.frequency,
                  '${m.durationDays}d',
                  m.timingInstruction,
                ])
            .toList(),
        notes: rx.instructions,
      );

  static ExportDocumentPayload patientProfilePayload(Patient p) => ExportDocumentPayload(
        type: ExportDocumentType.patientProfile,
        referenceNumber: p.patientCode,
        recipientPhone: p.phone,
        containsConfidentialClinicalData: true,
        metadata: [
          (label: 'Patient Name', value: p.fullName),
          (label: 'Patient ID', value: p.patientCode),
          (label: 'Phone', value: p.phone),
          (label: 'Email', value: p.email),
          (label: 'Blood Group', value: p.bloodGroup),
          (label: 'Gender', value: p.gender),
        ],
        tableHeaders: const ['Clinical Category', 'Details'],
        tableRows: [
          ['Allergies', p.allergies.isEmpty ? 'None reported' : p.allergies.join(', ')],
          ['Chronic Conditions', p.chronicConditions.isEmpty ? 'None reported' : p.chronicConditions.join(', ')],
          ['Address', p.address.isEmpty ? '-' : p.address],
        ],
        notes: p.medicalNotes,
      );

  static ExportDocumentPayload appointmentPayload(Appointment a) => ExportDocumentPayload(
        type: ExportDocumentType.appointmentDetails,
        referenceNumber: a.appointmentNumber,
        recipientPhone: a.patientPhone,
        metadata: [
          (label: 'Patient', value: a.patientName),
          (label: 'Doctor', value: a.doctorName),
          (label: 'Service', value: a.serviceName),
          (label: 'Date', value: AppFormatters.dateMedium(a.appointmentDate)),
          (label: 'Time Slot', value: '${AppFormatters.formatTimeString(a.startTime)} - ${AppFormatters.formatTimeString(a.endTime)}'),
          (label: 'Status', value: a.status.label),
        ],
        notes: a.notes,
      );

  static ExportDocumentPayload treatmentReportPayload(Patient p, List<TreatmentRecord> treatments) =>
      ExportDocumentPayload(
        type: ExportDocumentType.treatmentReport,
        referenceNumber: 'TRT-${p.patientCode}',
        recipientPhone: p.phone,
        containsConfidentialClinicalData: true,
        metadata: [
          (label: 'Patient', value: p.fullName),
          (label: 'Patient Code', value: p.patientCode),
          (label: 'Total Procedures', value: treatments.length.toString()),
        ],
        tableHeaders: const ['Date', 'Procedure', 'Tooth', 'Doctor', 'Cost'],
        tableRows: treatments
            .map((t) => [
                  AppFormatters.dateMedium(t.performedAt),
                  t.procedureName,
                  t.toothNumber.isEmpty ? '-' : t.toothNumber,
                  t.doctorName,
                  AppFormatters.inr(t.cost),
                ])
            .toList(),
      );

  static ExportDocumentPayload doctorSchedulePayload(Doctor d, List<DoctorSchedule> schedules) {
    const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return ExportDocumentPayload(
      type: ExportDocumentType.doctorSchedule,
      referenceNumber: d.doctorCode,
      metadata: [
        (label: 'Doctor', value: d.fullName),
        (label: 'Specialization', value: d.specialization),
        (label: 'Qualification', value: d.qualification),
      ],
      tableHeaders: const ['Day', 'Start', 'End', 'Break', 'Available'],
      tableRows: schedules
          .map((s) => [
                days[s.dayOfWeek % 7],
                AppFormatters.formatTimeString(s.startTime),
                AppFormatters.formatTimeString(s.endTime),
                s.breakStartTime != null ? '${s.breakStartTime}-${s.breakEndTime}' : '-',
                s.isAvailable ? 'Yes' : 'Off',
              ])
          .toList(),
    );
  }

  static ExportDocumentPayload dailyAppointmentReportPayload(DateTime date, List<Appointment> appts) =>
      ExportDocumentPayload(
        type: ExportDocumentType.dailyAppointmentReport,
        referenceNumber: 'DAR-${AppFormatters.dateIso(date)}',
        metadata: [
          (label: 'Report Date', value: AppFormatters.dateMedium(date)),
          (label: 'Total Appointments', value: appts.length.toString()),
        ],
        tableHeaders: const ['Ref #', 'Time', 'Patient', 'Doctor', 'Service', 'Status'],
        tableRows: appts
            .map((a) => [
                  a.appointmentNumber,
                  AppFormatters.formatTimeString(a.startTime),
                  a.patientName,
                  a.doctorName,
                  a.serviceName,
                  a.status.label,
                ])
            .toList(),
      );

  static ExportDocumentPayload monthlyRevenueReportPayload({
    required DateTime month,
    required List<Invoice> invoices,
    required List<ExpenseRecord> expenses,
  }) {
    final billed = invoices.fold<double>(0, (sum, i) => sum + i.totalAmount);
    final collected = invoices.fold<double>(0, (sum, i) => sum + i.paidAmount);
    final expTotal = expenses.fold<double>(0, (sum, e) => sum + e.amount);
    return ExportDocumentPayload(
      type: ExportDocumentType.monthlyRevenueReport,
      referenceNumber: 'REV-${month.year}-${month.month.toString().padLeft(2, '0')}',
      metadata: [
        (label: 'Period', value: '${month.month}/${month.year}'),
        (label: 'Invoices Count', value: invoices.length.toString()),
        (label: 'Expenses Count', value: expenses.length.toString()),
      ],
      tableHeaders: const ['Invoice #', 'Patient', 'Total', 'Paid', 'Status'],
      tableRows: invoices
          .map((i) => [
                i.invoiceNumber,
                i.patientName,
                AppFormatters.inr(i.totalAmount),
                AppFormatters.inr(i.paidAmount),
                i.status.label,
              ])
          .toList(),
      summaryLines: [
        (label: 'Total Billed', value: AppFormatters.inr(billed), bold: false),
        (label: 'Total Collected', value: AppFormatters.inr(collected), bold: true),
        (label: 'Clinic Expenses', value: AppFormatters.inr(expTotal), bold: false),
        (label: 'Net Cashflow', value: AppFormatters.inr(collected - expTotal), bold: true),
      ],
    );
  }
}
