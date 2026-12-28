import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/export_print_service.dart';
import '../../core/services/whatsapp_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/clinic_state_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/widgets/dental_ui_kit.dart';
import '../../shared/widgets/responsive_shell.dart';
import '../billing/create_invoice_dialog.dart';
import '../export_print/document_export_sheet.dart';
import '../patient/doctor_detail_booking_screen.dart';

class ReceptionistDashboardScreen extends ConsumerStatefulWidget {
  const ReceptionistDashboardScreen({super.key});

  @override
  ConsumerState<ReceptionistDashboardScreen> createState() => _ReceptionistDashboardScreenState();
}

class _ReceptionistDashboardScreenState extends ConsumerState<ReceptionistDashboardScreen> {
  int _nav = 0;
  String _patientSearch = '';

  @override
  Widget build(BuildContext context) {
    final clinic = ref.watch(clinicProvider);
    final filteredPatients = clinic.patients.where((p) {
      if (_patientSearch.isEmpty) return true;
      final q = _patientSearch.toLowerCase();
      return p.fullName.toLowerCase().contains(q) || p.phone.contains(q) || p.patientCode.toLowerCase().contains(q);
    }).toList();

    return ResponsiveAdminShell(
      title: 'Front Desk & Reception',
      roleBadge: 'Receptionist',
      selectedIndex: _nav,
      onSelected: (i) => setState(() => _nav = i),
      destinations: const [
        ResponsiveDestination(icon: Icons.event_note_rounded, label: 'Check-In'),
        ResponsiveDestination(icon: Icons.people_outline_rounded, label: 'Patients'),
        ResponsiveDestination(icon: Icons.receipt_long_rounded, label: 'Billing'),
        ResponsiveDestination(icon: Icons.medical_services_outlined, label: 'Doctors'),
      ],
      actions: [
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
          _buildCheckInTab(context, clinic),
          _buildPatientsTab(context, filteredPatients),
          _buildBillingTab(context, clinic),
          _buildDoctorAvailabilityTab(context, clinic),
        ],
      ),
    );
  }

  Widget _buildCheckInTab(BuildContext context, ClinicState clinic) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Appointments & Check-In', style: Theme.of(context).textTheme.titleLarge),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => showDocumentExportSheet(
                    context,
                    payload: ExportPrintService.dailyAppointmentReportPayload(DateTime.now(), clinic.appointments),
                  ),
                  icon: const Icon(Icons.summarize_outlined, size: 17),
                  label: const Text('Daily Report'),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openWalkInBooking(context, clinic),
                  icon: const Icon(Icons.add),
                  label: const Text('New Booking'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...clinic.appointments.map(
          (a) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftClinicCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${a.appointmentNumber} • ${AppFormatters.dateMedium(a.appointmentDate)} ${AppFormatters.formatTimeString(a.startTime)}',
                          style: const TextStyle(color: AppColors.skyBlue, fontWeight: FontWeight.w700)),
                      ClinicStatusChip(label: a.status.label, color: AppColors.skyBlue),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('${a.patientName} (${a.patientPhone})', style: Theme.of(context).textTheme.titleMedium),
                  Text('${a.serviceName} with ${a.doctorName}', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (a.status == AppointmentStatus.confirmed || a.status == AppointmentStatus.pending)
                        ElevatedButton(
                          onPressed: () => ref
                              .read(clinicProvider.notifier)
                              .updateAppointmentStatus(a.id, AppointmentStatus.checkedIn),
                          child: const Text('Check In'),
                        ),
                      OutlinedButton(
                        onPressed: () {
                          final doc = clinic.doctors.firstWhere((d) => d.id == a.doctorId);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DoctorDetailBookingScreen(
                                doctor: doc,
                                initialServiceId: a.serviceId,
                                rescheduleAppointmentId: a.id,
                              ),
                            ),
                          );
                        },
                        child: const Text('Reschedule'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => WhatsAppService.sendOrFallback(
                          clinicId: clinic.clinic.id,
                          recipientPhone: a.patientPhone,
                          type: WhatsAppMessageType.appointmentReminder,
                          messageBody: WhatsAppService.formatAppointmentMessage(a, isReminder: true),
                        ),
                        icon: const Icon(Icons.chat_rounded, size: 16, color: AppColors.whatsappGreen),
                        label: const Text('WhatsApp'),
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

  Widget _buildPatientsTab(BuildContext context, List<Patient> patients) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Patient Directory (Demographics)', style: Theme.of(context).textTheme.titleLarge),
            ElevatedButton.icon(
              onPressed: () => _openRegisterPatientDialog(context),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Register Patient'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Privacy Notice: Confidential clinical notes and prescriptions are hidden from reception roles.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        TextField(
          onChanged: (v) => setState(() => _patientSearch = v),
          decoration: const InputDecoration(
            hintText: 'Search by patient name, code, or phone...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        ...patients.map(
          (p) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: DoctorAvatarTile(name: p.fullName, size: 48, borderRadius: 14),
                title: Text('${p.fullName} (${p.patientCode})'),
                subtitle: Text('${p.phone} • ${p.email}'),
                trailing: ElevatedButton(
                  onPressed: () async {
                    final inv = await showCreateInvoiceDialog(context, preselectedPatientId: p.id);
                    if (inv != null && context.mounted) {
                      showDocumentExportSheet(context, payload: ExportPrintService.invoicePayload(inv));
                    }
                  },
                  child: const Text('Bill'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBillingTab(BuildContext context, ClinicState clinic) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Invoices & Payment Counter (INR ₹)', style: Theme.of(context).textTheme.titleLarge),
            ElevatedButton.icon(
              onPressed: () async {
                final inv = await showCreateInvoiceDialog(context);
                if (inv != null && context.mounted) {
                  showDocumentExportSheet(context, payload: ExportPrintService.invoicePayload(inv));
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('New Invoice'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...clinic.invoices.map(
          (inv) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftClinicCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${inv.invoiceNumber} • ${inv.patientName}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ClinicStatusChip(
                        label: inv.status.label,
                        color: inv.status == InvoiceStatus.paid ? AppColors.success : AppColors.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Total: ${AppFormatters.inr(inv.totalAmount)} | Paid: ${AppFormatters.inr(inv.paidAmount)} | Balance: ${AppFormatters.inr(inv.balanceAmount)}',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (inv.balanceAmount > 0)
                        ElevatedButton.icon(
                          onPressed: () => _openRecordPaymentDialog(context, inv),
                          icon: const Icon(Icons.payments_outlined, size: 16),
                          label: const Text('Record Payment'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => showDocumentExportSheet(
                          context,
                          payload: ExportPrintService.invoicePayload(inv),
                        ),
                        icon: const Icon(Icons.print_outlined, size: 16),
                        label: const Text('Print / PDF / WhatsApp'),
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

  Widget _buildDoctorAvailabilityTab(BuildContext context, ClinicState clinic) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('Doctor Availability Board', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        ...clinic.doctors.map(
          (d) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: DoctorAvatarTile(name: d.fullName, size: 48, borderRadius: 14),
                title: Text(d.fullName),
                subtitle: Text('${d.specialization} • Fee: ${AppFormatters.inr(d.consultationFee, showDecimals: false)}'),
                trailing: ClinicStatusChip(
                  label: d.isAvailable ? 'Available' : 'Unavailable',
                  color: d.isAvailable ? AppColors.success : AppColors.danger,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openRegisterPatientDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addressCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Register Walk-In Patient'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
            const SizedBox(height: 8),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
            const SizedBox(height: 8),
            TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 8),
            TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Register')),
        ],
      ),
    );
    if (ok == true && AppValidators.requiredField(nameCtrl.text) == null && AppValidators.phone(phoneCtrl.text) == null) {
      ref.read(clinicProvider.notifier).registerPatient(
            fullName: nameCtrl.text,
            phone: phoneCtrl.text,
            email: emailCtrl.text,
            address: addressCtrl.text,
          );
    }
  }

  Future<void> _openWalkInBooking(BuildContext context, ClinicState clinic) async {
    String patientId = clinic.patients.first.id;
    String doctorId = clinic.doctors.first.id;
    String serviceId = clinic.services.first.id;
    DateTime date = DateTime.now().add(const Duration(days: 1));
    String? slot;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final slots = ref.read(clinicProvider.notifier).availableSlotsForDoctor(doctorId: doctorId, date: date);
          slot ??= slots.isNotEmpty ? slots.first : null;
          return AlertDialog(
            title: const Text('New Desk Appointment'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: patientId,
                    decoration: const InputDecoration(labelText: 'Patient'),
                    items: clinic.patients.map((p) => DropdownMenuItem(value: p.id, child: Text(p.fullName))).toList(),
                    onChanged: (v) => setLocal(() => patientId = v!),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: doctorId,
                    decoration: const InputDecoration(labelText: 'Doctor'),
                    items: clinic.doctors.map((d) => DropdownMenuItem(value: d.id, child: Text(d.fullName))).toList(),
                    onChanged: (v) => setLocal(() {
                      doctorId = v!;
                      slot = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: serviceId,
                    decoration: const InputDecoration(labelText: 'Service'),
                    items: clinic.services.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                    onChanged: (v) => setLocal(() => serviceId = v!),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: slots.contains(slot) ? slot : (slots.isNotEmpty ? slots.first : null),
                    decoration: const InputDecoration(labelText: 'Available Slot (Tomorrow)'),
                    items: slots
                        .map((s) => DropdownMenuItem(value: s, child: Text(AppFormatters.formatTimeString(s))))
                        .toList(),
                    onChanged: (v) => setLocal(() => slot = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: slot == null
                    ? null
                    : () async {
                        await ref.read(clinicProvider.notifier).bookAppointment(
                              patientId: patientId,
                              doctorId: doctorId,
                              serviceId: serviceId,
                              date: date,
                              startTime: slot!,
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                child: const Text('Confirm'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openRecordPaymentDialog(BuildContext context, Invoice inv) async {
    final amountCtrl = TextEditingController(text: inv.balanceAmount.toStringAsFixed(0));
    final refCtrl = TextEditingController();
    var method = PaymentMethod.upi;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Record Payment • ${inv.invoiceNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount (INR ₹)'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<PaymentMethod>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'Payment Mode'),
                items: PaymentMethod.values
                    .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                    .toList(),
                onChanged: (v) => setLocal(() => method = v ?? PaymentMethod.upi),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(labelText: 'UPI / Card Ref (Optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save Receipt')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
      if (amt > 0 && amt <= inv.balanceAmount + 0.01) {
        final pay = ref.read(clinicProvider.notifier).recordPayment(
              invoiceId: inv.id,
              amount: amt,
              method: method,
              referenceNumber: refCtrl.text.trim(),
            );
        if (context.mounted) {
          showDocumentExportSheet(
            context,
            payload: ExportPrintService.receiptPayload(pay, phone: inv.patientPhone),
          );
        }
      }
    }
  }
}
