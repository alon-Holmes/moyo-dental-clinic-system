import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/export_print_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/clinic_state_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/widgets/dental_ui_kit.dart';
import '../export_print/document_export_sheet.dart';

class PatientProfileScreen extends ConsumerWidget {
  const PatientProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authProvider).session;
    final clinic = ref.watch(clinicProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final patient = clinic.patients.firstWhere(
      (p) => p.id == (session?.patientId ?? clinic.patients.first.id),
      orElse: () => clinic.patients.first,
    );

    final treatments = clinic.treatments.where((t) => t.patientId == patient.id).toList();
    final prescriptions = clinic.prescriptions.where((r) => r.patientId == patient.id).toList();
    final invoices = clinic.invoices.where((i) => i.patientId == patient.id).toList();
    final payments = clinic.payments.where((p) => p.patientId == patient.id).toList();
    final docs = clinic.documents.where((d) => d.patientId == patient.id).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
      children: [
        SoftClinicCard(
          child: Row(
            children: [
              DoctorAvatarTile(name: patient.fullName, size: 68, borderRadius: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(patient.fullName, style: Theme.of(context).textTheme.titleLarge),
                    Text('${patient.patientCode} • ${patient.bloodGroup}', style: Theme.of(context).textTheme.bodyMedium),
                    Text('${patient.phone} • ${patient.email}', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Export Patient Profile',
                icon: const Icon(Icons.download_rounded, color: AppColors.skyBlue),
                onPressed: () => showDocumentExportSheet(
                  context,
                  payload: ExportPrintService.patientProfilePayload(patient),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Allergies & Medical History
        SoftClinicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Medical History & Allergies',
                      style: Theme.of(context).textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _editPatientDetails(context, ref, patient),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (patient.allergies.isEmpty)
                    const ClinicStatusChip(label: 'No Known Allergies', color: AppColors.success)
                  else
                    ...patient.allergies.map((a) => ClinicStatusChip(label: 'Allergy: $a', color: AppColors.danger)),
                  ...patient.chronicConditions.map((c) => ClinicStatusChip(label: c, color: AppColors.warning)),
                ],
              ),
              if (patient.medicalNotes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(patient.medicalNotes, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Prescriptions
        SoftClinicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Prescriptions (${prescriptions.length})', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              if (prescriptions.isEmpty)
                Text('No prescriptions issued yet.', style: Theme.of(context).textTheme.bodyMedium)
              else
                ...prescriptions.map(
                  (rx) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.softCyanTint,
                      child: Icon(Icons.medication_outlined, color: AppColors.skyBlue),
                    ),
                    title: Text('${rx.prescriptionNumber} • ${rx.diagnosis}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${rx.doctorName} • ${rx.items.length} medicines • ${AppFormatters.dateMedium(rx.issuedAt)}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.skyBlue),
                      onPressed: () => showDocumentExportSheet(
                        context,
                        payload: ExportPrintService.prescriptionPayload(rx, phone: patient.phone),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Previous Treatments
        SoftClinicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Treatment History (${treatments.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (treatments.isNotEmpty)
                    TextButton(
                      onPressed: () => showDocumentExportSheet(
                        context,
                        payload: ExportPrintService.treatmentReportPayload(patient, treatments),
                      ),
                      child: const Text('Export Report'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (treatments.isEmpty)
                Text('No dental treatments recorded yet.', style: Theme.of(context).textTheme.bodyMedium)
              else
                ...treatments.map(
                  (t) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t.procedureName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${t.doctorName} • ${AppFormatters.dateMedium(t.performedAt)}'),
                    trailing: Text(AppFormatters.inr(t.cost), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Reports & Uploaded Documents
        SoftClinicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Reports & Documents (${docs.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final files = await FilePicker.pickFiles(
                        type: FileType.custom,
                        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
                      );
                      if (files.isNotEmpty) {
                        final f = files.first;
                        final bytesLen = await f.length() ?? 0;
                        ref.read(clinicProvider.notifier).addDocumentRecord(
                              patientId: patient.id,
                              fileName: f.name,
                              documentType: 'lab_report',
                              sizeBytes: bytesLen,
                            );
                      }
                    },
                    icon: const Icon(Icons.upload_file_rounded, size: 17),
                    label: const Text('Upload'),
                  ),
                ],
              ),
              if (docs.isEmpty)
                Text('No uploaded X-rays or reports.', style: Theme.of(context).textTheme.bodyMedium)
              else
                ...docs.map(
                  (d) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined, color: AppColors.skyBlue),
                    title: Text(d.fileName),
                    subtitle: Text('${(d.sizeBytes / 1024).toStringAsFixed(0)} KB • ${AppFormatters.dateMedium(d.createdAt)}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Invoices & Payments
        SoftClinicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Invoices & Payment History', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              ...invoices.map(
                (inv) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${inv.invoiceNumber} • ${AppFormatters.inr(inv.totalAmount)}'),
                  subtitle: Text('${inv.status.label} • Paid: ${AppFormatters.inr(inv.paidAmount)}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.receipt_long_rounded, color: AppColors.skyBlue),
                    onPressed: () => showDocumentExportSheet(
                      context,
                      payload: ExportPrintService.invoicePayload(inv),
                    ),
                  ),
                ),
              ),
              ...payments.map(
                (pay) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.payments_outlined, color: AppColors.success),
                  title: Text('${pay.receiptNumber} (${pay.method.label})'),
                  subtitle: Text('${pay.invoiceNumber} • ${AppFormatters.dateMedium(pay.paidAt)}'),
                  trailing: Text(AppFormatters.inr(pay.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () => showDocumentExportSheet(
                    context,
                    payload: ExportPrintService.receiptPayload(pay, phone: patient.phone),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Theme & Sign Out
        SoftClinicCard(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dark Theme'),
                subtitle: const Text('Switch between Sky Light and Clinical Dark modes'),
                secondary: Icon(isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded, color: AppColors.skyBlue),
                value: isDark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.logout_rounded, color: AppColors.danger),
                title: const Text('Logout', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
                onTap: () async {
                  await ref.read(authProvider.notifier).signOut();
                  if (context.mounted) context.go('/auth/signin');
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editPatientDetails(BuildContext context, WidgetRef ref, Patient patient) async {
    final phoneCtrl = TextEditingController(text: patient.phone);
    final addressCtrl = TextEditingController(text: patient.address);
    final allergyCtrl = TextEditingController(text: patient.allergies.join(', '));
    final notesCtrl = TextEditingController(text: patient.medicalNotes);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update Profile & Medical Info'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
              const SizedBox(height: 10),
              TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
              const SizedBox(height: 10),
              TextField(
                controller: allergyCtrl,
                decoration: const InputDecoration(labelText: 'Allergies (comma separated)'),
              ),
              const SizedBox(height: 10),
              TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Medical Notes')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved == true) {
      final allergies = allergyCtrl.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      ref.read(clinicProvider.notifier).updatePatientProfile(
            patient.copyWith(
              phone: phoneCtrl.text.trim(),
              address: addressCtrl.text.trim(),
              allergies: allergies,
              medicalNotes: notesCtrl.text.trim(),
            ),
          );
    }
  }
}
