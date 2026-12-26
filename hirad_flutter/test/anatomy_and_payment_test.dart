import 'dart:convert';
import 'package:test/test.dart';
import '../lib/models/athlete.dart';
import '../lib/utils/anatomy_geometry.dart';
import '../lib/anatomy/catalog.dart';
import '../lib/utils/jalali.dart';

void main() {
  group('360-Degree Anatomy & Somatotype Engine', () {
    test('Defines exact 4 muscle statuses with expected colors', () {
      expect(MuscleStatusCatalog.byId('weak')?.colorValue, equals(0xFF8B5A2B));
      expect(MuscleStatusCatalog.byId('injured')?.colorValue, equals(0xFFEF4444));
      expect(MuscleStatusCatalog.byId('strong')?.colorValue, equals(0xFF10B981));
      expect(MuscleStatusCatalog.byId('needs_volume')?.colorValue, equals(0xFF3B82F6));
      expect(AnatomyMuscles.all.length, equals(23));
    });

    test('Projects front, side, and back muscles accurately across 360 degrees', () {
      final front = AnatomyProjection.projectAnatomy(
        angleDegrees: 0,
        bodyType: 'mesomorph',
        width: 300,
        height: 310,
      ).map((f) => f.muscleId).whereType<String>().toSet();

      expect(front, contains('chest_left'));
      expect(front, contains('abs'));
      expect(front, contains('quad_left'));

      final back = AnatomyProjection.projectAnatomy(
        angleDegrees: 180,
        bodyType: 'mesomorph',
        width: 300,
        height: 310,
      ).map((f) => f.muscleId).whereType<String>().toSet();

      expect(back, contains('upper_back_lats'));
      expect(back, contains('lower_back'));
      expect(back, contains('glutes'));
    });

    test('Hit-testing returns exact tapped muscle', () {
      final facets = AnatomyProjection.projectAnatomy(
        angleDegrees: 0,
        bodyType: 'balanced',
        width: 320,
        height: 310,
      );
      final target = facets.lastWhere((f) => f.muscleId == 'abs');
      final cx = target.points.map((p) => p.x).reduce((a, b) => a + b) / target.points.length;
      final cy = target.points.map((p) => p.y).reduce((a, b) => a + b) / target.points.length;

      expect(
        AnatomyProjection.hitTestMuscle(tapX: cx, tapY: cy, facets: facets),
        equals('abs'),
      );
    });
  });

  group('Athlete Body Persistence & Red Payment Indicator', () {
    test('Serializes and deserializes bodyType and muscleAssessments cleanly', () {
      final base = Athlete(
        id: 'a-1',
        firstName: 'رضا',
        lastName: 'کریمی',
        mobileNumber: '09121234567',
        nationalCode: '0012345679',
        birthDateJalali: '1375/01/01',
        registrationDateJalali: JalaliUtils.getTodayJalali().formatted,
        trainingCategory: 'بدنسازی عمومی',
        tuitionPaid: 2000000,
        lastUpdated: DateTime(2026),
        bodyType: 'endomorph',
        muscleAssessments: const {'lower_back': 'injured'},
        bodyAssessmentNote: 'مراقبت کمر',
      );

      final parsed = Athlete.fromJson(jsonDecode(jsonEncode(base.toJson())) as Map<String, dynamic>);
      expect(parsed.bodyType, equals('endomorph'));
      expect(parsed.muscleAssessments['lower_back'], equals('injured'));
      expect(parsed.bodyAssessmentNote, equals('مراقبت کمر'));
    });

    test('needsTuitionPayment flags debt, expired, and expiring-soon states', () {
      final today = JalaliUtils.getTodayJalali();
      final activePaid = Athlete(
        id: 'a-2',
        firstName: 'سارا',
        lastName: 'نوری',
        mobileNumber: '09121112233',
        nationalCode: '0081234562',
        birthDateJalali: '1377/02/02',
        registrationDateJalali: today.formatted,
        lastRenewalDateJalali: today.formatted,
        trainingCategory: 'فیتنس و تناسب اندام',
        feeModel: 'monthly',
        tuitionPaid: 2000000,
        tuitionUnpaid: 0,
        lastUpdated: DateTime(2026),
      );

      expect(activePaid.needsTuitionPayment, isFalse);
      expect(activePaid.copyWith(tuitionUnpaid: 200000).needsTuitionPayment, isTrue);
      expect(
        activePaid.copyWith(lastRenewalDateJalali: JalaliUtils.addDaysToJalali(today.formatted, -29)).needsTuitionPayment,
        isTrue,
      );
      expect(
        activePaid.copyWith(lastRenewalDateJalali: JalaliUtils.addDaysToJalali(today.formatted, -40)).needsTuitionPayment,
        isTrue,
      );
    });
  });

  group('Anatomy 360 v2 Scientific Catalog & Legacy Preservation', () {
    test('Catalog holds 180 unique canonical structures across Layers A, B, C and all 23 legacy keys', () {
      expect(AnatomyCatalog.structures.length, equals(180));
      expect(AnatomyCatalog.structures.where((s) => s.layer == 'A').length, equals(88));
      expect(AnatomyCatalog.structures.where((s) => s.layer == 'B').length, equals(81));
      expect(AnatomyCatalog.structures.where((s) => s.layer == 'C').length, equals(11));
      expect(AnatomyCatalog.legacyMapping.length, equals(23));
      expect(AnatomyCatalog.byId('latissimus_dorsi_left'), isNotNull);
      expect(AnatomyCatalog.byId('rectus_abdominis_right'), isNotNull);
    });

    test('Preserves legacy assessments non-destructively and serializes BodyProfileConfig', () {
      final legacy = {'upper_back_lats': 'weak', 'abs': 'strong'};
      final resolved = AnatomyCatalog.resolveEffectiveAssessments(legacy);
      expect(resolved['latissimus_dorsi_left'], equals('weak'));
      expect(resolved['rectus_abdominis_left'], equals('strong'));

      final cleared = AnatomyCatalog.applyMuscleStatusChange(legacy, 'rectus_abdominis_left', null);
      final afterClear = AnatomyCatalog.resolveEffectiveAssessments(cleared);
      expect(afterClear['rectus_abdominis_left'], isNull);
      expect(afterClear['rectus_abdominis_right'], equals('strong'));

      final prof = AnatomyCatalog.bodyProfileForSomatotype('mesomorph');
      expect(prof.shoulderWidth, greaterThan(1.0));
      expect(AnatomyMuscles.nameOf('soleus_left'), contains('نعلی'));
    });
  });
}
