import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/athlete.dart';
import '../utils/backup_utils.dart';

export '../utils/backup_utils.dart';

/// Athlete Repository for offline-first persistence with Auto-Backup & Restore capabilities.
class AthleteRepository {
  static const String _storageKey = 'hirad_fitness_athletes_v2';
  static const String _autoBackupKey = 'hirad_auto_backup_athletes_v2';
  static const String _autoBackupDateKey = 'hirad_auto_backup_date';

  Future<List<Athlete>> getAthletes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) {
        await saveAll([]);
        return [];
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) => Athlete.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAll(List<Athlete> athletes) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = athletes.map((a) => a.toJson()).toList();
    final raw = jsonEncode(jsonList);
    await prefs.setString(_storageKey, raw);

    // Keep an independent auto-backup copy whenever athletes list is populated
    if (athletes.isNotEmpty) {
      await prefs.setString(_autoBackupKey, raw);
      await prefs.setString(_autoBackupDateKey, DateTime.now().toIso8601String());
    }
  }

  Future<void> addAthlete(Athlete athlete) async {
    final list = await getAthletes();
    list.insert(0, athlete);
    await saveAll(list);
  }

  Future<void> updateAthlete(Athlete athlete) async {
    final list = await getAthletes();
    final index = list.indexWhere((a) => a.id == athlete.id);
    if (index != -1) {
      list[index] = athlete;
      await saveAll(list);
    }
  }

  Future<void> deleteAthlete(String id) async {
    final list = await getAthletes();
    list.removeWhere((a) => a.id == id);
    await saveAll(list);
  }

  Future<List<Athlete>> clearAll() async {
    await saveAll([]);
    return [];
  }

  // ==========================================
  // BACKUP & RESTORE METHODS
  // ==========================================

  BackupData generateBackupData(List<Athlete> athletes) =>
      BackupUtils.generateBackupData(athletes);

  String generateBackupJson(List<Athlete> athletes) =>
      BackupUtils.generateBackupJson(athletes);

  BackupValidationResult validateBackupJson(String rawJson) =>
      BackupUtils.validateBackupJson(rawJson);

  Future<RestoreResult> restoreBackup(String rawJson, {required bool mergeMode}) async {
    final val = validateBackupJson(rawJson);
    if (!val.isValid || val.data == null) {
      return RestoreResult(
        success: false,
        count: 0,
        message: val.error ?? 'خطا در اعتبارسنجی فایل پشتیبان',
      );
    }

    final incomingAthletes = val.data!.athletes;
    List<Athlete> finalAthletes;

    if (!mergeMode) {
      finalAthletes = incomingAthletes;
    } else {
      final currentList = await getAthletes();
      finalAthletes = BackupUtils.mergeAthletes(currentList, incomingAthletes);
    }

    await saveAll(finalAthletes);
    return RestoreResult(
      success: true,
      count: finalAthletes.length,
      message: mergeMode
          ? 'تعداد ${finalAthletes.length} ورزشکار با موفقیت ادغام و بروزرسانی شدند.'
          : 'تعداد ${finalAthletes.length} ورزشکار با موفقیت بازیابی و جایگزین شدند.',
    );
  }

  /// Checks if an auto-backup exists when the active roster is empty
  Future<List<Athlete>?> checkAutoBackup() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentRaw = prefs.getString(_storageKey);
      if (currentRaw != null && currentRaw.isNotEmpty) {
        final currentDecoded = jsonDecode(currentRaw) as List<dynamic>;
        if (currentDecoded.isNotEmpty) {
          return null; // Active roster has data, no auto-restore prompt needed
        }
      }

      final backupRaw = prefs.getString(_autoBackupKey);
      if (backupRaw == null || backupRaw.isEmpty) return null;

      final decoded = jsonDecode(backupRaw) as List<dynamic>;
      final athletes = decoded
          .whereType<Map<String, dynamic>>()
          .map((e) => Athlete.fromJson(e))
          .toList();

      return athletes.isNotEmpty ? athletes : null;
    } catch (_) {
      return null;
    }
  }

  /// Restores active roster directly from auto-backup copy
  Future<int> restoreFromAutoBackup() async {
    final backup = await checkAutoBackup();
    if (backup != null && backup.isNotEmpty) {
      await saveAll(backup);
      return backup.length;
    }
    return 0;
  }
}
