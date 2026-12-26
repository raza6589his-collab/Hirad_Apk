import '../utils/jalali.dart';
import '../utils/validation.dart';
import '../utils/anatomy_geometry.dart';
import '../anatomy/catalog.dart';

/// Athlete, Payment, and Attendance models for Hirad Fitness Club.
/// Strongly typed, null-safe, with JSON serialization.

class PaymentRecord {
  final String id;
  final String date; // Jalali date (e.g. 1403/07/06)
  final int amount; // in Tomans
  final String type; // 'payment' or 'charge'
  final String title;
  final String? note;

  const PaymentRecord({
    required this.id,
    required this.date,
    required this.amount,
    required this.type,
    required this.title,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'amount': amount,
        'type': type,
        'title': title,
        'note': note,
      };

  factory PaymentRecord.fromJson(Map<String, dynamic> json) => PaymentRecord(
        id: json['id'] as String,
        date: json['date'] as String,
        amount: (json['amount'] as num).toInt(),
        type: (json['type'] as String?) ?? 'payment',
        title: (json['title'] as String?) ?? 'واریز شهریه',
        note: json['note'] as String?,
      );
}

class AttendanceRecord {
  final String id;
  final String date; // Jalali date (e.g. 1403/08/12)
  final String time; // HH:mm
  final int sessionNumber;
  final String? note;

  const AttendanceRecord({
    required this.id,
    required this.date,
    required this.time,
    required this.sessionNumber,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'time': time,
        'sessionNumber': sessionNumber,
        'note': note,
      };

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) => AttendanceRecord(
        id: json['id'] as String,
        date: json['date'] as String,
        time: (json['time'] as String?) ?? '18:00',
        sessionNumber: (json['sessionNumber'] as num?)?.toInt() ?? 1,
        note: json['note'] as String?,
      );
}

class Athlete {
  static const List<String> trainingCategories = [
    'بدنسازی عمومی',
    'فیتنس و تناسب اندام',
    'برنامه اختصاصی مربی',
    'کاهش وزن و چربی‌سوزی',
    'پاورلیفتینگ و تمرینات قدرتی',
    'آمادگی مسابقات فیزیک / بادی‌بیلدینگ',
  ];

  final String id;
  final String firstName;
  final String lastName;
  final String? photoPath;
  final String mobileNumber;
  final String nationalCode;
  final String birthDateJalali;
  final String registrationDateJalali;
  final String trainingCategory;
  final int monthlyFee;
  final int tuitionPaid;
  final int? tuitionUnpaid;
  final List<PaymentRecord> payments;
  final List<AttendanceRecord> attendances;
  final DateTime lastUpdated;
  final String? notes;

  // Membership & Expiry Tracking Fields
  final String membershipType; // 'monthly' or 'sessions'
  final int membershipDurationDays; // Default 30 days
  final int sessionPackageLimit; // Default 12 sessions
  final String? lastRenewalDateJalali; // Explicit renewal date or null

  // Session-based Tuition Calculation Fields
  final String feeModel; // 'package_12', 'per_session', 'monthly'
  final int perSessionRate; // Cost per session in Tomans (default 150000)

  // Body Type & 360 Anatomy Muscle Assessments
  final String? bodyType; // 'ectomorph', 'mesomorph', 'endomorph', 'balanced'
  final Map<String, String> muscleAssessments; // muscleId -> 'weak' | 'injured' | 'strong' | 'needs_volume'
  final String? bodyAssessmentNote;
  final BodyProfileConfig? bodyProfile;

  const Athlete({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.photoPath,
    required this.mobileNumber,
    required this.nationalCode,
    required this.birthDateJalali,
    required this.registrationDateJalali,
    required this.trainingCategory,
    this.monthlyFee = 2000000,
    required this.tuitionPaid,
    this.tuitionUnpaid,
    this.payments = const [],
    this.attendances = const [],
    required this.lastUpdated,
    this.notes,
    this.membershipType = 'monthly',
    this.membershipDurationDays = 30,
    this.sessionPackageLimit = 12,
    this.lastRenewalDateJalali,
    this.feeModel = 'package_12',
    this.perSessionRate = 150000,
    this.bodyType,
    this.muscleAssessments = const {},
    this.bodyAssessmentNote,
    this.bodyProfile,
  });

  String get fullName => '$firstName $lastName';

  bool get hasDebt => (tuitionUnpaid ?? 0) > 0;

  /// True when the athlete owes tuition, membership period/sessions expired, or due date is near
  bool get needsTuitionPayment => hasDebt || isExpired || isExpiringSoon;

  /// Persian display title for selected body type (somatotype)
  String get bodyTypeTitle => BodyTypeCatalog.titleOf(bodyType);

  /// True if body type, any muscle assessment, or body note is recorded
  bool get hasBodyAssessment =>
      (bodyType != null && bodyType!.trim().isNotEmpty) ||
      muscleAssessments.isNotEmpty ||
      (bodyAssessmentNote != null && bodyAssessmentNote!.trim().isNotEmpty);

  /// Groups marked muscle Persian names by assessment status ('injured', 'weak', 'needs_volume', 'strong')
  Map<String, List<String>> get groupedMuscleTitlesByStatus {
    final grouped = <String, List<String>>{
      MuscleStatusCatalog.injured: [],
      MuscleStatusCatalog.weak: [],
      MuscleStatusCatalog.needsVolume: [],
      MuscleStatusCatalog.strong: [],
    };
    muscleAssessments.forEach((muscleId, status) {
      if (grouped.containsKey(status)) {
        grouped[status]!.add(AnatomyMuscles.nameOf(muscleId));
      }
    });
    return grouped;
  }

  /// Effective starting date of current period (last renewal or registration)
  String get effectiveRenewalDateJalali {
    if (lastRenewalDateJalali != null && lastRenewalDateJalali!.trim().isNotEmpty) {
      return lastRenewalDateJalali!;
    }
    if (payments.isNotEmpty) {
      final sortedPayments = List<PaymentRecord>.from(payments)
        ..sort((a, b) => b.date.compareTo(a.date));
      return sortedPayments.first.date;
    }
    return registrationDateJalali;
  }

  /// Calculated expiration date (Jalali YYYY/MM/DD)
  String get expirationDateJalali {
    return JalaliUtils.addDaysToJalali(effectiveRenewalDateJalali, membershipDurationDays);
  }

  /// Number of days remaining until expiration (negative means expired)
  int get daysRemaining {
    return JalaliUtils.daysUntilJalali(expirationDateJalali) ?? 0;
  }

  /// Attendances in current billing cycle (on or after effectiveRenewalDateJalali)
  List<AttendanceRecord> get currentPeriodAttendances {
    final renewal = effectiveRenewalDateJalali;
    return attendances.where((a) => a.date.compareTo(renewal) >= 0).toList();
  }

  /// Number of sessions attended in the current billing cycle
  int get currentPeriodSessionsCount => currentPeriodAttendances.length;

  /// Calculated tuition due based on attendance & fee model
  int get calculatedTuitionDue {
    if (feeModel == 'per_session') {
      return currentPeriodSessionsCount * perSessionRate;
    }
    return monthlyFee;
  }

  /// Human-friendly title for the fee model
  String get feeModelTitle {
    switch (feeModel) {
      case 'per_session':
        return 'جلسه‌ای متغیر (${ValidationUtils.formatCurrencyToman(perSessionRate)} / جلسه)';
      case 'monthly':
        return 'ماهانه ۳۰ روزه (${ValidationUtils.formatCurrencyToman(monthlyFee)})';
      case 'package_12':
      default:
        return 'بسته ${ValidationUtils.toPersianDigits(sessionPackageLimit)} جلسه‌ای (${ValidationUtils.formatCurrencyToman(monthlyFee)})';
    }
  }

  /// Whether the session limit has been reached for package model
  bool get isSessionLimitReached {
    if (feeModel == 'package_12' || membershipType == 'sessions') {
      return currentPeriodSessionsCount >= sessionPackageLimit;
    }
    return isExpired;
  }

  /// Whether the membership is completely expired
  bool get isExpired {
    if (feeModel == 'package_12' || membershipType == 'sessions') {
      return currentPeriodSessionsCount >= sessionPackageLimit || daysRemaining < 0;
    }
    return daysRemaining < 0;
  }

  /// Whether the membership is expiring soon (within 3 days or 2 sessions left)
  bool get isExpiringSoon {
    if (isExpired) return false;
    if (feeModel == 'package_12' || membershipType == 'sessions') {
      return currentPeriodSessionsCount >= (sessionPackageLimit - 2) || daysRemaining <= 3;
    }
    return daysRemaining <= 3;
  }

  /// Persian human badge label for expiry and session status
  String get expiryStatusBadgeText {
    if (isExpired) {
      if (feeModel == 'package_12' && currentPeriodSessionsCount >= sessionPackageLimit) {
        return 'تکمیل سقف ${ValidationUtils.toPersianDigits(sessionPackageLimit)} جلسه';
      }
      final passed = daysRemaining.abs();
      if (passed == 0) return 'امروز پایان یافت';
      return '${ValidationUtils.toPersianDigits(passed)} روز گذشته از سررسید';
    }
    if (feeModel == 'package_12') {
      final remSessions = sessionPackageLimit - currentPeriodSessionsCount;
      if (remSessions <= 2) {
        return '${ValidationUtils.toPersianDigits(remSessions)} جلسه تا تکمیل دوره';
      }
    }
    if (daysRemaining == 0) return 'امروز پایان دوره';
    if (isExpiringSoon) {
      return '${ValidationUtils.toPersianDigits(daysRemaining)} روز تا سررسید';
    }
    return '${ValidationUtils.toPersianDigits(daysRemaining)} روز تا سررسید';
  }

  /// Generates polite, pre-formatted Persian reminder message for WhatsApp or SMS
  String generateRenewalReminderMessage({String? customNote, String? cardNumber}) {
    final expDate = JalaliUtils.formatJalaliPretty(expirationDateJalali);
    final feeStr = ValidationUtils.formatCurrencyToman(calculatedTuitionDue > 0 ? calculatedTuitionDue : monthlyFee);
    final debtStr = hasDebt ? ValidationUtils.formatCurrencyToman(tuitionUnpaid!) : 'تسویه کامل';

    final buffer = StringBuffer();
    buffer.writeln('سلام $fullName عزیز 🏋️‍♂️');
    buffer.writeln('');
    buffer.writeln('امیدواریم تمرینات پرانرژی و موفقی را در باشگاه هیراد سپری کرده باشید.');
    if (isExpired) {
      if (feeModel == 'package_12' && currentPeriodSessionsCount >= sessionPackageLimit) {
        buffer.writeln('⚠️ به استحضار می‌رساند سقف بسته ${ValidationUtils.toPersianDigits(sessionPackageLimit)} جلسه‌ای شما با ثبت جلسه ${ValidationUtils.toPersianDigits(currentPeriodSessionsCount)}ام تکمیل شده است.');
      } else {
        buffer.writeln('⚠️ به استحضار می‌رساند دوره تمرینی شما در تاریخ $expDate به پایان رسیده است.');
      }
    } else if (daysRemaining == 0) {
      buffer.writeln('⏱️ به استحضار می‌رساند امروز ($expDate) آخرین روز از دوره تمرینی شماست.');
    } else {
      buffer.writeln('⏱️ به استحضار می‌رساند دوره تمرینی شما در تاریخ $expDate (${ValidationUtils.toPersianDigits(daysRemaining)} روز آینده) به پایان می‌رسد.');
    }
    buffer.writeln('');
    buffer.writeln('📋 گزارش حضور و مشخصات شهریه:');
    buffer.writeln('▫️ رشته تمرینی: $trainingCategory');
    buffer.writeln('▫️ مدل محاسبه: $feeModelTitle');
    buffer.writeln('▫️ جلسات استفاده‌شده در این دوره: ${ValidationUtils.toPersianDigits(currentPeriodSessionsCount)} جلسه');
    if (feeModel == 'per_session') {
      buffer.writeln('▫️ محاسبه شهریه: ${ValidationUtils.toPersianDigits(currentPeriodSessionsCount)} جلسه × ${ValidationUtils.formatCurrencyToman(perSessionRate)} = $feeStr');
    } else {
      buffer.writeln('▫️ شهریه دوره: $feeStr');
    }
    if (hasDebt) {
      buffer.writeln('▫️ مانده بدهی قبلی: $debtStr');
    }
    if (cardNumber != null && cardNumber.trim().isNotEmpty) {
      buffer.writeln('▫️ شماره کارت جهت واریز: $cardNumber');
    }
    if (customNote != null && customNote.trim().isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('📌 یادداشت مربی: $customNote');
    }
    buffer.writeln('');
    buffer.writeln('جهت تمدید عضویت و هماهنگی برنامه تمرینی در خدمت شما هستیم.');
    buffer.writeln('');
    buffer.writeln('با احترام');
    buffer.writeln('باشگاه بدنسازی هیراد');
    buffer.writeln('مربی: عبداللهی');

    return buffer.toString();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'firstName': firstName,
        'lastName': lastName,
        'photoPath': photoPath,
        'mobileNumber': mobileNumber,
        'nationalCode': nationalCode,
        'birthDateJalali': birthDateJalali,
        'registrationDateJalali': registrationDateJalali,
        'trainingCategory': trainingCategory,
        'monthlyFee': monthlyFee,
        'tuitionPaid': tuitionPaid,
        'tuitionUnpaid': tuitionUnpaid,
        'payments': payments.map((p) => p.toJson()).toList(),
        'attendances': attendances.map((a) => a.toJson()).toList(),
        'lastUpdated': lastUpdated.toIso8601String(),
        'notes': notes,
        'membershipType': membershipType,
        'membershipDurationDays': membershipDurationDays,
        'sessionPackageLimit': sessionPackageLimit,
        'lastRenewalDateJalali': lastRenewalDateJalali,
        'feeModel': feeModel,
        'perSessionRate': perSessionRate,
        'bodyType': bodyType,
        'muscleAssessments': muscleAssessments,
        'bodyAssessmentNote': bodyAssessmentNote,
        if (bodyProfile != null) 'bodyProfile': bodyProfile!.toJson(),
      };

  factory Athlete.fromJson(Map<String, dynamic> json) {
    final paid = (json['tuitionPaid'] as num?)?.toInt() ?? 0;
    final unpaid = (json['tuitionUnpaid'] as num?)?.toInt();
    final mFee = (json['monthlyFee'] as num?)?.toInt() ?? (paid + (unpaid ?? 0));

    final rawPayments = json['payments'] as List<dynamic>?;
    final paymentsList = rawPayments != null
        ? rawPayments.map((p) => PaymentRecord.fromJson(p as Map<String, dynamic>)).toList()
        : (paid > 0
            ? [
                PaymentRecord(
                  id: 'init-${json['id']}',
                  date: (json['registrationDateJalali'] as String?) ?? '1403/01/01',
                  amount: paid,
                  type: 'payment',
                  title: 'پرداخت اولیه هنگام ثبت‌نام',
                )
              ]
            : <PaymentRecord>[]);

    final rawAttendances = json['attendances'] as List<dynamic>?;
    final attendancesList = rawAttendances != null
        ? rawAttendances.map((a) => AttendanceRecord.fromJson(a as Map<String, dynamic>)).toList()
        : <AttendanceRecord>[];

    final rawMuscles = json['muscleAssessments'];
    final musclesMap = <String, String>{};
    if (rawMuscles is Map) {
      rawMuscles.forEach((k, v) {
        if (k is String && v is String) {
          musclesMap[k] = v;
        }
      });
    }

    return Athlete(
      id: json['id'] as String,
      firstName: json['firstName'] as String,
      lastName: json['lastName'] as String,
      photoPath: json['photoPath'] as String?,
      mobileNumber: json['mobileNumber'] as String,
      nationalCode: json['nationalCode'] as String,
      birthDateJalali: json['birthDateJalali'] as String,
      registrationDateJalali: json['registrationDateJalali'] as String,
      trainingCategory: (json['trainingCategory'] as String?) ?? 'بدنسازی عمومی',
      monthlyFee: mFee > 0 ? mFee : 2000000,
      tuitionPaid: paid,
      tuitionUnpaid: unpaid ?? (mFee > paid ? mFee - paid : 0),
      payments: paymentsList,
      attendances: attendancesList,
      lastUpdated: DateTime.tryParse(json['lastUpdated'] as String? ?? '') ?? DateTime.now(),
      notes: json['notes'] as String?,
      membershipType: (json['membershipType'] as String?) ?? 'monthly',
      membershipDurationDays: (json['membershipDurationDays'] as num?)?.toInt() ?? 30,
      sessionPackageLimit: (json['sessionPackageLimit'] as num?)?.toInt() ?? 12,
      lastRenewalDateJalali: json['lastRenewalDateJalali'] as String?,
      feeModel: (json['feeModel'] as String?) ?? 'package_12',
      perSessionRate: (json['perSessionRate'] as num?)?.toInt() ?? 150000,
      bodyType: json['bodyType'] as String?,
      muscleAssessments: musclesMap,
      bodyAssessmentNote: json['bodyAssessmentNote'] as String?,
      bodyProfile: json['bodyProfile'] is Map<String, dynamic>
          ? BodyProfileConfig.fromJson(json['bodyProfile'] as Map<String, dynamic>)
          : null,
    );
  }

  Athlete copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? photoPath,
    String? mobileNumber,
    String? nationalCode,
    String? birthDateJalali,
    String? registrationDateJalali,
    String? trainingCategory,
    int? monthlyFee,
    int? tuitionPaid,
    int? tuitionUnpaid,
    List<PaymentRecord>? payments,
    List<AttendanceRecord>? attendances,
    DateTime? lastUpdated,
    String? notes,
    String? membershipType,
    int? membershipDurationDays,
    int? sessionPackageLimit,
    String? lastRenewalDateJalali,
    String? feeModel,
    int? perSessionRate,
    String? bodyType,
    bool clearBodyType = false,
    Map<String, String>? muscleAssessments,
    String? bodyAssessmentNote,
    bool clearBodyAssessmentNote = false,
    BodyProfileConfig? bodyProfile,
    bool clearBodyProfile = false,
  }) {
    return Athlete(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      photoPath: photoPath ?? this.photoPath,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      nationalCode: nationalCode ?? this.nationalCode,
      birthDateJalali: birthDateJalali ?? this.birthDateJalali,
      registrationDateJalali: registrationDateJalali ?? this.registrationDateJalali,
      trainingCategory: trainingCategory ?? this.trainingCategory,
      monthlyFee: monthlyFee ?? this.monthlyFee,
      tuitionPaid: tuitionPaid ?? this.tuitionPaid,
      tuitionUnpaid: tuitionUnpaid ?? this.tuitionUnpaid,
      payments: payments ?? this.payments,
      attendances: attendances ?? this.attendances,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      notes: notes ?? this.notes,
      membershipType: membershipType ?? this.membershipType,
      membershipDurationDays: membershipDurationDays ?? this.membershipDurationDays,
      sessionPackageLimit: sessionPackageLimit ?? this.sessionPackageLimit,
      lastRenewalDateJalali: lastRenewalDateJalali ?? this.lastRenewalDateJalali,
      feeModel: feeModel ?? this.feeModel,
      perSessionRate: perSessionRate ?? this.perSessionRate,
      bodyType: clearBodyType ? null : (bodyType ?? this.bodyType),
      muscleAssessments: muscleAssessments ?? this.muscleAssessments,
      bodyAssessmentNote: clearBodyAssessmentNote ? null : (bodyAssessmentNote ?? this.bodyAssessmentNote),
      bodyProfile: clearBodyProfile ? null : (bodyProfile ?? this.bodyProfile),
    );
  }
}
