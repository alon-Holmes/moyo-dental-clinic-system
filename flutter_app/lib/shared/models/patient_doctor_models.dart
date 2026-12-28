import 'package:equatable/equatable.dart';

class Patient extends Equatable {
  final String id;
  final String clinicId;
  final String? userId;
  final String patientCode;
  final String fullName;
  final String phone;
  final String email;
  final DateTime? dateOfBirth;
  final String gender;
  final String bloodGroup;
  final String address;
  final List<String> allergies;
  final List<String> chronicConditions;
  final String medicalNotes;
  final bool whatsappOptIn;

  const Patient({
    required this.id,
    required this.clinicId,
    this.userId,
    required this.patientCode,
    required this.fullName,
    required this.phone,
    required this.email,
    this.dateOfBirth,
    this.gender = 'prefer_not_to_say',
    this.bloodGroup = 'O+',
    this.address = '',
    this.allergies = const [],
    this.chronicConditions = const [],
    this.medicalNotes = '',
    this.whatsappOptIn = true,
  });

  Patient copyWith({
    String? fullName,
    String? phone,
    String? email,
    String? address,
    String? bloodGroup,
    List<String>? allergies,
    List<String>? chronicConditions,
    String? medicalNotes,
    bool? whatsappOptIn,
  }) =>
      Patient(
        id: id,
        clinicId: clinicId,
        userId: userId,
        patientCode: patientCode,
        fullName: fullName ?? this.fullName,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        dateOfBirth: dateOfBirth,
        gender: gender,
        bloodGroup: bloodGroup ?? this.bloodGroup,
        address: address ?? this.address,
        allergies: allergies ?? this.allergies,
        chronicConditions: chronicConditions ?? this.chronicConditions,
        medicalNotes: medicalNotes ?? this.medicalNotes,
        whatsappOptIn: whatsappOptIn ?? this.whatsappOptIn,
      );

  factory Patient.fromJson(Map<String, dynamic> json) => Patient(
        id: json['id'] as String,
        clinicId: json['clinic_id'] as String,
        userId: json['user_id'] as String?,
        patientCode: json['patient_code'] as String? ?? '',
        fullName: json['full_name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        dateOfBirth: json['date_of_birth'] != null ? DateTime.tryParse(json['date_of_birth'] as String) : null,
        gender: json['gender'] as String? ?? 'prefer_not_to_say',
        bloodGroup: json['blood_group'] as String? ?? 'O+',
        address: json['address'] as String? ?? '',
        allergies: (json['allergies'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
        chronicConditions: (json['chronic_conditions'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
        medicalNotes: json['medical_notes'] as String? ?? '',
        whatsappOptIn: json['whatsapp_opt_in'] as bool? ?? true,
      );

  @override
  List<Object?> get props => [id, patientCode, fullName, phone, allergies];
}

class Doctor extends Equatable {
  final String id;
  final String clinicId;
  final String userId;
  final String doctorCode;
  final String fullName;
  final String qualification;
  final String specialization;
  final int experienceYears;
  final double consultationFee;
  final String bio;
  final String? photoUrl;
  final double ratingAvg;
  final int reviewCount;
  final int patientsTreatedCount;
  final bool isAvailable;
  final String clinicName;
  final List<String> serviceIds;

  const Doctor({
    required this.id,
    required this.clinicId,
    required this.userId,
    required this.doctorCode,
    required this.fullName,
    required this.qualification,
    required this.specialization,
    required this.experienceYears,
    required this.consultationFee,
    this.bio = '',
    this.photoUrl,
    this.ratingAvg = 4.8,
    this.reviewCount = 120,
    this.patientsTreatedCount = 1500,
    this.isAvailable = true,
    this.clinicName = 'Moyo Clinic',
    this.serviceIds = const [],
  });

  Doctor copyWith({bool? isAvailable, double? consultationFee}) => Doctor(
        id: id,
        clinicId: clinicId,
        userId: userId,
        doctorCode: doctorCode,
        fullName: fullName,
        qualification: qualification,
        specialization: specialization,
        experienceYears: experienceYears,
        consultationFee: consultationFee ?? this.consultationFee,
        bio: bio,
        photoUrl: photoUrl,
        ratingAvg: ratingAvg,
        reviewCount: reviewCount,
        patientsTreatedCount: patientsTreatedCount,
        isAvailable: isAvailable ?? this.isAvailable,
        clinicName: clinicName,
        serviceIds: serviceIds,
      );

  factory Doctor.fromJson(Map<String, dynamic> json) => Doctor(
        id: json['id'] as String,
        clinicId: json['clinic_id'] as String,
        userId: json['user_id'] as String,
        doctorCode: json['doctor_code'] as String? ?? '',
        fullName: json['full_name'] as String? ?? '',
        qualification: json['qualification'] as String? ?? '',
        specialization: json['specialization'] as String? ?? '',
        experienceYears: (json['experience_years'] as num?)?.toInt() ?? 0,
        consultationFee: (json['consultation_fee'] as num?)?.toDouble() ?? 500,
        bio: json['bio'] as String? ?? '',
        photoUrl: json['photo_url'] as String?,
        ratingAvg: (json['rating_avg'] as num?)?.toDouble() ?? 4.8,
        reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
        patientsTreatedCount: (json['patients_treated_count'] as num?)?.toInt() ?? 0,
        isAvailable: json['is_available'] as bool? ?? true,
      );

  @override
  List<Object?> get props => [id, doctorCode, fullName, isAvailable];
}

class DentalService extends Equatable {
  final String id;
  final String clinicId;
  final String name;
  final String slug;
  final String category;
  final String description;
  final double price;
  final int durationMinutes;
  final double taxRate;
  final bool isActive;
  final List<String> assignedDoctorIds;

  const DentalService({
    required this.id,
    required this.clinicId,
    required this.name,
    required this.slug,
    required this.category,
    required this.description,
    required this.price,
    required this.durationMinutes,
    this.taxRate = 0,
    this.isActive = true,
    this.assignedDoctorIds = const [],
  });

  DentalService copyWith({
    String? name,
    String? description,
    double? price,
    int? durationMinutes,
    bool? isActive,
    List<String>? assignedDoctorIds,
  }) =>
      DentalService(
        id: id,
        clinicId: clinicId,
        name: name ?? this.name,
        slug: slug,
        category: category,
        description: description ?? this.description,
        price: price ?? this.price,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        taxRate: taxRate,
        isActive: isActive ?? this.isActive,
        assignedDoctorIds: assignedDoctorIds ?? this.assignedDoctorIds,
      );

  factory DentalService.fromJson(Map<String, dynamic> json) => DentalService(
        id: json['id'] as String,
        clinicId: json['clinic_id'] as String,
        name: json['name'] as String,
        slug: json['slug'] as String? ?? '',
        category: json['category'] as String? ?? 'general',
        description: json['description'] as String? ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 30,
        taxRate: (json['tax_rate'] as num?)?.toDouble() ?? 0,
        isActive: json['is_active'] as bool? ?? true,
      );

  @override
  List<Object?> get props => [id, name, price, durationMinutes, isActive];
}

class DoctorSchedule extends Equatable {
  final String id;
  final String doctorId;
  final int dayOfWeek; // 0 = Sun .. 6 = Sat
  final String startTime; // "09:00"
  final String endTime; // "18:00"
  final int slotDurationMinutes;
  final String? breakStartTime;
  final String? breakEndTime;
  final bool isAvailable;

  const DoctorSchedule({
    required this.id,
    required this.doctorId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.slotDurationMinutes = 30,
    this.breakStartTime,
    this.breakEndTime,
    this.isAvailable = true,
  });

  DoctorSchedule copyWith({
    String? startTime,
    String? endTime,
    bool? isAvailable,
  }) =>
      DoctorSchedule(
        id: id,
        doctorId: doctorId,
        dayOfWeek: dayOfWeek,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        slotDurationMinutes: slotDurationMinutes,
        breakStartTime: breakStartTime,
        breakEndTime: breakEndTime,
        isAvailable: isAvailable ?? this.isAvailable,
      );

  factory DoctorSchedule.fromJson(Map<String, dynamic> json) => DoctorSchedule(
        id: json['id'] as String,
        doctorId: json['doctor_id'] as String,
        dayOfWeek: (json['day_of_week'] as num).toInt(),
        startTime: (json['start_time'] as String).substring(0, 5),
        endTime: (json['end_time'] as String).substring(0, 5),
        slotDurationMinutes: (json['slot_duration_minutes'] as num?)?.toInt() ?? 30,
        breakStartTime: (json['break_start_time'] as String?)?.substring(0, 5),
        breakEndTime: (json['break_end_time'] as String?)?.substring(0, 5),
        isAvailable: json['is_available'] as bool? ?? true,
      );

  @override
  List<Object?> get props => [id, doctorId, dayOfWeek, startTime, endTime, isAvailable];
}

class DocumentRecord extends Equatable {
  final String id;
  final String patientId;
  final String fileName;
  final String documentType;
  final String mimeType;
  final int sizeBytes;
  final String storagePath;
  final DateTime createdAt;

  const DocumentRecord({
    required this.id,
    required this.patientId,
    required this.fileName,
    required this.documentType,
    required this.mimeType,
    required this.sizeBytes,
    required this.storagePath,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [id, patientId, fileName, createdAt];
}
