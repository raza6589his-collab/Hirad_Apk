import 'dart:convert';
import '../models/athlete.dart';
import 'jalali.dart';

/// Backup Data Container
class BackupData {
  final String app;
  final String version;
  final String exportDateJalali;
  final String exportDateIso;
  final String clubName;
  final String coachName;
  final int totalAthletes;
  final int totalPayments;
  final int totalAttendances;
  final List<Athlete> athletes;

  const BackupData({
    required this.app,
    required this.version,
    required this.exportDateJalali,
    required this.exportDateIso,
    required this.clubName,
    required this.coachName,
    required this.totalAthletes,
    required this.totalPayments,
    required this.totalAttendances,
    required this.athletes,
  });

  Map<String, dynamic> toJson() => {
        'app': app,
        'version': version,
        'exportDateJalali': exportDateJalali,
        'exportDateIso': exportDateIso,
        'clubName': clubName,
        'coachName': coachName,
        'totalAthletes': totalAthletes,
        'totalPayments': totalPayments,
        'totalAttendances': totalAttendances,
        'athletes': athletes.map((a) => a.toJson()).toList(),
      };

  factory BackupData.fromJson(Map<String, dynamic> json) {
    final rawAthletes = json['athletes'] as List<dynamic>? ?? [];
    final athletesList = <Athlete>[];
    for (final item in rawAthletes) {
      if (item is Map<String, dynamic>) {
        athletesList.add(Athlete.fromJson(item));
      }
    }

    final totalPayments = athletesList.fold<int>(
      0,
      (sum, a) => sum + a.payments.length,
    );
    final totalAttendances = athletesList.fold<int>(
      0,
      (sum, a) => sum + a.attendances.length,
    );

    return BackupData(
      app: (json['app'] as String?) ?? 'Hirad Fitness Club',
      version: (json['version'] as String?) ?? '1.4.0',
      exportDateJalali: (json['exportDateJalali'] as String?) ?? '',
      exportDateIso: (json['exportDateIso'] as String?) ?? '',
      clubName: (json['clubName'] as String?) ?? 'باشگاه بدنسازی هیراد',
      coachName: (json['coachName'] as String?) ?? 'عبداللهی',
      totalAthletes: (json['totalAthletes'] as num?)?.toInt() ?? athletesList.length,
      totalPayments: (json['totalPayments'] as num?)?.toInt() ?? totalPayments,
      totalAttendances: (json['totalAttendances'] as num?)?.toInt() ?? totalAttendances,
      athletes: athletesList,
    );
  }
}

/// Result of backup JSON validation
class BackupValidationResult {
  final bool isValid;
  final String? error;
  final BackupData? data;

  const BackupValidationResult({
    required this.isValid,
    this.error,
    this.data,
  });
}

/// Result of restore operation
class RestoreResult {
  final bool success;
  final int count;
  final String message;

  const RestoreResult({
    required this.success,
    required this.count,
    required this.message,
  });
}

/// Core algorithms for backup generation, validation, and smart merging.
class BackupUtils {
  /// Generates structured BackupData object
  static BackupData generateBackupData(List<Athlete> athletes) {
    final today = JalaliUtils.getTodayJalali();
    final totalPayments = athletes.fold<int>(0, (sum, a) => sum + a.payments.length);
    final totalAttendances = athletes.fold<int>(0, (sum, a) => sum + a.attendances.length);

    return BackupData(
      app: 'Hirad Fitness Club Athlete Management',
      version: '1.4.0',
      exportDateJalali: today.formatted,
      exportDateIso: DateTime.now().toIso8601String(),
      clubName: 'باشگاه بدنسازی هیراد',
      coachName: 'عبداللهی',
      totalAthletes: athletes.length,
      totalPayments: totalPayments,
      totalAttendances: totalAttendances,
      athletes: athletes,
    );
  }

  /// Generates formatted JSON string ready for clipboard or file export
  static String generateBackupJson(List<Athlete> athletes) {
    final data = generateBackupData(athletes);
    return const JsonEncoder.withIndent('  ').convert(data.toJson());
  }

  /// Validates raw JSON string and checks if it conforms to Hirad Backup standard
  static BackupValidationResult validateBackupJson(String rawJson) {
    if (rawJson.trim().isEmpty) {
      return const BackupValidationResult(
        isValid: false,
        error: 'متن پشتیبان خالی است. لطفاً کد پشتیبان معتبر وارد کنید.',
      );
    }

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return const BackupValidationResult(
          isValid: false,
          error: 'فرمت داده نامعتبر است (شیء JSON نیست).',
        );
      }

      final rawAthletes = decoded['athletes'];
      if (rawAthletes is! List) {
        return const BackupValidationResult(
          isValid: false,
          error: 'فایل پشتیبان فاقد لیست ورزشکاران است.',
        );
      }

      final backupData = BackupData.fromJson(decoded);
      if (rawAthletes.isNotEmpty && backupData.athletes.isEmpty) {
        return const BackupValidationResult(
          isValid: false,
          error: 'اطلاعات ورزشکاران درون فایل پشتیبان معتبر نیستند.',
        );
      }

      return BackupValidationResult(
        isValid: true,
        data: backupData,
      );
    } catch (e) {
      return BackupValidationResult(
        isValid: false,
        error: 'خطا در خواندن فایل پشتیبان (فرمت JSON نامعتبر است).',
      );
    }
  }

  /// Smart Merge algorithm:
  /// Combines current roster and incoming backup athletes.
  /// Deduplicates by athlete ID or nationalCode.
  /// Merges payments and attendances without duplicate IDs.
  static List<Athlete> mergeAthletes(
    List<Athlete> currentList,
    List<Athlete> incomingAthletes,
  ) {
    final map = <String, Athlete>{};

    for (final a in currentList) {
      map[a.id] = a;
    }

    for (final incoming in incomingAthletes) {
      final existingKey = map.keys.firstWhere(
        (k) =>
            k == incoming.id ||
            (incoming.nationalCode.isNotEmpty &&
                map[k]!.nationalCode.isNotEmpty &&
                map[k]!.nationalCode == incoming.nationalCode),
        orElse: () => '',
      );

      if (existingKey.isNotEmpty) {
        final existing = map[existingKey]!;

        // Merge payments without duplicate IDs
        final mergedPayments = List<PaymentRecord>.from(existing.payments);
        for (final p in incoming.payments) {
          if (!mergedPayments.any((mp) => mp.id == p.id)) {
            mergedPayments.add(p);
          }
        }

        // Merge attendances without duplicate IDs
        final mergedAttendances = List<AttendanceRecord>.from(existing.attendances);
        for (final att in incoming.attendances) {
          if (!mergedAttendances.any((ma) => ma.id == att.id)) {
            mergedAttendances.add(att);
          }
        }

        final mergedMuscles = <String, String>{
          ...existing.muscleAssessments,
          ...incoming.muscleAssessments,
        };

        map[existingKey] = incoming.copyWith(
          id: existing.id,
          payments: mergedPayments,
          attendances: mergedAttendances,
          bodyType: incoming.bodyType ?? existing.bodyType,
          muscleAssessments: mergedMuscles,
          bodyAssessmentNote: incoming.bodyAssessmentNote ?? existing.bodyAssessmentNote,
          lastUpdated: DateTime.now(),
        );
      } else {
        map[incoming.id] = incoming;
      }
    }

    return map.values.toList();
  }
}
