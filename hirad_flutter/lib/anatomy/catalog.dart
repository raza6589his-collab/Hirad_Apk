import 'dart:math' as math;
import 'catalog_data.dart';

class AnatomicalStructureSpec {
  final String id;
  final String fmaId;
  final String en;
  final String fa;
  final String layer; // 'A' | 'B' | 'C'
  final String side; // 'left' | 'right' | 'center'
  final String region;
  final String regionFa;
  final bool selectable;
  final List<String> legacyIds;
  final List<double> center;

  const AnatomicalStructureSpec({
    required this.id,
    required this.fmaId,
    required this.en,
    required this.fa,
    required this.layer,
    required this.side,
    required this.region,
    required this.regionFa,
    required this.selectable,
    required this.legacyIds,
    required this.center,
  });

  factory AnatomicalStructureSpec.fromJson(Map<String, dynamic> j) {
    return AnatomicalStructureSpec(
      id: j['id'] as String,
      fmaId: (j['fmaId'] as String?) ?? '',
      en: j['en'] as String,
      fa: j['fa'] as String,
      layer: j['layer'] as String,
      side: j['side'] as String,
      region: j['region'] as String,
      regionFa: j['regionFa'] as String,
      selectable: (j['selectable'] as bool?) ?? true,
      legacyIds: ((j['legacyIds'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      center: ((j['center'] as List<dynamic>?) ?? const [0, 0.9, 0])
          .map((e) => (e as num).toDouble())
          .toList(),
    );
  }
}

class BodyProfileConfig {
  final String biologicalModel; // 'male' | 'female'
  final double heightScale;
  final double shoulderWidth;
  final double chestVolume;
  final double waistWidth;
  final double hipWidth;
  final double armGirth;
  final double legGirth;
  final double overallMuscleGrowth;
  final bool symmetryLock;
  final Map<String, double> muscleVolumeOverrides;

  const BodyProfileConfig({
    this.biologicalModel = 'male',
    this.heightScale = 1.0,
    this.shoulderWidth = 1.0,
    this.chestVolume = 1.0,
    this.waistWidth = 1.0,
    this.hipWidth = 1.0,
    this.armGirth = 1.0,
    this.legGirth = 1.0,
    this.overallMuscleGrowth = 1.0,
    this.symmetryLock = true,
    this.muscleVolumeOverrides = const {},
  });

  static double clampDouble(double v, double min, double max) {
    if (v.isNaN || v.isInfinite) return 1.0;
    return math.max(min, math.min(max, v));
  }

  Map<String, dynamic> toJson() => {
        'biologicalModel': biologicalModel,
        'heightScale': heightScale,
        'shoulderWidth': shoulderWidth,
        'chestVolume': chestVolume,
        'waistWidth': waistWidth,
        'hipWidth': hipWidth,
        'armGirth': armGirth,
        'legGirth': legGirth,
        'overallMuscleGrowth': overallMuscleGrowth,
        'symmetryLock': symmetryLock,
        'muscleVolumeOverrides': muscleVolumeOverrides,
      };

  factory BodyProfileConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const BodyProfileConfig();
    final rawVol = json['muscleVolumeOverrides'];
    final volMap = <String, double>{};
    if (rawVol is Map) {
      rawVol.forEach((k, v) {
        if (k is String && v is num) {
          volMap[k] = clampDouble(v.toDouble(), -0.25, 0.45);
        }
      });
    }
    return BodyProfileConfig(
      biologicalModel: json['biologicalModel'] == 'female' ? 'female' : 'male',
      heightScale: clampDouble((json['heightScale'] as num?)?.toDouble() ?? 1.0, 0.88, 1.14),
      shoulderWidth: clampDouble((json['shoulderWidth'] as num?)?.toDouble() ?? 1.0, 0.84, 1.24),
      chestVolume: clampDouble((json['chestVolume'] as num?)?.toDouble() ?? 1.0, 0.84, 1.26),
      waistWidth: clampDouble((json['waistWidth'] as num?)?.toDouble() ?? 1.0, 0.80, 1.30),
      hipWidth: clampDouble((json['hipWidth'] as num?)?.toDouble() ?? 1.0, 0.85, 1.24),
      armGirth: clampDouble((json['armGirth'] as num?)?.toDouble() ?? 1.0, 0.80, 1.32),
      legGirth: clampDouble((json['legGirth'] as num?)?.toDouble() ?? 1.0, 0.82, 1.30),
      overallMuscleGrowth: clampDouble((json['overallMuscleGrowth'] as num?)?.toDouble() ?? 1.0, 0.85, 1.32),
      symmetryLock: (json['symmetryLock'] as bool?) ?? true,
      muscleVolumeOverrides: volMap,
    );
  }

  BodyProfileConfig copyWith({
    String? biologicalModel,
    double? heightScale,
    double? shoulderWidth,
    double? chestVolume,
    double? waistWidth,
    double? hipWidth,
    double? armGirth,
    double? legGirth,
    double? overallMuscleGrowth,
    bool? symmetryLock,
    Map<String, double>? muscleVolumeOverrides,
  }) {
    return BodyProfileConfig(
      biologicalModel: biologicalModel ?? this.biologicalModel,
      heightScale: clampDouble(heightScale ?? this.heightScale, 0.88, 1.14),
      shoulderWidth: clampDouble(shoulderWidth ?? this.shoulderWidth, 0.84, 1.24),
      chestVolume: clampDouble(chestVolume ?? this.chestVolume, 0.84, 1.26),
      waistWidth: clampDouble(waistWidth ?? this.waistWidth, 0.80, 1.30),
      hipWidth: clampDouble(hipWidth ?? this.hipWidth, 0.85, 1.24),
      armGirth: clampDouble(armGirth ?? this.armGirth, 0.80, 1.32),
      legGirth: clampDouble(legGirth ?? this.legGirth, 0.82, 1.30),
      overallMuscleGrowth: clampDouble(overallMuscleGrowth ?? this.overallMuscleGrowth, 0.85, 1.32),
      symmetryLock: symmetryLock ?? this.symmetryLock,
      muscleVolumeOverrides: muscleVolumeOverrides ?? this.muscleVolumeOverrides,
    );
  }
}

class AnatomyCatalog {
  static final String schemaVersion = rawAnatomyCatalogJson['schemaVersion'] as String;

  static final List<AnatomicalStructureSpec> structures =
      (rawAnatomyCatalogJson['muscles'] as List<dynamic>)
          .map((e) => AnatomicalStructureSpec.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);

  static final Map<String, AnatomicalStructureSpec> _byId = {
    for (final s in structures) s.id: s,
  };

  static final Map<String, List<String>> legacyMapping = {
    for (final entry in (rawAnatomyCatalogJson['legacyMapping'] as Map<String, dynamic>).entries)
      entry.key: (entry.value as List<dynamic>).map((e) => e.toString()).toList(),
  };

  static final Map<String, String> poseNotesFa = {
    'male': ((rawAnatomyCatalogJson['poseStatus'] as Map<String, dynamic>)['male']
            as Map<String, dynamic>)['noteFa'] as String,
    'female': ((rawAnatomyCatalogJson['poseStatus'] as Map<String, dynamic>)['female']
            as Map<String, dynamic>)['noteFa'] as String,
  };

  static final List<Map<String, String>> licenses =
      (rawAnatomyCatalogJson['licenses'] as List<dynamic>)
          .map((e) => Map<String, String>.from(e as Map))
          .toList(growable: false);

  static const List<Map<String, String>> regionsFa = [
    {'id': 'all', 'labelFa': 'همه نواحی'},
    {'id': 'head_neck', 'labelFa': 'سر و گردن'},
    {'id': 'chest', 'labelFa': 'سینه'},
    {'id': 'shoulders', 'labelFa': 'شانه'},
    {'id': 'back', 'labelFa': 'پشت'},
    {'id': 'arms', 'labelFa': 'بازو'},
    {'id': 'forearms', 'labelFa': 'ساعد'},
    {'id': 'core', 'labelFa': 'شکم و پهلو'},
    {'id': 'hips_glutes', 'labelFa': 'لگن و سرینی'},
    {'id': 'thighs', 'labelFa': 'ران'},
    {'id': 'calves_shins', 'labelFa': 'ساق پا'},
    {'id': 'skeletal_tendon', 'labelFa': 'تاندون و رباط'},
  ];

  static const Map<String, String> legacyV1Titles = {
    'neck_traps': 'گردن و ذوزنقه (کول)',
    'chest_right': 'سینه راست',
    'chest_left': 'سینه چپ',
    'shoulder_right': 'شانه (دلتوئید) راست',
    'shoulder_left': 'شانه (دلتوئید) چپ',
    'biceps_right': 'جلو بازو راست',
    'biceps_left': 'جلو بازو چپ',
    'triceps_right': 'پشت بازو راست',
    'triceps_left': 'پشت بازو چپ',
    'forearm_right': 'ساعد راست',
    'forearm_left': 'ساعد چپ',
    'abs': 'عضلات شکم (سیکس‌پک)',
    'obliques_right': 'پهلو راست',
    'obliques_left': 'پهلو چپ',
    'upper_back_lats': 'پشت و زیربغل (لت)',
    'lower_back': 'فیله کمر (پایین پشت)',
    'glutes': 'باسن (سرینی)',
    'quad_right': 'چهارسر ران راست',
    'quad_left': 'چهارسر ران چپ',
    'hamstring_right': 'پشت ران (همسترینگ) راست',
    'hamstring_left': 'پشت ران (همسترینگ) چپ',
    'calf_right': 'ساق پا راست',
    'calf_left': 'ساق پا چپ',
  };

  static AnatomicalStructureSpec? byId(String id) => _byId[id];

  static String titleOf(String id) {
    final hit = _byId[id];
    if (hit != null) return hit.fa;
    return legacyV1Titles[id] ?? id;
  }

  static String? getBilateralCounterpartId(String canonicalId) {
    if (canonicalId.endsWith('_left')) {
      final candidate = '${canonicalId.substring(0, canonicalId.length - 5)}_right';
      return _byId.containsKey(candidate) ? candidate : null;
    }
    if (canonicalId.endsWith('_right')) {
      final candidate = '${canonicalId.substring(0, canonicalId.length - 6)}_left';
      return _byId.containsKey(candidate) ? candidate : null;
    }
    return null;
  }

  static BodyProfileConfig bodyProfileForSomatotype(
    String? bodyType, {
    BodyProfileConfig? existing,
  }) {
    final bio = existing?.biologicalModel ?? 'male';
    final sym = existing?.symmetryLock ?? true;
    final overrides = Map<String, double>.from(existing?.muscleVolumeOverrides ?? const {});
    switch (bodyType) {
      case 'ectomorph':
        return BodyProfileConfig(
          biologicalModel: bio,
          heightScale: 1.05,
          shoulderWidth: 0.91,
          chestVolume: 0.90,
          waistWidth: 0.88,
          hipWidth: 0.91,
          armGirth: 0.86,
          legGirth: 0.89,
          overallMuscleGrowth: 0.90,
          symmetryLock: sym,
          muscleVolumeOverrides: overrides,
        );
      case 'mesomorph':
        return BodyProfileConfig(
          biologicalModel: bio,
          heightScale: 1.01,
          shoulderWidth: 1.13,
          chestVolume: 1.14,
          waistWidth: 0.93,
          hipWidth: 0.98,
          armGirth: 1.16,
          legGirth: 1.12,
          overallMuscleGrowth: 1.15,
          symmetryLock: sym,
          muscleVolumeOverrides: overrides,
        );
      case 'endomorph':
        return BodyProfileConfig(
          biologicalModel: bio,
          heightScale: 0.98,
          shoulderWidth: 1.08,
          chestVolume: 1.16,
          waistWidth: 1.20,
          hipWidth: 1.16,
          armGirth: 1.12,
          legGirth: 1.16,
          overallMuscleGrowth: 1.04,
          symmetryLock: sym,
          muscleVolumeOverrides: overrides,
        );
      case 'balanced':
        return BodyProfileConfig(
          biologicalModel: bio,
          heightScale: 1.0,
          shoulderWidth: 1.04,
          chestVolume: 1.04,
          waistWidth: 0.96,
          hipWidth: 0.99,
          armGirth: 1.04,
          legGirth: 1.04,
          overallMuscleGrowth: 1.05,
          symmetryLock: sym,
          muscleVolumeOverrides: overrides,
        );
      default:
        return BodyProfileConfig(
          biologicalModel: bio,
          symmetryLock: sym,
          muscleVolumeOverrides: overrides,
        );
    }
  }

  static BodyProfileConfig normalizeProfile(
    BodyProfileConfig? profile, {
    String? bodyType,
  }) {
    if (profile == null) {
      return bodyProfileForSomatotype(bodyType);
    }
    return BodyProfileConfig(
      biologicalModel: profile.biologicalModel == 'female' ? 'female' : 'male',
      heightScale: BodyProfileConfig.clampDouble(profile.heightScale, 0.88, 1.14),
      shoulderWidth: BodyProfileConfig.clampDouble(profile.shoulderWidth, 0.84, 1.24),
      chestVolume: BodyProfileConfig.clampDouble(profile.chestVolume, 0.84, 1.26),
      waistWidth: BodyProfileConfig.clampDouble(profile.waistWidth, 0.80, 1.30),
      hipWidth: BodyProfileConfig.clampDouble(profile.hipWidth, 0.85, 1.24),
      armGirth: BodyProfileConfig.clampDouble(profile.armGirth, 0.80, 1.32),
      legGirth: BodyProfileConfig.clampDouble(profile.legGirth, 0.82, 1.30),
      overallMuscleGrowth: BodyProfileConfig.clampDouble(profile.overallMuscleGrowth, 0.85, 1.32),
      symmetryLock: profile.symmetryLock,
      muscleVolumeOverrides: {
        for (final e in profile.muscleVolumeOverrides.entries)
          e.key: BodyProfileConfig.clampDouble(e.value, -0.25, 0.45),
      },
    );
  }

  static Map<String, String> resolveEffectiveAssessments(Map<String, String> raw) {
    final effective = <String, String>{};
    raw.forEach((key, status) {
      final mapped = legacyMapping[key];
      if (mapped != null) {
        for (final cid in mapped) {
          effective[cid] = status;
        }
      }
    });
    raw.forEach((key, status) {
      if (_byId.containsKey(key)) {
        effective[key] = status;
      }
    });
    return effective;
  }

  static List<String> findUnmappedKeys(Map<String, String> raw) {
    return raw.keys
        .where((k) => !_byId.containsKey(k) && !legacyMapping.containsKey(k))
        .toList();
  }

  static Map<String, String> applyMuscleStatusChange(
    Map<String, String> raw,
    String canonicalId,
    String? nextStatus,
  ) {
    final next = Map<String, String>.from(raw);
    if (nextStatus != null) {
      next[canonicalId] = nextStatus;
      return next;
    }

    next.remove(canonicalId);
    for (final entry in legacyMapping.entries) {
      if (next.containsKey(entry.key) && entry.value.contains(canonicalId)) {
        final inherited = next[entry.key]!;
        next.remove(entry.key);
        for (final sibling in entry.value) {
          if (sibling != canonicalId && !next.containsKey(sibling)) {
            next[sibling] = inherited;
          }
        }
      }
    }
    return next;
  }
}
