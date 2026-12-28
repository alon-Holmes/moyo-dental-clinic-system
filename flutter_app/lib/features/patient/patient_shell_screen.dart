import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/export_print_service.dart';
import '../../core/services/whatsapp_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/clinic_state_provider.dart';
import '../../shared/widgets/dental_ui_kit.dart';
import '../export_print/document_export_sheet.dart';
import 'doctor_detail_booking_screen.dart';
import 'patient_profile_screen.dart';

class PatientShellScreen extends ConsumerStatefulWidget {
  const PatientShellScreen({super.key});

  @override
  ConsumerState<PatientShellScreen> createState() => _PatientShellScreenState();
}

class _PatientShellScreenState extends ConsumerState<PatientShellScreen> {
  int _tab = 0;
  String _selectedServiceId = 'srv-1';
  String _searchQuery = '';

  IconData _iconForService(String category) {
    switch (category) {
      case 'restorative':
        return Icons.healing_rounded;
      case 'preventive':
        return Icons.cleaning_services_rounded;
      case 'cosmetic':
        return Icons.auto_awesome_rounded;
      case 'endodontics':
        return Icons.medical_services_rounded;
      case 'implantology':
        return Icons.precision_manufacturing_rounded;
      case 'orthodontics':
        return Icons.grid_on_rounded;
      case 'pediatric':
        return Icons.child_care_rounded;
      default:
        return Icons.health_and_safety_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final clinic = ref.watch(clinicProvider);
    final session = ref.watch(authProvider).session;
    final patientId = session?.patientId ?? clinic.patients.first.id;
    final firstName = (session?.fullName ?? 'Neha').split(' ').first;
    final unreadCount = clinic.notifications.where((n) => !n.isRead).length;

    final myAppointments = clinic.appointments
        .where((a) => a.patientId == patientId)
        .toList()
      ..sort((a, b) => b.startsAt.compareTo(a.startsAt));

    final upcoming = myAppointments
        .where((a) => a.status.isActiveSlot && a.endsAt.isAfter(DateTime.now()))
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    final filteredDoctors = clinic.doctors.where((d) {
      final matchesQuery = _searchQuery.isEmpty ||
          d.fullName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          d.specialization.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesQuery;
    }).toList();

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [
            _buildHomeTab(
              context,
              clinic: clinic,
              firstName: firstName,
              unreadCount: unreadCount,
              upcoming: upcoming.firstOrNull,
              doctors: filteredDoctors,
              recentVisits: myAppointments.where((a) => a.status == AppointmentStatus.completed).toList(),
            ),
            _buildDoctorsDirectoryTab(context, clinic, filteredDoctors),
            _buildAppointmentsTab(context, clinic, myAppointments),
            const PatientProfileScreen(),
          ],
        ),
      ),
      bottomNavigationBar: DiamondBottomNavBar(
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        centerTooltip: 'Quick Book',
        onCenterTap: () {
          final targetDoc = clinic.doctors.first;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DoctorDetailBookingScreen(
                doctor: targetDoc,
                initialServiceId: _selectedServiceId,
              ),
            ),
          );
        },
        items: const [
          DiamondBottomNavItem(icon: Icons.home_rounded, label: 'Home'),
          DiamondBottomNavItem(icon: Icons.medical_information_outlined, label: 'Doctors'),
          DiamondBottomNavItem(icon: Icons.calendar_month_outlined, label: 'Calendar'),
          DiamondBottomNavItem(icon: Icons.person_outline_rounded, label: 'Profile'),
        ],
      ),
    );
  }

  Widget _buildHomeTab(
    BuildContext context, {
    required ClinicState clinic,
    required String firstName,
    required int unreadCount,
    required Appointment? upcoming,
    required List<Doctor> doctors,
    required List<Appointment> recentVisits,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final services = clinic.services.where((s) => s.isActive).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 108),
      children: [
        // Top Bar matching Screen 2
        Row(
          children: [
            DoctorAvatarTile(name: firstName, size: 46, borderRadius: 23),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hi, $firstName!', style: Theme.of(context).textTheme.titleMedium),
                  Text('How do you feel today?', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            CircularIconBadge(
              icon: Icons.search_rounded,
              tooltip: 'Search Doctors',
              onTap: () => setState(() => _tab = 1),
            ),
            const SizedBox(width: 10),
            CircularIconBadge(
              icon: Icons.notifications_none_rounded,
              showDot: unreadCount > 0,
              tooltip: 'Notifications',
              onTap: () => _showNotificationsSheet(context, clinic.notifications),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // Upcoming Appointment Card
        Text('Upcoming Appointment', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (upcoming == null)
          SoftClinicCard(
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, color: AppColors.skyBlue, size: 28),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text('No upcoming dental visits. Tap + below to book in seconds.'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DoctorDetailBookingScreen(doctor: clinic.doctors.first),
                      ),
                    );
                  },
                  child: const Text('Book'),
                ),
              ],
            ),
          )
        else
          LayeredUpcomingCard(
            child: Column(
              children: [
                Row(
                  children: [
                    DoctorAvatarTile(name: upcoming.doctorName, size: 48, borderRadius: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(upcoming.doctorName, style: Theme.of(context).textTheme.titleMedium),
                          Text(upcoming.serviceName, style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => showDocumentExportSheet(
                        context,
                        payload: ExportPrintService.appointmentPayload(upcoming),
                      ),
                      child: const Text('View Details', style: TextStyle(color: AppColors.skyBlue, fontSize: 12.5)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.calendar_month_outlined, size: 16, color: AppColors.skyBlue),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        AppFormatters.dateLong(upcoming.appointmentDate),
                        style: Theme.of(context).textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.access_time_rounded, size: 16, color: AppColors.skyBlue),
                    const SizedBox(width: 6),
                    Text(AppFormatters.formatTimeString(upcoming.startTime), style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          final doc = clinic.doctors.firstWhere((d) => d.id == upcoming.doctorId);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DoctorDetailBookingScreen(
                                doctor: doc,
                                initialServiceId: upcoming.serviceId,
                                rescheduleAppointmentId: upcoming.id,
                              ),
                            ),
                          );
                        },
                        child: const Text('Reschedule'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SkyGradientButton(
                        height: 46,
                        icon: Icons.qr_code_2_rounded,
                        label: 'Check-In Pass',
                        onPressed: () => showDocumentExportSheet(
                          context,
                          payload: ExportPrintService.appointmentPayload(upcoming),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 22),
        // Our Services Horizontal Chips matching Screen 2
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Our Services', style: Theme.of(context).textTheme.titleMedium),
            TextButton(
              onPressed: () => _showAllServicesSheet(context, services, clinic.doctors),
              child: const Text('See All'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 50,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: services.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final srv = services[index];
              final selected = srv.id == _selectedServiceId;
              return GestureDetector(
                onTap: () => setState(() => _selectedServiceId = srv.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                  decoration: BoxDecoration(
                    gradient: selected ? AppColors.primaryGradient : null,
                    color: selected ? null : (isDark ? AppColors.darkSurface : Colors.white),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: selected ? Colors.transparent : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.skyBlue.withValues(alpha: selected ? 0.25 : 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: selected ? Colors.white.withValues(alpha: 0.25) : AppColors.softCyanTint,
                        child: Icon(
                          _iconForService(srv.category),
                          size: 18,
                          color: selected ? Colors.white : AppColors.skyBlue,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        srv.name,
                        style: TextStyle(
                          color: selected ? Colors.white : null,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        // Doctors Near You
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text('Doctors near you', style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis)),
            TextButton(onPressed: () => setState(() => _tab = 1), child: const Text('See All')),
          ],
        ),
        const SizedBox(height: 8),
        ...doctors.map((doc) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _DoctorCard(
                doctor: doc,
                isFavorite: clinic.favoriteDoctorIds.contains(doc.id),
                onToggleFav: () => ref.read(clinicProvider.notifier).toggleFavoriteDoctor(doc.id),
                onBook: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DoctorDetailBookingScreen(
                      doctor: doc,
                      initialServiceId: _selectedServiceId,
                    ),
                  ),
                ),
              ),
            )),
        if (recentVisits.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Recent Visits', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...recentVisits.take(2).map(
                (v) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SoftClinicCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: AppColors.successSoft,
                          child: Icon(Icons.verified_rounded, color: AppColors.success, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${v.serviceName} • ${v.doctorName}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(AppFormatters.dateMedium(v.appointmentDate), style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.download_rounded, color: AppColors.skyBlue),
                          onPressed: () => showDocumentExportSheet(
                            context,
                            payload: ExportPrintService.appointmentPayload(v),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ],
    );
  }

  Widget _buildDoctorsDirectoryTab(BuildContext context, ClinicState clinic, List<Doctor> doctors) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 100),
      children: [
        Text('Doctor Directory', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        TextField(
          onChanged: (v) => setState(() => _searchQuery = v),
          decoration: const InputDecoration(
            hintText: 'Search doctor name or specialization...',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 14),
        ...doctors.map(
          (doc) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _DoctorCard(
              doctor: doc,
              showExtendedInfo: true,
              isFavorite: clinic.favoriteDoctorIds.contains(doc.id),
              onToggleFav: () => ref.read(clinicProvider.notifier).toggleFavoriteDoctor(doc.id),
              onBook: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => DoctorDetailBookingScreen(doctor: doc)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAppointmentsTab(BuildContext context, ClinicState clinic, List<Appointment> appointments) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 100),
      children: [
        Text('My Appointments', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 14),
        if (appointments.isEmpty)
          const EmptyStateWidget(
            icon: Icons.calendar_month_outlined,
            title: 'No Appointments Yet',
            subtitle: 'Tap the + button below to schedule your dental visit.',
          )
        else
          ...appointments.map((a) {
            final color = a.status == AppointmentStatus.completed
                ? AppColors.success
                : (a.status == AppointmentStatus.cancelled ? AppColors.danger : AppColors.skyBlue);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SoftClinicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(a.appointmentNumber, style: const TextStyle(color: AppColors.skyBlue, fontWeight: FontWeight.w700)),
                        ClinicStatusChip(label: a.status.label, color: color),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('${a.serviceName} with ${a.doctorName}', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      '${AppFormatters.dateMedium(a.appointmentDate)} • ${AppFormatters.formatTimeString(a.startTime)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (a.status.isActiveSlot && a.status != AppointmentStatus.completed) ...[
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
                          TextButton(
                            onPressed: () => ref
                                .read(clinicProvider.notifier)
                                .updateAppointmentStatus(a.id, AppointmentStatus.cancelled),
                            child: const Text('Cancel', style: TextStyle(color: AppColors.danger)),
                          ),
                        ],
                        TextButton.icon(
                          onPressed: () => showDocumentExportSheet(
                            context,
                            payload: ExportPrintService.appointmentPayload(a),
                          ),
                          icon: const Icon(Icons.download_rounded, size: 17),
                          label: const Text('PDF / Share'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  void _showNotificationsSheet(BuildContext context, List<ClinicNotification> notifications) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Notifications', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ...notifications.map(
            (n) => ListTile(
              leading: Icon(
                n.isRead ? Icons.notifications_none : Icons.notifications_active,
                color: AppColors.skyBlue,
              ),
              title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(n.body),
              onTap: () => ref.read(clinicProvider.notifier).markNotificationRead(n.id),
            ),
          ),
        ],
      ),
    );
  }

  void _showAllServicesSheet(BuildContext context, List<DentalService> services, List<Doctor> doctors) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, ctrl) => ListView.separated(
          controller: ctrl,
          padding: const EdgeInsets.all(20),
          itemCount: services.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, idx) {
            if (idx == 0) {
              return Text('All Dental Services (${services.length})', style: Theme.of(context).textTheme.titleLarge);
            }
            final srv = services[idx - 1];
            return SoftClinicCard(
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _selectedServiceId = srv.id);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DoctorDetailBookingScreen(
                      doctor: doctors.first,
                      initialServiceId: srv.id,
                    ),
                  ),
                );
              },
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.softCyanTint,
                    child: Icon(_iconForService(srv.category), color: AppColors.skyBlue),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(srv.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(srv.description, style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 4),
                        Text('${srv.durationMinutes} mins', style: const TextStyle(color: AppColors.skyBlue, fontSize: 12)),
                      ],
                    ),
                  ),
                  Text(
                    AppFormatters.inr(srv.price, showDecimals: false),
                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.skyBlueDeep),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  final Doctor doctor;
  final bool isFavorite;
  final bool showExtendedInfo;
  final VoidCallback onToggleFav;
  final VoidCallback onBook;

  const _DoctorCard({
    required this.doctor,
    required this.isFavorite,
    required this.onToggleFav,
    required this.onBook,
    this.showExtendedInfo = false,
  });

  @override
  Widget build(BuildContext context) {
    return SoftClinicCard(
      onTap: onBook,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DoctorAvatarTile(name: doctor.fullName, size: 84, borderRadius: 18),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(doctor.fullName, style: Theme.of(context).textTheme.titleMedium),
                    ),
                    InkWell(
                      onTap: onToggleFav,
                      child: Icon(
                        isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: isFavorite ? AppColors.danger : Theme.of(context).textTheme.bodySmall?.color,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.star_rounded, color: AppColors.starAmber, size: 16),
                    const SizedBox(width: 3),
                    Text('${doctor.ratingAvg}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        doctor.specialization,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                if (showExtendedInfo) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${doctor.qualification} • ${doctor.experienceYears} yrs • ${AppFormatters.inr(doctor.consultationFee, showDecimals: false)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 14, color: AppColors.skyBlue),
                    const SizedBox(width: 4),
                    Text(doctor.clinicName, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    InkWell(
                      onTap: () => WhatsAppService.sendOrFallback(
                        clinicId: doctor.clinicId,
                        recipientPhone: '',
                        type: WhatsAppMessageType.appointmentConfirmation,
                        messageBody: 'Hello Moyo Dental Clinic, I would like to consult ${doctor.fullName}.',
                      ),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.successSoft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(Icons.chat_rounded, size: 16, color: AppColors.whatsappGreen),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: onBook,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_today_rounded, size: 13, color: Colors.white),
                            SizedBox(width: 6),
                            Text('Book Slot', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
