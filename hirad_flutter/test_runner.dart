import 'dart:convert';
import 'lib/utils/validation.dart';
import 'lib/utils/jalali.dart';
import 'lib/utils/anatomy_geometry.dart';
import 'lib/anatomy/catalog.dart';
import 'lib/models/athlete.dart';
import 'lib/utils/backup_utils.dart';

void main() async {
  print('======================================================');
  print('🏃 RUNNING HIRAD FLUTTER CORE ALGORITHM TESTS');
  print('======================================================');

  var passed = 0;
  var failed = 0;

  Future<void> test(String name, dynamic Function() body) async {
    try {
      final res = body();
      if (res is Future) {
        await res;
      }
      print('  ✅ PASS: $name');
      passed++;
    } catch (e, st) {
      print('  ❌ FAIL: $name\n     Error: $e\n$st');
      failed++;
    }
  }

  // Group 1: Iranian National Code Checksum Tests
  print('\n[1] Iranian National Code Checksum Validation:');
  await test('Valid reference National Codes pass official checksum', () {
    final validCodes = [
      '0012345679',
      '0081234562',
      '0451234561',
      '0067891233',
      '0321234561',
      '0023456787',
    ];

    for (final code in validCodes) {
      final res = ValidationUtils.validateNationalId(code);
      if (!res.isValid) {
        throw Exception('Code $code failed: ${res.error}');
      }
    }
  });

  await test('Persian numerals converted and validated correctly', () {
    final res = ValidationUtils.validateNationalId('۰۰۱۲۳۴۵۶۷۹');
    if (!res.isValid) {
      throw Exception('Persian numerals validation failed: ${res.error}');
    }
  });

  await test('Identical digits (e.g. 1111111111) are rejected', () {
    final invalidCodes = [
      '0000000000',
      '1111111111',
      '2222222222',
      '9999999999',
    ];
    for (final code in invalidCodes) {
      final res = ValidationUtils.validateNationalId(code);
      if (res.isValid) {
        throw Exception('Identical code $code was unexpectedly accepted');
      }
    }
  });

  await test('Incorrect checksum digits are rejected', () {
    final invalidChecksums = [
      '0012345678', // Correct check digit is 9
      '0081234569', // Correct check digit is 2
      '1234567890',
    ];
    for (final code in invalidChecksums) {
      final res = ValidationUtils.validateNationalId(code);
      if (res.isValid) {
        throw Exception('Invalid checksum code $code was accepted');
      }
    }
  });

  await test('Invalid lengths are rejected', () {
    assert(!ValidationUtils.validateNationalId('123456789').isValid);
    assert(!ValidationUtils.validateNationalId('12345678901').isValid);
    assert(!ValidationUtils.validateNationalId('').isValid);
  });

  // Group 2: Mobile Number Tests
  print('\n[2] Iranian Mobile Number Validation:');
  await test('Valid 09 mobile numbers pass', () {
    assert(ValidationUtils.validateMobileNumber('09121234567').isValid);
    assert(ValidationUtils.validateMobileNumber('۰۹۱۹۸۷۶۵۴۳۲').isValid);
  });

  await test('Invalid mobile numbers fail', () {
    assert(!ValidationUtils.validateMobileNumber('08121234567').isValid);
    assert(!ValidationUtils.validateMobileNumber('0912').isValid);
  });

  // Group 3: Jalali Calendar Tests
  print('\n[3] Jalali Calendar Engine Tests:');
  await test('Gregorian to Jalali known reference dates (Nowruz 1403)', () {
    final nowruz1403 = JalaliUtils.gregorianToJalali(2024, 3, 20);
    assert(nowruz1403.year == 1403);
    assert(nowruz1403.month == 1);
    assert(nowruz1403.day == 1);
  });

  await test('Jalali round-trip astronomical accuracy', () {
    final greg = JalaliUtils.jalaliToGregorian(1378, 3, 14);
    assert(greg.year == 1999);
    assert(greg.month == 6);
    assert(greg.day == 4);

    final roundTrip = JalaliUtils.gregorianToJalali(greg.year, greg.month, greg.day);
    assert(roundTrip.year == 1378);
    assert(roundTrip.month == 3);
    assert(roundTrip.day == 14);
  });

  await test('Month lengths (31, 30, and 29/30 leap year days)', () {
    // Months 1..6 have 31 days
    for (var m = 1; m <= 6; m++) {
      assert(JalaliUtils.getDaysInJalaliMonth(1403, m) == 31);
    }
    // Months 7..11 have 30 days
    for (var m = 7; m <= 11; m++) {
      assert(JalaliUtils.getDaysInJalaliMonth(1403, m) == 30);
    }
    // Month 12: 30 days in leap year 1399, 29 in normal year 1401
    assert(JalaliUtils.getDaysInJalaliMonth(1399, 12) == 30);
    assert(JalaliUtils.getDaysInJalaliMonth(1401, 12) == 29);
  });

  await test('Pretty formatting in Persian', () {
    final pretty = JalaliUtils.formatJalaliPretty('1378/05/14');
    assert(pretty.contains('مرداد'));
    assert(pretty.contains('۱۳۷۸'));
  });

  // Group 4: Currency formatting
  print('\n[4] Currency Formatting Tests:');
  await test('Toman currency with thousand separators and Persian digits', () {
    final formatted = ValidationUtils.formatCurrencyToman(1500000);
    assert(formatted == '۱,۵۰۰,۰۰۰ تومان');
  });

  // Group 5: Jalali Date Validation Tests
  print('\n[5] Jalali Date String Validation:');
  await test('Valid Jalali dates pass validation', () {
    assert(ValidationUtils.validateJalaliDate('1378/05/14').isValid);
    assert(ValidationUtils.validateJalaliDate('۱۳۷۸/۰۵/۱۴').isValid);
    assert(ValidationUtils.validateJalaliDate('1402/01/01').isValid);
  });

  await test('Invalid format and malformed date strings fail', () {
    assert(!ValidationUtils.validateJalaliDate('').isValid);
    assert(!ValidationUtils.validateJalaliDate('1378-05-14').isValid);
    assert(!ValidationUtils.validateJalaliDate('1378/5/14').isValid);
    assert(!ValidationUtils.validateJalaliDate('not-a-date').isValid);
  });

  await test('Out of bounds year, month, and day are rejected', () {
    assert(!ValidationUtils.validateJalaliDate('1299/01/01').isValid); // Year < 1300
    assert(!ValidationUtils.validateJalaliDate('1451/01/01').isValid); // Year > 1450
    assert(!ValidationUtils.validateJalaliDate('1380/13/01').isValid); // Month 13
    assert(!ValidationUtils.validateJalaliDate('1380/00/01').isValid); // Month 0
    assert(!ValidationUtils.validateJalaliDate('1380/01/32').isValid); // Day 32 in Farvardin
    assert(!ValidationUtils.validateJalaliDate('1380/07/31').isValid); // Day 31 in Mehr (max 30)
  });

  await test('Esfand leap year day 30 rule is strictly respected', () {
    assert(ValidationUtils.validateJalaliDate('1399/12/30').isValid); // 1399 is leap
    assert(!ValidationUtils.validateJalaliDate('1401/12/30').isValid); // 1401 is NOT leap
  });

  // Group 6: Persian Alphabetical Collation Tests
  print('\n[6] Persian Collation Sorting (پ، چ، ژ، گ):');
  await test('Iranian four extra letters sort in natural Persian alphabet order', () {
    // 'پ' must sort between 'ب' and 'ت'
    assert(ValidationUtils.persianCompare('بابک', 'پیمان') < 0);
    assert(ValidationUtils.persianCompare('پیمان', 'تقی') < 0);

    // 'چ' must sort between 'ج' and 'ح'
    assert(ValidationUtils.persianCompare('جعفر', 'چنگیز') < 0);
    assert(ValidationUtils.persianCompare('چنگیز', 'حسن') < 0);

    // 'ژ' must sort between 'ز' and 'س'
    assert(ValidationUtils.persianCompare('زهرا', 'ژاله') < 0);
    assert(ValidationUtils.persianCompare('ژاله', 'سارا') < 0);

    // 'گ' must sort between 'ک' and 'ل'
    assert(ValidationUtils.persianCompare('کامران', 'گلنار') < 0);
    assert(ValidationUtils.persianCompare('گلنار', 'لیلا') < 0);

    // Full list sort verification
    final unsorted = ['لیلا', 'گلنار', 'تقی', 'پیمان', 'بابک', 'سارا', 'ژاله'];
    unsorted.sort(ValidationUtils.persianCompare);
    final expected = ['بابک', 'پیمان', 'تقی', 'ژاله', 'سارا', 'گلنار', 'لیلا'];
    for (var i = 0; i < unsorted.length; i++) {
      assert(unsorted[i] == expected[i], 'At index $i: expected ${expected[i]} but got ${unsorted[i]}');
    }
  });

  // Group 7: WhatsApp Mobile Number Sanitization Tests
  print('\n[7] WhatsApp Mobile Sanitizer:');
  await test('Various mobile input formats are normalized to 989XXXXXXXXX', () {
    assert(ValidationUtils.cleanMobileForWhatsApp('09121234567') == '989121234567');
    assert(ValidationUtils.cleanMobileForWhatsApp('۰۹۱۲۱۲۳۴۵۶۷') == '989121234567');
    assert(ValidationUtils.cleanMobileForWhatsApp('+989121234567') == '989121234567');
    assert(ValidationUtils.cleanMobileForWhatsApp('00989121234567') == '989121234567');
    assert(ValidationUtils.cleanMobileForWhatsApp('۰۹۱۲-۱۲۳-۴۵۶۷') == '989121234567');
    assert(ValidationUtils.cleanMobileForWhatsApp('9121234567') == '989121234567');
    assert(ValidationUtils.cleanMobileForWhatsApp('') == '');
    assert(ValidationUtils.cleanMobileForWhatsApp(null) == '');
  });

  // Group 8: JalaliUtils Age Calculation Negative Guard
  print('\n[8] Jalali Age Calculation Guard:');
  await test('Future birth dates do not produce negative ages', () {
    // Far future year
    final futureAge = JalaliUtils.calculateAge('1450/01/01');
    assert(futureAge == '', 'Expected empty string for future date but got $futureAge');
  });

  await test('Valid past birth date produces positive age', () {
    final validAge = JalaliUtils.calculateAge('1370/01/01');
    assert(validAge.isNotEmpty);
    assert(validAge.contains('سال'));
  });

  // Group 9: Backup & Restore Generation and Validation
  print('\n[9] Backup & Restore JSON Generation & Validation:');
  final sampleAthlete1 = Athlete(
    id: 'ath-1',
    firstName: 'علی',
    lastName: 'رضایی',
    mobileNumber: '09121234567',
    nationalCode: '0012345679',
    birthDateJalali: '1375/01/01',
    registrationDateJalali: '1403/01/01',
    trainingCategory: 'بدنسازی عمومی',
    tuitionPaid: 2000000,
    payments: const [
      PaymentRecord(
        id: 'pay-1',
        date: '1403/01/01',
        amount: 2000000,
        type: 'payment',
        title: 'شهریه فروردین',
      ),
    ],
    attendances: const [
      AttendanceRecord(
        id: 'att-1',
        date: '1403/01/02',
        time: '18:00',
        sessionNumber: 1,
      ),
    ],
    lastUpdated: DateTime.now(),
  );

  final sampleAthlete2 = Athlete(
    id: 'ath-2',
    firstName: 'محمد',
    lastName: 'حسینی',
    mobileNumber: '09129876543',
    nationalCode: '0081234562',
    birthDateJalali: '1378/05/14',
    registrationDateJalali: '1403/02/01',
    trainingCategory: 'فیتنس و تناسب اندام',
    tuitionPaid: 1500000,
    tuitionUnpaid: 500000,
    payments: const [
      PaymentRecord(
        id: 'pay-2',
        date: '1403/02/01',
        amount: 1500000,
        type: 'payment',
        title: 'پرداخت علی‌الحساب',
      ),
    ],
    attendances: const [],
    lastUpdated: DateTime.now(),
  );

  await test('generateBackupJson generates conforming Hirad backup structure', () {
    final jsonStr = BackupUtils.generateBackupJson([sampleAthlete1, sampleAthlete2]);
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    assert(decoded['app'] == 'Hirad Fitness Club Athlete Management');
    assert(decoded['version'] == '1.4.0');
    assert(decoded['clubName'] == 'باشگاه بدنسازی هیراد');
    assert(decoded['coachName'] == 'عبداللهی');
    assert(decoded['totalAthletes'] == 2);
    assert(decoded['totalPayments'] == 2);
    assert(decoded['totalAttendances'] == 1);
    assert((decoded['athletes'] as List).length == 2);
  });

  await test('validateBackupJson accepts valid JSON and parses athletes correctly', () {
    final jsonStr = BackupUtils.generateBackupJson([sampleAthlete1, sampleAthlete2]);
    final result = BackupUtils.validateBackupJson(jsonStr);
    assert(result.isValid);
    assert(result.data != null);
    assert(result.data!.athletes.length == 2);
    assert(result.data!.athletes[0].fullName == 'علی رضایی');
  });

  await test('validateBackupJson rejects empty, invalid or malformed data', () {
    assert(!BackupUtils.validateBackupJson('').isValid);
    assert(!BackupUtils.validateBackupJson('{invalid json').isValid);
    assert(!BackupUtils.validateBackupJson('{"version": "1.0"}').isValid);
    assert(!BackupUtils.validateBackupJson('{"athletes": "not-a-list"}').isValid);
  });

  // Group 10: Smart Restore & Merge Logic
  print('\n[10] Smart Restore & Merge Algorithm:');
  await test('Merge mode preserves existing and adds new athletes', () {
    final currentList = [sampleAthlete1];
    final incomingList = [sampleAthlete2];

    final merged = BackupUtils.mergeAthletes(currentList, incomingList);
    assert(merged.length == 2);
    assert(merged.any((a) => a.id == 'ath-1'));
    assert(merged.any((a) => a.id == 'ath-2'));
  });

  await test('Merge mode combines payments and attendances without duplicate IDs', () {
    // Existing athlete 1 with 1 payment and 1 attendance
    final currentList = [sampleAthlete1];

    // Incoming athlete 1 with duplicate pay-1 AND new pay-1-new, plus new att-2
    final updatedIncoming1 = sampleAthlete1.copyWith(
      payments: [
        ...sampleAthlete1.payments,
        const PaymentRecord(
          id: 'pay-1-new',
          date: '1403/02/01',
          amount: 2000000,
          type: 'payment',
          title: 'شهریه اردیبهشت',
        ),
      ],
      attendances: [
        ...sampleAthlete1.attendances,
        const AttendanceRecord(
          id: 'att-2',
          date: '1403/01/05',
          time: '19:00',
          sessionNumber: 2,
        ),
      ],
    );

    final merged = BackupUtils.mergeAthletes(currentList, [updatedIncoming1]);
    assert(merged.length == 1);

    final athlete1 = merged.first;
    assert(athlete1.payments.length == 2, 'Expected 2 payments, got ${athlete1.payments.length}');
    assert(athlete1.payments.any((p) => p.id == 'pay-1'));
    assert(athlete1.payments.any((p) => p.id == 'pay-1-new'));

    assert(athlete1.attendances.length == 2, 'Expected 2 attendances, got ${athlete1.attendances.length}');
    assert(athlete1.attendances.any((a) => a.id == 'att-1'));
    assert(athlete1.attendances.any((a) => a.id == 'att-2'));
  });

  await test('Merge mode matches by National Code when IDs differ', () {
    final currentList = [sampleAthlete1]; // National code: '0012345679', ID: 'ath-1'

    // Incoming has different ID 'different-id' but identical nationalCode '0012345679'
    final incomingWithDifferentId = Athlete(
      id: 'different-id',
      firstName: 'علی',
      lastName: 'رضایی فرید',
      mobileNumber: '09121234567',
      nationalCode: '0012345679',
      birthDateJalali: '1375/01/01',
      registrationDateJalali: '1403/01/01',
      trainingCategory: 'بدنسازی عمومی',
      tuitionPaid: 2000000,
      payments: const [
        PaymentRecord(
          id: 'pay-extra',
          date: '1403/03/01',
          amount: 500000,
          type: 'payment',
          title: 'پرداخت متفرقه',
        ),
      ],
      attendances: const [],
      lastUpdated: DateTime.now(),
    );

    final merged = BackupUtils.mergeAthletes(currentList, [incomingWithDifferentId]);
    // Must NOT create a second athlete; must merge into the existing one!
    assert(merged.length == 1, 'Expected 1 merged athlete, got ${merged.length}');
    assert(merged.first.id == 'ath-1');
    assert(merged.first.payments.length == 2);
    assert(merged.first.payments.any((p) => p.id == 'pay-extra'));
  });

  // Group 11: Jalali Expiry Math & Status Tests
  print('\n[11] Jalali Expiry Math & Status Tests:');
  await test('addDaysToJalali correctly advances days across month boundaries', () {
    // Month 1 (Farvardin) has 31 days. 1403/01/01 + 30 days = 1403/01/31
    assert(JalaliUtils.addDaysToJalali('1403/01/01', 30) == '1403/01/31');
    assert(JalaliUtils.addDaysToJalali('1403/01/01', 31) == '1403/02/01');
    assert(JalaliUtils.addDaysToJalali('1403/07/01', 30) == '1403/08/01'); // Mehr has 30 days
  });

  await test('daysUntilJalali returns correct negative and positive days', () {
    final today = JalaliUtils.getTodayJalali();
    assert(JalaliUtils.daysUntilJalali(today.formatted) == 0);

    final tomorrow = JalaliUtils.addDaysToJalali(today.formatted, 1);
    assert(JalaliUtils.daysUntilJalali(tomorrow) == 1);

    final yesterday = JalaliUtils.addDaysToJalali(today.formatted, -1);
    assert(JalaliUtils.daysUntilJalali(yesterday) == -1);
  });

  await test('Athlete detects expired, expiring soon, and active status correctly', () {
    final today = JalaliUtils.getTodayJalali();

    // Active athlete: renewed today for 30 days
    final activeAthlete = sampleAthlete1.copyWith(
      lastRenewalDateJalali: today.formatted,
      membershipDurationDays: 30,
    );
    assert(!activeAthlete.isExpired);
    assert(!activeAthlete.isExpiringSoon);
    assert(activeAthlete.daysRemaining == 30);

    // Expiring soon: renewed 28 days ago (2 days remaining)
    final expiringSoonDate = JalaliUtils.addDaysToJalali(today.formatted, -28);
    final expiringAthlete = sampleAthlete1.copyWith(
      lastRenewalDateJalali: expiringSoonDate,
      membershipDurationDays: 30,
    );
    assert(!expiringAthlete.isExpired);
    assert(expiringAthlete.isExpiringSoon);
    assert(expiringAthlete.daysRemaining == 2);

    // Expired: renewed 40 days ago
    final expiredDate = JalaliUtils.addDaysToJalali(today.formatted, -40);
    final expiredAthlete = sampleAthlete1.copyWith(
      lastRenewalDateJalali: expiredDate,
      membershipDurationDays: 30,
    );
    assert(expiredAthlete.isExpired);
    assert(expiredAthlete.daysRemaining < 0);
  });

  // Group 12: 1-Click Reminder Message Formatting
  print('\n[12] 1-Click Reminder Message Formatting:');
  await test('generateRenewalReminderMessage generates polite, branded Persian message', () {
    final today = JalaliUtils.getTodayJalali();
    final expiredDate = JalaliUtils.addDaysToJalali(today.formatted, -40);
    final athlete = sampleAthlete1.copyWith(
      lastRenewalDateJalali: expiredDate,
      tuitionUnpaid: 500000,
    );

    final msg = athlete.generateRenewalReminderMessage(
      cardNumber: '۶۰۳۷-۹۹۱۸-۰۰۰۰-۱۲۳۴',
      customNote: 'ساعت تمرین: ۱۸ الی ۲۰',
    );

    assert(msg.contains('علی رضایی عزیز'));
    assert(msg.contains('باشگاه بدنسازی هیراد'));
    assert(msg.contains('مربی: عبداللهی'));
    assert(msg.contains('بدنسازی عمومی'));
    assert(msg.contains('۲,۰۰۰,۰۰۰ تومان'));
    assert(msg.contains('۵۰۰,۰۰۰ تومان'));
    assert(msg.contains('۶۰۳۷-۹۹۱۸-۰۰۰۰-۱۲۳۴'));
    assert(msg.contains('ساعت تمرین: ۱۸ الی ۲۰'));
  });

  // Group 13: Attendance Tracking, Session Counting & Tuition Calculation
  print('\n[13] Attendance Tracking, Session Counting & Tuition Calculation:');
  await test('currentPeriodAttendances correctly separates current cycle from past cycles', () {
    final athlete = sampleAthlete1.copyWith(
      lastRenewalDateJalali: '1403/07/01',
      attendances: [
        AttendanceRecord(id: 'att-1', date: '1403/06/15', time: '18:00', sessionNumber: 1),
        AttendanceRecord(id: 'att-2', date: '1403/06/25', time: '18:30', sessionNumber: 2),
        AttendanceRecord(id: 'att-3', date: '1403/07/02', time: '19:00', sessionNumber: 3),
        AttendanceRecord(id: 'att-4', date: '1403/07/05', time: '18:00', sessionNumber: 4),
        AttendanceRecord(id: 'att-5', date: '1403/07/10', time: '19:15', sessionNumber: 5),
      ],
    );

    assert(athlete.attendances.length == 5, 'Lifetime sessions should be 5');
    assert(athlete.currentPeriodAttendances.length == 3, 'Current period sessions should be 3');
    assert(athlete.currentPeriodSessionsCount == 3);
  });

  await test('calculatedTuitionDue calculates correct fee for per_session and package models', () {
    // Per-session athlete: 4 sessions * 150,000 Toman = 600,000 Toman
    final perSessionAthlete = sampleAthlete1.copyWith(
      feeModel: 'per_session',
      perSessionRate: 150000,
      lastRenewalDateJalali: '1403/07/01',
      attendances: [
        AttendanceRecord(id: 'att-1', date: '1403/07/02', time: '18:00', sessionNumber: 1),
        AttendanceRecord(id: 'att-2', date: '1403/07/04', time: '18:00', sessionNumber: 2),
        AttendanceRecord(id: 'att-3', date: '1403/07/06', time: '18:00', sessionNumber: 3),
        AttendanceRecord(id: 'att-4', date: '1403/07/08', time: '18:00', sessionNumber: 4),
      ],
    );
    assert(perSessionAthlete.currentPeriodSessionsCount == 4);
    assert(perSessionAthlete.calculatedTuitionDue == 600000);

    // Package athlete: fixed monthly fee 2,000,000 Toman
    final packageAthlete = sampleAthlete1.copyWith(
      feeModel: 'package_12',
      sessionPackageLimit: 12,
      monthlyFee: 2000000,
    );
    assert(packageAthlete.calculatedTuitionDue == 2000000);
  });

  await test('12-Session package detects session limit reached and marks expired', () {
    final today = JalaliUtils.getTodayJalali();
    final records = List.generate(
      12,
      (i) => AttendanceRecord(
        id: 'att-$i',
        date: today.formatted,
        time: '18:00',
        sessionNumber: i + 1,
      ),
    );

    // 11 sessions: Not reached
    final underLimitAthlete = sampleAthlete1.copyWith(
      feeModel: 'package_12',
      sessionPackageLimit: 12,
      lastRenewalDateJalali: today.formatted,
      membershipDurationDays: 30,
      attendances: records.sublist(0, 11),
    );
    assert(!underLimitAthlete.isSessionLimitReached);
    assert(!underLimitAthlete.isExpired);

    // 12 sessions: Limit reached, marked expired
    final limitReachedAthlete = sampleAthlete1.copyWith(
      feeModel: 'package_12',
      sessionPackageLimit: 12,
      lastRenewalDateJalali: today.formatted,
      membershipDurationDays: 30,
      attendances: records,
    );
    assert(limitReachedAthlete.isSessionLimitReached);
    assert(limitReachedAthlete.isExpired);
    assert(limitReachedAthlete.expiryStatusBadgeText.contains('۱۲ جلسه'));
  });

  await test('Renewal reminder message contains session count and tuition details', () {
    final perSessionAthlete = sampleAthlete1.copyWith(
      feeModel: 'per_session',
      perSessionRate: 150000,
      lastRenewalDateJalali: '1403/07/01',
      attendances: [
        AttendanceRecord(id: 'att-1', date: '1403/07/02', time: '18:00', sessionNumber: 1),
        AttendanceRecord(id: 'att-2', date: '1403/07/05', time: '18:00', sessionNumber: 2),
        AttendanceRecord(id: 'att-3', date: '1403/07/08', time: '18:00', sessionNumber: 3),
      ],
    );

    final msg = perSessionAthlete.generateRenewalReminderMessage(
      cardNumber: '۶۰۳۷-۹۹۱۸-۰۰۰۰-۱۲۳۴',
    );

    assert(msg.contains('۳ جلسه'), 'Should show session count');
    assert(msg.contains('جلسه‌ای'), 'Should show fee model title');
    assert(msg.contains('۴۵۰,۰۰۰ تومان'), 'Should show calculated tuition (3 * 150,000)');
  });

  // Group 14: 360-Degree Anatomy, Muscle Status Colors, Body Summary & Red Payment Circle
  print('\n[14] 360-Degree Anatomy, Somatotypes & Tuition Red Circle Tests:');
  void require(bool condition, String message) {
    if (!condition) throw Exception(message);
  }

  await test('Muscle status catalog defines exact 4 required colors and labels', () {
    final weak = MuscleStatusCatalog.byId(MuscleStatusCatalog.weak);
    final injured = MuscleStatusCatalog.byId(MuscleStatusCatalog.injured);
    final strong = MuscleStatusCatalog.byId(MuscleStatusCatalog.strong);
    final volume = MuscleStatusCatalog.byId(MuscleStatusCatalog.needsVolume);

    require(weak != null && weak.colorValue == 0xFF8B5A2B, 'Weak must be Brown');
    require(injured != null && injured.colorValue == 0xFFEF4444, 'Injured must be Red');
    require(strong != null && strong.colorValue == 0xFF10B981, 'Strong must be Green');
    require(volume != null && volume.colorValue == 0xFF3B82F6, 'Needs volume must be Blue');
    require(AnatomyMuscles.all.length == 23, 'Expected 23 canonical muscle groups');
  });

  await test('360-degree projection exposes anterior, lateral, and posterior muscles by angle', () {
    // 0 degrees = Front view
    final frontFacets = AnatomyProjection.projectAnatomy(
      angleDegrees: 0,
      bodyType: 'mesomorph',
      width: 320,
      height: 310,
    );
    final frontMuscles = frontFacets.map((f) => f.muscleId).whereType<String>().toSet();
    require(frontMuscles.contains('chest_left'), 'Front view must expose chest_left');
    require(frontMuscles.contains('abs'), 'Front view must expose abs');
    require(frontMuscles.contains('quad_right'), 'Front view must expose quad_right');

    // 180 degrees = Back view
    final backFacets = AnatomyProjection.projectAnatomy(
      angleDegrees: 180,
      bodyType: 'mesomorph',
      width: 320,
      height: 310,
    );
    final backMuscles = backFacets.map((f) => f.muscleId).whereType<String>().toSet();
    require(backMuscles.contains('upper_back_lats'), 'Back view must expose upper_back_lats');
    require(backMuscles.contains('lower_back'), 'Back view must expose lower_back');
    require(backMuscles.contains('glutes'), 'Back view must expose glutes');
    require(backMuscles.contains('hamstring_left'), 'Back view must expose hamstring_left');

    // 90 degrees = Right lateral view
    final sideFacets = AnatomyProjection.projectAnatomy(
      angleDegrees: 90,
      bodyType: 'balanced',
      width: 320,
      height: 310,
    );
    final sideMuscles = sideFacets.map((f) => f.muscleId).whereType<String>().toSet();
    require(sideMuscles.contains('obliques_right'), 'Right view must expose obliques_right');
    require(sideMuscles.contains('shoulder_right'), 'Right view must expose shoulder_right');
  });

  await test('Tap hit-testing identifies tapped muscle accurately across front and back views', () {
    // Front chest_left centroid tap
    final frontFacets = AnatomyProjection.projectAnatomy(
      angleDegrees: 0,
      bodyType: 'balanced',
      width: 320,
      height: 310,
    );
    final chestFacet = frontFacets.lastWhere((f) => f.muscleId == 'chest_left');
    final cx = chestFacet.points.map((p) => p.x).reduce((a, b) => a + b) / chestFacet.points.length;
    final cy = chestFacet.points.map((p) => p.y).reduce((a, b) => a + b) / chestFacet.points.length;
    final hitFront = AnatomyProjection.hitTestMuscle(tapX: cx, tapY: cy, facets: frontFacets);
    require(hitFront == 'chest_left', 'Expected chest_left hit, got $hitFront');

    // Back lower_back centroid tap
    final backFacets = AnatomyProjection.projectAnatomy(
      angleDegrees: 180,
      bodyType: 'balanced',
      width: 320,
      height: 310,
    );
    final lumbarFacet = backFacets.lastWhere((f) => f.muscleId == 'lower_back');
    final lx = lumbarFacet.points.map((p) => p.x).reduce((a, b) => a + b) / lumbarFacet.points.length;
    final ly = lumbarFacet.points.map((p) => p.y).reduce((a, b) => a + b) / lumbarFacet.points.length;
    final hitBack = AnatomyProjection.hitTestMuscle(tapX: lx, tapY: ly, facets: backFacets);
    require(hitBack == 'lower_back', 'Expected lower_back hit, got $hitBack');
  });

  await test('Somatotypes morph torso width proportions visually (ectomorph < endomorph)', () {
    double maxWidth(String bodyType) {
      final facets = AnatomyProjection.projectAnatomy(
        angleDegrees: 0,
        bodyType: bodyType,
        width: 320,
        height: 310,
      );
      final allX = facets.expand((f) => f.points.map((p) => p.x));
      final minX = allX.reduce((a, b) => a < b ? a : b);
      final maxX = allX.reduce((a, b) => a > b ? a : b);
      return maxX - minX;
    }

    final ectoW = maxWidth('ectomorph');
    final endoW = maxWidth('endomorph');
    require(ectoW < endoW, 'Expected ectomorph width ($ectoW) < endomorph width ($endoW)');
  });

  await test('Athlete preserves bodyType and muscleAssessments across JSON & backup merge', () {
    final original = sampleAthlete1.copyWith(
      bodyType: 'mesomorph',
      muscleAssessments: {
        'shoulder_left': MuscleStatusCatalog.injured,
        'calf_right': MuscleStatusCatalog.weak,
        'chest_left': MuscleStatusCatalog.strong,
        'biceps_right': MuscleStatusCatalog.needsVolume,
      },
      bodyAssessmentNote: 'قد ۱۸۰ وزن ۸۲',
    );

    final encoded = jsonEncode(original.toJson());
    final decoded = Athlete.fromJson(jsonDecode(encoded) as Map<String, dynamic>);

    require(decoded.bodyType == 'mesomorph', 'bodyType round-trip failed');
    require(decoded.muscleAssessments['shoulder_left'] == 'injured', 'injured muscle lost');
    require(decoded.muscleAssessments['calf_right'] == 'weak', 'weak muscle lost');
    require(decoded.bodyAssessmentNote == 'قد ۱۸۰ وزن ۸۲', 'body note lost');
    require(decoded.hasBodyAssessment, 'hasBodyAssessment should be true');
    require(
      decoded.groupedMuscleTitlesByStatus[MuscleStatusCatalog.injured]!.contains('سرشانه چپ'),
      'Grouped status missing Persian name',
    );

    // Verify legacy JSON without body fields parses safely
    final legacyMap = original.toJson()
      ..remove('bodyType')
      ..remove('muscleAssessments')
      ..remove('bodyAssessmentNote');
    final legacyParsed = Athlete.fromJson(legacyMap);
    require(legacyParsed.bodyType == null && legacyParsed.muscleAssessments.isEmpty,
        'Legacy JSON fallback failed');

    // Verify merge preserves existing body assessment when incoming lacks it
    final merged = BackupUtils.mergeAthletes([original], [legacyParsed]);
    require(merged.first.bodyType == 'mesomorph', 'Merge dropped existing bodyType');
    require(merged.first.muscleAssessments['shoulder_left'] == 'injured',
        'Merge dropped existing muscles');
  });

  await test('needsTuitionPayment triggers red dot for debt, expiry, and expiring-soon states', () {
    final today = JalaliUtils.getTodayJalali();

    // 1. Fully settled & fresh period -> NO red dot
    final okAthlete = sampleAthlete1.copyWith(
      tuitionUnpaid: 0,
      lastRenewalDateJalali: today.formatted,
      membershipDurationDays: 30,
      feeModel: 'monthly',
    );
    require(!okAthlete.needsTuitionPayment, 'Settled active athlete should not need payment');

    // 2. Has unpaid debt -> RED DOT
    final debtAthlete = okAthlete.copyWith(tuitionUnpaid: 500000);
    require(debtAthlete.needsTuitionPayment, 'Athlete with debt must show red dot');

    // 3. Settled debt, but expired (>30 days) -> RED DOT
    final expiredAthlete = okAthlete.copyWith(
      tuitionUnpaid: 0,
      lastRenewalDateJalali: JalaliUtils.addDaysToJalali(today.formatted, -35),
    );
    require(expiredAthlete.needsTuitionPayment, 'Expired athlete must show red dot');

    // 4. Settled debt, expiring in 2 days -> RED DOT
    final expiringSoonAthlete = okAthlete.copyWith(
      tuitionUnpaid: 0,
      lastRenewalDateJalali: JalaliUtils.addDaysToJalali(today.formatted, -28),
    );
    require(expiringSoonAthlete.needsTuitionPayment, 'Expiring-soon athlete must show red dot');

    // 5. Package 12 reached 10/12 sessions -> RED DOT
    final tenSessions = List.generate(
      10,
      (i) => AttendanceRecord(id: 's-$i', date: today.formatted, time: '18:00', sessionNumber: i + 1),
    );
    final packageWarningAthlete = okAthlete.copyWith(
      feeModel: 'package_12',
      sessionPackageLimit: 12,
      attendances: tenSessions,
    );
    require(packageWarningAthlete.needsTuitionPayment, 'Package 10/12 athlete must show red dot');
  });

  // Group 15: Anatomy 360 v2 Scientific Catalog, Legacy Preservation & BodyProfile Serialization
  print('\n[15] Anatomy 360 v2 Scientific Catalog & Legacy Preservation:');
  await test('Catalog exposes 180 unique canonical FMA/Z-Anatomy structures across Layers A, B, C', () {
    require(AnatomyCatalog.structures.length == 180, 'Expected 180 structures');
    final layerA = AnatomyCatalog.structures.where((s) => s.layer == 'A').length;
    final layerB = AnatomyCatalog.structures.where((s) => s.layer == 'B').length;
    final layerC = AnatomyCatalog.structures.where((s) => s.layer == 'C').length;
    require(layerA == 88 && layerB == 81 && layerC == 11, 'Layer breakdown mismatch');
    require(AnatomyCatalog.legacyMapping.length == 23, 'Expected all 23 legacy keys mapped');
    require(AnatomyCatalog.byId('deltoid_anterior_left') != null, 'Missing deltoid anterior left');
    require(AnatomyCatalog.byId('deltoid_anterior_right') != null, 'Missing deltoid anterior right');
    require(AnatomyCatalog.byId('latissimus_dorsi_left') != null, 'Missing latissimus dorsi left');
    require(AnatomyCatalog.byId('calcaneal_tendon_left') != null, 'Missing calcaneal tendon left');
  });

  await test('Resolves legacy 23-ID records non-destructively without data loss', () {
    final stored = <String, String>{
      'chest_right': 'injured',
      'abs': 'needs_volume',
      'custom_unmapped': 'weak',
    };
    final effective = AnatomyCatalog.resolveEffectiveAssessments(stored);
    require(effective['pectoralis_major_clavicular_right'] == 'injured', 'Legacy chest_right failed');
    require(effective['rectus_abdominis_left'] == 'needs_volume', 'Legacy abs failed');
    require(AnatomyCatalog.findUnmappedKeys(stored).contains('custom_unmapped'), 'Unmapped key dropped');

    final clearedAbsLeft = AnatomyCatalog.applyMuscleStatusChange(stored, 'rectus_abdominis_left', null);
    final effAfterClear = AnatomyCatalog.resolveEffectiveAssessments(clearedAbsLeft);
    require(effAfterClear['rectus_abdominis_left'] == null, 'Targeted clear failed');
    require(effAfterClear['rectus_abdominis_right'] == 'needs_volume', 'Sibling muscle lost status');
    require(clearedAbsLeft['custom_unmapped'] == 'weak', 'Unmapped record lost');
  });

  await test('BodyProfileConfig clamps bounds safely and serializes with Athlete without touching muscles', () {
    final clamped = BodyProfileConfig.fromJson({
      'biologicalModel': 'female',
      'heightScale': 9.9,
      'shoulderWidth': 0.1,
      'muscleVolumeOverrides': {'biceps_brachii_long_left': 3.5},
    });
    require(clamped.biologicalModel == 'female', 'Biological model mismatch');
    require(clamped.heightScale == 1.14, 'Height max clamp failed');
    require(clamped.shoulderWidth == 0.84, 'Shoulder min clamp failed');
    require(clamped.muscleVolumeOverrides['biceps_brachii_long_left'] == 0.45, 'Muscle vol clamp failed');

    final withProfile = sampleAthlete1.copyWith(
      bodyType: 'mesomorph',
      muscleAssessments: const {'pectoralis_major_sternocostal_left': 'strong'},
      bodyProfile: clamped,
    );
    final rt = Athlete.fromJson(jsonDecode(jsonEncode(withProfile.toJson())) as Map<String, dynamic>);
    require(rt.bodyProfile?.biologicalModel == 'female', 'BodyProfile JSON roundtrip failed');
    require(rt.muscleAssessments['pectoralis_major_sternocostal_left'] == 'strong', 'Muscles lost on BodyProfile update');
    require(AnatomyMuscles.nameOf('pectoralis_major_sternocostal_left').contains('سینه‌ای'), 'Persian name fallback failed');
  });

  print('\n======================================================');
  print('🏁 SUMMARY: $passed Passed | $failed Failed');
  print('======================================================');
  if (failed > 0) {
    throw Exception('$failed tests failed');
  }
}
