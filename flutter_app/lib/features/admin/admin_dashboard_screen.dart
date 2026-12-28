import 'package:fl_chart/fl_chart.dart';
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
import '../billing/create_invoice_dialog.dart';
import '../export_print/document_export_sheet.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  int _nav = 0;
  String _searchQuery = '';
  AppointmentStatus? _statusFilter;
  int _pageIndex = 0;
  static const int _pageSize = 6;

  @override
  Widget build(BuildContext context) {
    final clinic = ref.watch(clinicProvider);
    final now = DateTime.now();

    final todayCount = clinic.appointments
        .where((a) =>
            a.appointmentDate.year == now.year &&
            a.appointmentDate.month == now.month &&
            a.appointmentDate.day == now.day)
        .length;
    final pendingAppts = clinic.appointments
        .where((a) => a.status == AppointmentStatus.pending || a.status == AppointmentStatus.confirmed)
        .length;
    final completedAppts = clinic.appointments.where((a) => a.status == AppointmentStatus.completed).length;
    final monthlyRevenue = clinic.payments.fold<double>(0, (s, p) => s + p.amount);
    final pendingPayments = clinic.invoices.fold<double>(0, (s, i) => s + i.balanceAmount);

    return ResponsiveAdminShell(
      title: 'Clinic Admin & Analytics Panel',
      roleBadge: 'Clinic Admin',
      selectedIndex: _nav,
      onSelected: (i) => setState(() {
        _nav = i;
        _pageIndex = 0;
      }),
      destinations: const [
        ResponsiveDestination(icon: Icons.dashboard_rounded, label: 'Overview'),
        ResponsiveDestination(icon: Icons.calendar_month_rounded, label: 'Appointments'),
        ResponsiveDestination(icon: Icons.medical_services_rounded, label: 'Doctors & Staff'),
        ResponsiveDestination(icon: Icons.cleaning_services_rounded, label: 'Services'),
        ResponsiveDestination(icon: Icons.payments_rounded, label: 'Billing & Expenses'),
        ResponsiveDestination(icon: Icons.settings_rounded, label: 'Settings & Audit'),
      ],
      actions: [
        IconButton(
          tooltip: 'Export Monthly Revenue Report',
          icon: const Icon(Icons.summarize_outlined),
          onPressed: () => showDocumentExportSheet(
            context,
            payload: ExportPrintService.monthlyRevenueReportPayload(
              month: now,
              invoices: clinic.invoices,
              expenses: clinic.expenses,
            ),
          ),
        ),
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
          _buildOverviewTab(
            context,
            clinic: clinic,
            todayCount: todayCount,
            pendingAppts: pendingAppts,
            completedAppts: completedAppts,
            monthlyRevenue: monthlyRevenue,
            pendingPayments: pendingPayments,
          ),
          _buildAppointmentsTab(context, clinic),
          _buildDoctorsAndStaffTab(context, clinic),
          _buildServicesTab(context, clinic),
          _buildBillingExpensesTab(context, clinic),
          _buildSettingsAuditTab(context, clinic),
        ],
      ),
    );
  }

  Widget _buildOverviewTab(
    BuildContext context, {
    required ClinicState clinic,
    required int todayCount,
    required int pendingAppts,
    required int completedAppts,
    required double monthlyRevenue,
    required double pendingPayments,
  }) {
    final totalExpenses = clinic.expenses.fold<double>(0, (s, e) => s + e.amount);

    final stats = [
      (label: 'Total Patients', value: '${clinic.patients.length}', icon: Icons.people_alt_outlined, color: AppColors.skyBlue),
      (label: 'Total Doctors', value: '${clinic.doctors.length}', icon: Icons.medical_information_outlined, color: AppColors.cyanTeal),
      (label: 'Total Appointments', value: '${clinic.appointments.length}', icon: Icons.event_note_outlined, color: AppColors.skyBlueDeep),
      (label: "Today's Visits", value: '$todayCount', icon: Icons.today_rounded, color: AppColors.skyBlue),
      (label: 'Pending / Active', value: '$pendingAppts', icon: Icons.hourglass_bottom_rounded, color: AppColors.warning),
      (label: 'Completed', value: '$completedAppts', icon: Icons.check_circle_outline, color: AppColors.success),
      (label: 'Monthly Revenue', value: AppFormatters.inr(monthlyRevenue, showDecimals: false), icon: Icons.currency_rupee_rounded, color: AppColors.success),
      (label: 'Pending Payments', value: AppFormatters.inr(pendingPayments, showDecimals: false), icon: Icons.account_balance_wallet_outlined, color: AppColors.danger),
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: stats
              .map(
                (s) => SizedBox(
                  width: 190,
                  child: SoftClinicCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: s.color.withValues(alpha: 0.14),
                              child: Icon(s.icon, size: 18, color: s.color),
                            ),
                            Text(s.value, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: s.color)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(s.label, style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 20),
        SoftClinicCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Revenue vs Expenses (INR ₹)', style: Theme.of(context).textTheme.titleMedium),
                  OutlinedButton.icon(
                    onPressed: () => showDocumentExportSheet(
                      context,
                      payload: ExportPrintService.monthlyRevenueReportPayload(
                        month: DateTime.now(),
                        invoices: clinic.invoices,
                        expenses: clinic.expenses,
                      ),
                    ),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                    label: const Text('Export Report'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 210,
                child: BarChart(
                  BarChartData(
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (v, _) {
                            const labels = ['Billed', 'Collected', 'Due', 'Expenses'];
                            final idx = v.toInt();
                            if (idx < 0 || idx >= labels.length) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(labels[idx], style: const TextStyle(fontSize: 12)),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      _bar(0, clinic.invoices.fold<double>(0, (s, i) => s + i.totalAmount), AppColors.skyBlue),
                      _bar(1, monthlyRevenue, AppColors.success),
                      _bar(2, pendingPayments, AppColors.warning),
                      _bar(3, totalExpenses, AppColors.danger),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  BarChartGroupData _bar(int x, double y, Color color) => BarChartGroupData(
        x: x,
        barRods: [
          BarChartRodData(
            toY: y <= 0 ? 500 : y,
            width: 32,
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      );

  Widget _buildAppointmentsTab(BuildContext context, ClinicState clinic) {
    final filtered = clinic.appointments.where((a) {
      final matchesText = _searchQuery.isEmpty ||
          a.patientName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          a.doctorName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          a.appointmentNumber.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesStatus = _statusFilter == null || a.status == _statusFilter;
      return matchesText && matchesStatus;
    }).toList();

    final start = (_pageIndex * _pageSize).clamp(0, filtered.length);
    final end = (start + _pageSize).clamp(0, filtered.length);
    final pageItems = filtered.sublist(start, end);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: TextField(
                onChanged: (v) => setState(() {
                  _searchQuery = v;
                  _pageIndex = 0;
                }),
                decoration: const InputDecoration(hintText: 'Search patient, doctor, ref...', prefixIcon: Icon(Icons.search)),
              ),
            ),
            DropdownButton<AppointmentStatus?>(
              value: _statusFilter,
              hint: const Text('All Statuses'),
              items: [
                const DropdownMenuItem(value: null, child: Text('All Statuses')),
                ...AppointmentStatus.values.map((s) => DropdownMenuItem(value: s, child: Text(s.label))),
              ],
              onChanged: (v) => setState(() {
                _statusFilter = v;
                _pageIndex = 0;
              }),
            ),
            OutlinedButton.icon(
              onPressed: () => showDocumentExportSheet(
                context,
                payload: ExportPrintService.dailyAppointmentReportPayload(DateTime.now(), filtered),
              ),
              icon: const Icon(Icons.download_rounded, size: 17),
              label: const Text('Export Filtered'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...pageItems.map(
          (a) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${a.appointmentNumber} • ${a.patientName}'),
                subtitle: Text('${a.serviceName} • ${a.doctorName} • ${AppFormatters.dateMedium(a.appointmentDate)} ${AppFormatters.formatTimeString(a.startTime)}'),
                trailing: ClinicStatusChip(label: a.status.label, color: AppColors.skyBlue),
              ),
            ),
          ),
        ),
        if (filtered.length > _pageSize)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: _pageIndex > 0 ? () => setState(() => _pageIndex--) : null,
                child: const Text('Previous'),
              ),
              Text('Page ${_pageIndex + 1}'),
              TextButton(
                onPressed: end < filtered.length ? () => setState(() => _pageIndex++) : null,
                child: const Text('Next'),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildDoctorsAndStaffTab(BuildContext context, ClinicState clinic) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Doctors (${clinic.doctors.length}) & Staff (${clinic.staff.length})',
                style: Theme.of(context).textTheme.titleLarge),
            ElevatedButton.icon(
              onPressed: () => _openCreateStaffDialog(context),
              icon: const Icon(Icons.person_add_rounded),
              label: const Text('Add Doctor / Staff'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...clinic.doctors.map(
          (d) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: DoctorAvatarTile(name: d.fullName, size: 48, borderRadius: 14),
                title: Text('${d.fullName} (${d.doctorCode})'),
                subtitle: Text('${d.qualification} • ${d.specialization} • Fee ${AppFormatters.inr(d.consultationFee, showDecimals: false)}'),
                trailing: Switch(
                  value: d.isAvailable,
                  onChanged: (v) => ref.read(clinicProvider.notifier).toggleDoctorAvailability(d.id, v),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ...clinic.staff.map(
          (s) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: DoctorAvatarTile(name: s.fullName, size: 48, borderRadius: 14),
                title: Text('${s.fullName} (${s.staffCode})'),
                subtitle: Text('${s.designation} • ${s.email}'),
                trailing: ClinicStatusChip(label: s.role.label, color: AppColors.skyBlueDeep),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildServicesTab(BuildContext context, ClinicState clinic) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Dental Services Catalog (${clinic.services.length})', style: Theme.of(context).textTheme.titleLarge),
            ElevatedButton.icon(
              onPressed: () => _openEditServiceDialog(context, null),
              icon: const Icon(Icons.add),
              label: const Text('Add Service'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...clinic.services.map(
          (s) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${s.name} • ${AppFormatters.inr(s.price, showDecimals: false)}'),
                subtitle: Text('${s.durationMinutes} mins • Tax ${s.taxRate.toStringAsFixed(0)}% • ${s.description}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: s.isActive,
                      onChanged: (v) => ref.read(clinicProvider.notifier).upsertService(s.copyWith(isActive: v)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _openEditServiceDialog(context, s),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBillingExpensesTab(BuildContext context, ClinicState clinic) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Invoices, Payments & Expenses', style: Theme.of(context).textTheme.titleLarge),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openAddExpenseDialog(context),
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 17),
                  label: const Text('Add Expense'),
                ),
                ElevatedButton.icon(
                  onPressed: () => showCreateInvoiceDialog(context),
                  icon: const Icon(Icons.receipt_long_rounded, size: 17),
                  label: const Text('Create Invoice'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...clinic.invoices.map(
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${i.invoiceNumber} • ${i.patientName}'),
                subtitle: Text('Total ${AppFormatters.inr(i.totalAmount)} | Paid ${AppFormatters.inr(i.paidAmount)} | ${i.status.label}'),
                trailing: IconButton(
                  icon: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.skyBlue),
                  onPressed: () => showDocumentExportSheet(context, payload: ExportPrintService.invoicePayload(i)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Clinic Expenses (${clinic.expenses.length})', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...clinic.expenses.map(
          (e) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SoftClinicCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(e.title),
                subtitle: Text('${e.vendorName} • ${e.category} • ${AppFormatters.dateMedium(e.expenseDate)}'),
                trailing: Text(AppFormatters.inr(e.amount), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.danger)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsAuditTab(BuildContext context, ClinicState clinic) {
    final s = clinic.settings;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Clinic Settings & WhatsApp Integration', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        SoftClinicCard(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('GST Billing Enabled (India INR ₹)'),
                value: s.gstEnabled,
                onChanged: (v) => ref.read(clinicProvider.notifier).updateClinicSettings(s.copyWith(gstEnabled: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('WhatsApp Cloud API Enabled'),
                subtitle: const Text('Server token configured via Supabase Edge Function Secrets (never in app code)'),
                value: s.whatsappEnabled,
                onChanged: (v) => ref.read(clinicProvider.notifier).updateClinicSettings(s.copyWith(whatsappEnabled: v)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Default Print Format'),
                trailing: DropdownButton<String>(
                  value: s.printPaperSize,
                  items: const [
                    DropdownMenuItem(value: 'A4', child: Text('A4 Standard')),
                    DropdownMenuItem(value: 'thermal_80mm', child: Text('Thermal 80mm')),
                    DropdownMenuItem(value: 'thermal_58mm', child: Text('Thermal 58mm')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      ref.read(clinicProvider.notifier).updateClinicSettings(s.copyWith(printPaperSize: v));
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('Security Audit Logs (${clinic.auditLogs.length})', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...clinic.auditLogs.take(15).map(
              (log) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SoftClinicCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.security_rounded, size: 18, color: AppColors.skyBlue),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('${log.action} on ${log.tableName}: ${log.summary}', style: const TextStyle(fontSize: 12.5)),
                      ),
                      Text(AppFormatters.time12h(log.createdAt), style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Future<void> _openCreateStaffDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final qualCtrl = TextEditingController(text: 'BDS, MDS');
    final specCtrl = TextEditingController(text: 'General Dentistry');
    var role = AppRole.doctor;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Create Staff / Doctor Account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<AppRole>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Account Role'),
                  items: const [
                    DropdownMenuItem(value: AppRole.doctor, child: Text('Doctor')),
                    DropdownMenuItem(value: AppRole.receptionist, child: Text('Receptionist')),
                    DropdownMenuItem(value: AppRole.clinicAdmin, child: Text('Clinic Admin')),
                  ],
                  onChanged: (v) => setLocal(() => role = v ?? AppRole.doctor),
                ),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                const SizedBox(height: 8),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Work Email')),
                const SizedBox(height: 8),
                TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
                if (role == AppRole.doctor) ...[
                  const SizedBox(height: 8),
                  TextField(controller: qualCtrl, decoration: const InputDecoration(labelText: 'Qualification')),
                  const SizedBox(height: 8),
                  TextField(controller: specCtrl, decoration: const InputDecoration(labelText: 'Specialization')),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create Account')),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      ref.read(clinicProvider.notifier).addStaffOrDoctor(
            fullName: nameCtrl.text.trim(),
            email: emailCtrl.text.trim(),
            phone: phoneCtrl.text.trim(),
            role: role,
            qualification: qualCtrl.text.trim(),
            specialization: specCtrl.text.trim(),
          );
    }
  }

  Future<void> _openEditServiceDialog(BuildContext context, DentalService? existing) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final priceCtrl = TextEditingController(text: existing != null ? existing.price.toStringAsFixed(0) : '1500');
    final durCtrl = TextEditingController(text: existing != null ? '${existing.durationMinutes}' : '30');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Dental Service' : 'Edit ${existing.name}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Service Name')),
              const SizedBox(height: 8),
              TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 8),
              TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (INR ₹)')),
              const SizedBox(height: 8),
              TextField(controller: durCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (mins)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final price = double.tryParse(priceCtrl.text.trim()) ?? 1500;
      final dur = int.tryParse(durCtrl.text.trim()) ?? 30;
      final srv = existing?.copyWith(
            name: nameCtrl.text.trim(),
            description: descCtrl.text.trim(),
            price: price,
            durationMinutes: dur,
          ) ??
          DentalService(
            id: 'srv-${DateTime.now().millisecondsSinceEpoch}',
            clinicId: ClinicController.defaultClinicId,
            name: nameCtrl.text.trim(),
            slug: nameCtrl.text.trim().toLowerCase().replaceAll(' ', '-'),
            category: 'general',
            description: descCtrl.text.trim(),
            price: price,
            durationMinutes: dur,
          );
      ref.read(clinicProvider.notifier).upsertService(srv);
    }
  }

  Future<void> _openAddExpenseDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final vendorCtrl = TextEditingController();
    final amountCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record Clinic Expense'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Expense Title')),
            const SizedBox(height: 8),
            TextField(controller: vendorCtrl, decoration: const InputDecoration(labelText: 'Vendor Name')),
            const SizedBox(height: 8),
            TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (INR ₹)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
      if (amt > 0) {
        ref.read(clinicProvider.notifier).addExpense(
              title: titleCtrl.text.trim(),
              category: 'supplies',
              vendorName: vendorCtrl.text.trim(),
              amount: amt,
              method: PaymentMethod.upi,
            );
      }
    }
  }
}
