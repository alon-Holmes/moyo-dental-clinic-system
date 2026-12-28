import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/clinic_state_provider.dart';
import '../../shared/widgets/dental_ui_kit.dart';
import '../export_print/document_export_sheet.dart';
import '../../core/services/export_print_service.dart';

class DoctorDetailBookingScreen extends ConsumerStatefulWidget {
  final Doctor doctor;
  final String? initialServiceId;
  final String? rescheduleAppointmentId;

  const DoctorDetailBookingScreen({
    super.key,
    required this.doctor,
    this.initialServiceId,
    this.rescheduleAppointmentId,
  });

  @override
  ConsumerState<DoctorDetailBookingScreen> createState() => _DoctorDetailBookingScreenState();
}

class _DoctorDetailBookingScreenState extends ConsumerState<DoctorDetailBookingScreen> {
  late DateTime _weekStart;
  late DateTime _selectedDate;
  String? _selectedServiceId;
  String? _selectedSlot;
  final _notesCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _selectedDate = today.add(const Duration(days: 1));
    _weekStart = today;
    _selectedServiceId = widget.initialServiceId ??
        (widget.doctor.serviceIds.isNotEmpty ? widget.doctor.serviceIds.first : null);
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmBooking(List<DentalService> availableServices) async {
    if (_selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an available time slot.')),
      );
      return;
    }

    final session = ref.read(authProvider).session;
    final clinic = ref.read(clinicProvider);
    final patientId = session?.patientId ?? clinic.patients.first.id;
    final serviceId = _selectedServiceId ?? availableServices.first.id;

    setState(() => _submitting = true);
    try {
      final Appointment booked;
      if (widget.rescheduleAppointmentId != null) {
        booked = await ref.read(clinicProvider.notifier).rescheduleAppointment(
              appointmentId: widget.rescheduleAppointmentId!,
              newDate: _selectedDate,
              newStartTime: _selectedSlot!,
            );
      } else {
        booked = await ref.read(clinicProvider.notifier).bookAppointment(
              patientId: patientId,
              doctorId: widget.doctor.id,
              serviceId: serviceId,
              date: _selectedDate,
              startTime: _selectedSlot!,
              notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
            );
      }

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppColors.success),
              SizedBox(width: 8),
              Text('Booking Confirmed'),
            ],
          ),
          content: Text(
            'Ref: ${booked.appointmentNumber}\n'
            'Doctor: ${booked.doctorName}\n'
            'Service: ${booked.serviceName}\n'
            'Date: ${AppFormatters.dateMedium(booked.appointmentDate)}\n'
            'Slot: ${AppFormatters.formatTimeString(booked.startTime)}',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                showDocumentExportSheet(
                  context,
                  payload: ExportPrintService.appointmentPayload(booked),
                );
              },
              child: const Text('Export / WhatsApp'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context, booked);
    } on DoubleBookingException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clinicState = ref.watch(clinicProvider);
    final doc = clinicState.doctors.firstWhere(
      (d) => d.id == widget.doctor.id,
      orElse: () => widget.doctor,
    );
    final services = clinicState.services.where((s) => s.isActive).toList();
    final selectedService = services.where((s) => s.id == _selectedServiceId).firstOrNull ?? services.first;

    final slots = ref.read(clinicProvider.notifier).availableSlotsForDoctor(
          doctorId: doc.id,
          date: _selectedDate,
          durationMinutes: selectedService.durationMinutes,
        );

    final weekEnd = _weekStart.add(const Duration(days: 6));
    const dayLetters = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircularIconBadge(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  Text('Details', style: Theme.of(context).textTheme.titleLarge),
                  CircularIconBadge(
                    icon: Icons.picture_as_pdf_outlined,
                    tooltip: 'Export Doctor Schedule',
                    onTap: () {
                      final docSchedules = clinicState.schedules.where((s) => s.doctorId == doc.id).toList();
                      showDocumentExportSheet(
                        context,
                        payload: ExportPrintService.doctorSchedulePayload(doc, docSchedules),
                      );
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hero Row matching screen 3 of reference image
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doc.fullName,
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 22),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                doc.qualification,
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text(doc.specialization, style: Theme.of(context).textTheme.bodyMedium),
                              const SizedBox(height: 8),
                              ClinicStatusChip(
                                label: 'Fee: ${AppFormatters.inr(doc.consultationFee, showDecimals: false)}',
                                color: AppColors.skyBlue,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        DoctorAvatarTile(name: doc.fullName, size: 118, borderRadius: 26),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // 3-Metric Floating Stats Card
                    SoftClinicCard(
                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                      child: Row(
                        children: [
                          _StatCol(
                            icon: Icons.access_time_rounded,
                            value: '${doc.experienceYears} Years',
                            label: 'Experience',
                          ),
                          _StatCol(
                            icon: Icons.groups_outlined,
                            value: '${(doc.patientsTreatedCount / 1000).toStringAsFixed(1)}k +',
                            label: 'Patients',
                          ),
                          _StatCol(
                            icon: Icons.star_outline_rounded,
                            value: doc.reviewCount >= 1000
                                ? '${(doc.reviewCount / 1000).toStringAsFixed(1)}k +'
                                : '${doc.reviewCount} (${doc.ratingAvg})',
                            label: 'Reviews',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text('Select Service', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: services.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, idx) {
                          final srv = services[idx];
                          final selected = srv.id == selectedService.id;
                          return ChoiceChip(
                            selected: selected,
                            label: Text(
                              '${srv.name} • ${AppFormatters.inr(srv.price, showDecimals: false)}',
                              style: TextStyle(
                                color: selected ? Colors.white : null,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                            selectedColor: AppColors.skyBlue,
                            onSelected: (_) => setState(() {
                              _selectedServiceId = srv.id;
                              _selectedSlot = null;
                            }),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Schedule', style: Theme.of(context).textTheme.titleMedium),
                        Row(
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.chevron_left_rounded),
                              onPressed: () => setState(() {
                                _weekStart = _weekStart.subtract(const Duration(days: 7));
                              }),
                            ),
                            Text(
                              '${AppFormatters.dateMedium(_weekStart).substring(0, 6)} to ${AppFormatters.dateMedium(weekEnd).substring(0, 6)}',
                              style: const TextStyle(
                                color: AppColors.skyBlue,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.chevron_right_rounded),
                              onPressed: () => setState(() {
                                _weekStart = _weekStart.add(const Duration(days: 7));
                              }),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (idx) {
                        final day = _weekStart.add(Duration(days: idx));
                        final isSelected = day.year == _selectedDate.year &&
                            day.month == _selectedDate.month &&
                            day.day == _selectedDate.day;
                        return GestureDetector(
                          onTap: () => setState(() {
                            _selectedDate = day;
                            _selectedSlot = null;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 44,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              gradient: isSelected ? AppColors.primaryGradient : null,
                              color: isSelected
                                  ? null
                                  : (isDark ? AppColors.darkSurface : Colors.white),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.transparent
                                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  dayLetters[day.weekday % 7],
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: isSelected ? Colors.white70 : Theme.of(context).textTheme.bodySmall?.color,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${day.day}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: isSelected ? Colors.white : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Today Availability', style: Theme.of(context).textTheme.titleMedium),
                        Text(
                          '${slots.length} Slots',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (slots.isEmpty)
                      SoftClinicCard(
                        child: Row(
                          children: [
                            const Icon(Icons.event_busy_rounded, color: AppColors.warning),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'No open slots on this date. Please select another day.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: slots.map((slot) {
                          final selected = _selectedSlot == slot;
                          return InkWell(
                            onTap: () => setState(() => _selectedSlot = slot),
                            borderRadius: BorderRadius.circular(22),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                              decoration: BoxDecoration(
                                gradient: selected ? AppColors.primaryGradient : null,
                                color: selected ? null : (isDark ? AppColors.darkSurface : Colors.white),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: selected
                                      ? Colors.transparent
                                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                                ),
                              ),
                              child: Text(
                                AppFormatters.formatTimeString(slot),
                                style: TextStyle(
                                  color: selected ? Colors.white : null,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Symptoms or Notes (Optional)',
                        hintText: 'e.g., Mild tooth sensitivity on upper left molar',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
              child: SkyGradientButton(
                label: widget.rescheduleAppointmentId != null ? 'Confirm Reschedule' : 'Booking',
                isLoading: _submitting,
                onPressed: () => _confirmBooking(services),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _StatCol({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22, color: Theme.of(context).textTheme.bodyMedium?.color),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}
