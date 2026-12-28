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
import '../../shared/widgets/responsive_shell.dart';
import '../export_print/document_export_sheet.dart';

class DoctorDashboardScreen extends ConsumerStatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  ConsumerState<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends ConsumerState<DoctorDashboardScreen> {
  int _nav = 0;

  @override
  Widget build(BuildContext context) {
    final clinic = ref.watch(clinicProvider);
    final session = ref.watch(authProvider).session;
    final doctorId = session?.doctorId ?? 'doc-2';
    final doctor = clinic.doctors.firstWhere((d) => d.id == doctorId, orElse: () => clinic.doctors.first);

    final myAppts = clinic.appointments.where((a) => a.doctorId == doctor.id).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    final now = DateTime.now();
    final todayAppts = myAppts
        .where((a) =>
            a.appointmentDate.year == now.year &&
            a.appointmentDate.month == now.month &&
            a.appointmentDate.day == now.day)
        .toList();

    final assignedPatientIds = {
      ...myAppts.map((a) => a.patientId),
      ...clinic.treatments.where((t) => t.doctorId == doctor.id).map((t) => t.patientId),
    };
    final myPatients = clinic.patients.where((p) => assignedPatientIds.contains(p.id)).toList();

    return ResponsiveAdminShell(
      title: 'Doctor Clinical Workspace',
      roleBadge: doctor.fullName,
      selectedIndex: _nav,
      onSelected: (i) => setState(() => _nav = i),
      destinations: const [
        ResponsiveDestination(icon: Icons.today_rounded, label: 'Queue'),
        ResponsiveDestination(icon: Icons.people_outline_rounded, label: 'Patients'),
        ResponsiveDestination(icon: Icons.medication_outlined, label: 'Rx & Care'),
        ResponsiveDestination(icon: Icons.schedule_rounded, label: 'Schedule'),
      ],
      actions: [
        Switch(
          value: doctor.isAvailable,
          onChanged: (v) => ref.read(clinicProvider.notifier).toggleDoctorAvailability(doctor.id, v),
        ),
        const SizedBox(width: 6),
        IconButton(
          icon: const Icon(Icons.brightness_6_outlined),
          onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
        ),
        IconButton(
          icon: const Icon(Icons.logout_rounded),
          onPressed: () async {
            await ref.read(authProvider.notifier).signOut();
            if (context.mounted) context.go('/auth/signin');
          },
        ),
      ],
      body: IndexedStack(
        index: _nav,
        children: [
          _buildQueueTab(context, doctor, todayAppts, myAppts),
          _buildPatientsTab(context, session, doctor, myPatients),
          _buildPrescriptionsTab(context, doctor, myPatients, clinic.prescriptions.where((r) => r.doctorId == doctor.id).toList()),
          _buildScheduleTab(context, doctor, clinic.schedules.where((s) => s.doctorId == doctor.id).toList()),
        ],
      ),
    );
  }

  Widget _buildQueueTab(
    BuildContext context,
    Doctor doctor,
    List<Appointment> todayAppts,
    List<Appointment> allMyAppts,
  ) {
    final upcoming = allMyAppts.where((a) => a.status.isActiveSlot && a.status != AppointmentStatus.completed).toList();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _MetricBox(label: "Today's Visits", value: '${todayAppts.length}', icon: Icons.event_available_rounded),
            _MetricBox(label: 'Upcoming Queue', value: '${upcoming.length}', icon: Icons.pending_actions_rounded),
            _MetricBox(label: 'Status', value: doctor.isAvailable ? 'Available' : 'Paused', icon: Icons.verified_user_outlined),
          ],
        ),
        const SizedBox(height: 18),
        Text("Today's & Upcoming Appointments", style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        if (allMyAppts.isEmpty)
          const EmptyStateWidget(
            icon: Icons.event_note_rounded,
            title: 'No Assigned Appointments',
            subtitle: 'New bookings for you will appear here automatically.',
          )
        else
          ...allMyAppts.map(
            (a) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SoftClinicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${a.appointmentNumber} • ${AppFormatters.formatTimeString(a.startTime)}',
                            style: const TextStyle(color: AppColors.skyBlue, fontWeight: FontWeight.w700)),
                        ClinicStatusChip(label: a.status.label, color: AppColors.skyBlue),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(a.patientName, style: Theme.of(context).textTheme.titleMedium),
                    Text('${a.serviceName} • ${AppFormatters.dateMedium(a.appointmentDate)}',
                        style: Theme.of(context).textTheme.bodyMedium),
                    if (a.notes != null && a.notes!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Note: ${a.notes}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (a.status == AppointmentStatus.confirmed || a.status == AppointmentStatus.checkedIn)
                          ElevatedButton(
                            onPressed: () => ref
                                .read(clinicProvider.notifier)
                                .updateAppointmentStatus(a.id, AppointmentStatus.inProgress),
                            child: const Text('Start Consult'),
                          ),
                        if (a.status == AppointmentStatus.inProgress)
                          ElevatedButton(
                            onPressed: () => ref
                                .read(clinicProvider.notifier)
                                .updateAppointmentStatus(a.id, AppointmentStatus.completed),
                            child: const Text('Mark Completed'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => _openDiagnosisDialog(context, doctor, a.patientId, appointmentId: a.id),
                          icon: const Icon(Icons.note_add_outlined, size: 16),
                          label: const Text('Add Diagnosis'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _openPrescriptionDialog(context, doctor, a.patientId),
                          icon: const Icon(Icons.medication_outlined, size: 16),
                          label: const Text('Write Rx'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPatientsTab(
    BuildContext context,
    UserSession? session,
    Doctor doctor,
    List<Patient> myPatients,
  ) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('Authorized Assigned Patients (${myPatients.length})', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Access restricted strictly to patients assigned to ${doctor.fullName}.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        ...myPatients.map((p) {
          final records = session != null
              ? ref.read(clinicProvider.notifier).getAuthorizedMedicalRecords(session: session, patientId: p.id)
              : <MedicalRecord>[];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftClinicCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DoctorAvatarTile(name: p.fullName, size: 52, borderRadius: 14),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${p.fullName} (${p.patientCode})', style: Theme.of(context).textTheme.titleMedium),
                            Text('Blood: ${p.bloodGroup} • Allergies: ${p.allergies.isEmpty ? 'None' : p.allergies.join(', ')}',
                                style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.note_add_rounded, color: AppColors.skyBlue),
                        onPressed: () => _openDiagnosisDialog(context, doctor, p.id),
                      ),
                    ],
                  ),
                  if (records.isNotEmpty) ...[
                    const Divider(height: 16),
                    ...records.take(3).map(
                          (r) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '• ${AppFormatters.dateMedium(r.createdAt)}: ${r.diagnosis} (${r.treatmentPlan})',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildPrescriptionsTab(
    BuildContext context,
    Doctor doctor,
    List<Patient> patients,
    List<Prescription> rxList,
  ) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Prescriptions (${rxList.length})', style: Theme.of(context).textTheme.titleLarge),
            if (patients.isNotEmpty)
              ElevatedButton.icon(
                onPressed: () => _openPrescriptionDialog(context, doctor, patients.first.id),
                icon: const Icon(Icons.add),
                label: const Text('New Rx'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ...rxList.map(
          (rx) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${rx.prescriptionNumber} • ${rx.patientName}'),
                subtitle: Text('${rx.diagnosis}\n${rx.items.map((i) => '${i.medicationName} (${i.dosage})').join(', ')}'),
                trailing: IconButton(
                  icon: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.skyBlue),
                  onPressed: () => showDocumentExportSheet(
                    context,
                    payload: ExportPrintService.prescriptionPayload(rx),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleTab(BuildContext context, Doctor doctor, List<DoctorSchedule> schedules) {
    const days = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Availability & Timings', style: Theme.of(context).textTheme.titleLarge),
            OutlinedButton.icon(
              onPressed: () => showDocumentExportSheet(
                context,
                payload: ExportPrintService.doctorSchedulePayload(doctor, schedules),
              ),
              icon: const Icon(Icons.print_outlined, size: 17),
              label: const Text('Export Schedule'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...schedules.map(
          (s) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftClinicCard(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(days[s.dayOfWeek % 7], style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${AppFormatters.formatTimeString(s.startTime)} - ${AppFormatters.formatTimeString(s.endTime)}'),
                value: s.isAvailable,
                onChanged: (v) => ref.read(clinicProvider.notifier).updateDoctorSchedule(s.copyWith(isAvailable: v)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openDiagnosisDialog(BuildContext context, Doctor doctor, String patientId, {String? appointmentId}) async {
    final complaintCtrl = TextEditingController();
    final diagnosisCtrl = TextEditingController();
    final planCtrl = TextEditingController();
    final toothCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clinical Diagnosis & Follow-up'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: complaintCtrl, decoration: const InputDecoration(labelText: 'Chief Complaint')),
              const SizedBox(height: 10),
              TextField(controller: diagnosisCtrl, decoration: const InputDecoration(labelText: 'Diagnosis')),
              const SizedBox(height: 10),
              TextField(controller: toothCtrl, decoration: const InputDecoration(labelText: 'Tooth Numbers (e.g. 26, 36)')),
              const SizedBox(height: 10),
              TextField(controller: planCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Treatment Plan')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save Record')),
        ],
      ),
    );
    if (ok == true && diagnosisCtrl.text.trim().isNotEmpty) {
      ref.read(clinicProvider.notifier).addMedicalRecord(
            patientId: patientId,
            doctorId: doctor.id,
            appointmentId: appointmentId,
            chiefComplaint: complaintCtrl.text.trim().isEmpty ? 'Dental consultation' : complaintCtrl.text.trim(),
            diagnosis: diagnosisCtrl.text.trim(),
            toothNumbers: toothCtrl.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
            treatmentPlan: planCtrl.text.trim(),
            followUpDate: DateTime.now().add(const Duration(days: 7)),
          );
    }
  }

  Future<void> _openPrescriptionDialog(BuildContext context, Doctor doctor, String patientId) async {
    final diagCtrl = TextEditingController();
    final medCtrl = TextEditingController(text: 'Amoxicillin + Clavulanate 625mg');
    final doseCtrl = TextEditingController(text: '1 Tablet');
    final freqCtrl = TextEditingController(text: 'Twice Daily (BD)');
    final daysCtrl = TextEditingController(text: '5');
    final instrCtrl = TextEditingController(text: 'Take after meals. Warm saline rinses 3x/day.');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Prescription'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: diagCtrl, decoration: const InputDecoration(labelText: 'Diagnosis')),
              const SizedBox(height: 8),
              TextField(controller: medCtrl, decoration: const InputDecoration(labelText: 'Medication Name')),
              const SizedBox(height: 8),
              TextField(controller: doseCtrl, decoration: const InputDecoration(labelText: 'Dosage')),
              const SizedBox(height: 8),
              TextField(controller: freqCtrl, decoration: const InputDecoration(labelText: 'Frequency')),
              const SizedBox(height: 8),
              TextField(controller: daysCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (Days)')),
              const SizedBox(height: 8),
              TextField(controller: instrCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Instructions')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Issue Rx')),
        ],
      ),
    );
    if (ok == true && medCtrl.text.trim().isNotEmpty) {
      final rx = ref.read(clinicProvider.notifier).createPrescription(
            patientId: patientId,
            doctorId: doctor.id,
            diagnosis: diagCtrl.text.trim().isEmpty ? 'Dental Care' : diagCtrl.text.trim(),
            instructions: instrCtrl.text.trim(),
            items: [
              PrescriptionItem(
                medicationName: medCtrl.text.trim(),
                dosage: doseCtrl.text.trim(),
                frequency: freqCtrl.text.trim(),
                durationDays: int.tryParse(daysCtrl.text.trim()) ?? 5,
              ),
            ],
          );
      if (context.mounted) {
        showDocumentExportSheet(context, payload: ExportPrintService.prescriptionPayload(rx));
      }
    }
  }
}

class _MetricBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _MetricBox({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: SoftClinicCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.softCyanTint,
              child: Icon(icon, color: AppColors.skyBlue),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: Theme.of(context).textTheme.titleLarge),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
