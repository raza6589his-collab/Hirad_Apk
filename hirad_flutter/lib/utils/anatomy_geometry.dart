import 'dart:math' as math;
import '../anatomy/catalog.dart';

/// Pure-Dart 3D-to-2D Anatomical Projection Engine for Hirad Fitness Club.
/// Enables full continuous 360-degree rotation, somatotype body morphing,
/// depth-sorted rendering, and accurate muscle hit-testing completely offline.

class Vec3 {
  final double x;
  final double y;
  final double z;

  const Vec3(this.x, this.y, this.z);
}

class Point2D {
  final double x;
  final double y;

  const Point2D(this.x, this.y);
}

/// Supported athlete somatotypes / body types
class BodyTypeCatalog {
  static const List<BodyTypeSpec> all = [
    BodyTypeSpec(
      id: 'ectomorph',
      title: 'اکتومورف',
      subtitle: 'لاغر، کشیده و متابولیسم بالا',
      shoulderScale: 0.86,
      chestScale: 0.86,
      waistScale: 0.82,
      hipScale: 0.88,
      depthScale: 0.86,
      limbScale: 0.84,
    ),
    BodyTypeSpec(
      id: 'mesomorph',
      title: 'مزومورف',
      subtitle: 'ورزشی، عضلانی و سرشانه پهن',
      shoulderScale: 1.12,
      chestScale: 1.12,
      waistScale: 0.90,
      hipScale: 0.98,
      depthScale: 1.05,
      limbScale: 1.08,
    ),
    BodyTypeSpec(
      id: 'endomorph',
      title: 'اندومورف',
      subtitle: 'درشت‌اندام، استخوان‌بندی پهن و مستعد حجم',
      shoulderScale: 1.10,
      chestScale: 1.14,
      waistScale: 1.24,
      hipScale: 1.18,
      depthScale: 1.22,
      limbScale: 1.16,
    ),
    BodyTypeSpec(
      id: 'balanced',
      title: 'متعادل / ترکیبی',
      subtitle: 'تناسب بدنی نرمال و استاندارد',
      shoulderScale: 1.0,
      chestScale: 1.0,
      waistScale: 1.0,
      hipScale: 1.0,
      depthScale: 1.0,
      limbScale: 1.0,
    ),
  ];

  static BodyTypeSpec byId(String? id) {
    if (id == null) return all.last;
    return all.firstWhere(
      (b) => b.id == id,
      orElse: () => all.last,
    );
  }

  static String titleOf(String? id) {
    if (id == null || id.isEmpty) return 'تعیین نشده';
    return all.firstWhere((b) => b.id == id, orElse: () => all.last).title;
  }
}

class BodyTypeSpec {
  final String id;
  final String title;
  final String subtitle;
  final double shoulderScale;
  final double chestScale;
  final double waistScale;
  final double hipScale;
  final double depthScale;
  final double limbScale;

  const BodyTypeSpec({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.shoulderScale,
    required this.chestScale,
    required this.waistScale,
    required this.hipScale,
    required this.depthScale,
    required this.limbScale,
  });
}

/// 4 Required Muscle Assessment Statuses & Exact Color Values
class MuscleStatusCatalog {
  static const String weak = 'weak';
  static const String injured = 'injured';
  static const String strong = 'strong';
  static const String needsVolume = 'needs_volume';

  static const List<MuscleStatusSpec> all = [
    MuscleStatusSpec(
      id: weak,
      title: 'ضعیف / مشکل‌دار',
      shortTitle: 'ضعیف',
      colorValue: 0xFF8B5A2B, // Brown (قهوه‌ای)
    ),
    MuscleStatusSpec(
      id: injured,
      title: 'آسیب‌دیده',
      shortTitle: 'آسیب‌دیده',
      colorValue: 0xFFEF4444, // Red (قرمز)
    ),
    MuscleStatusSpec(
      id: strong,
      title: 'قوی و آماده',
      shortTitle: 'قوی',
      colorValue: 0xFF10B981, // Green (سبز)
    ),
    MuscleStatusSpec(
      id: needsVolume,
      title: 'نیاز به حجم',
      shortTitle: 'نیاز به حجم',
      colorValue: 0xFF3B82F6, // Blue (آبی)
    ),
  ];

  static MuscleStatusSpec? byId(String? id) {
    if (id == null) return null;
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }
}

class MuscleStatusSpec {
  final String id;
  final String title;
  final String shortTitle;
  final int colorValue;

  const MuscleStatusSpec({
    required this.id,
    required this.title,
    required this.shortTitle,
    required this.colorValue,
  });
}

class MuscleDefinition {
  final String id;
  final String persianName;
  final String regionGroup; // 'upper', 'core', 'back', 'arms', 'legs'

  const MuscleDefinition({
    required this.id,
    required this.persianName,
    required this.regionGroup,
  });
}

/// All 22 selectable muscles covering full 360-degree human anatomy
class AnatomyMuscles {
  static const List<MuscleDefinition> all = [
    MuscleDefinition(id: 'neck_traps', persianName: 'گردن و کول', regionGroup: 'upper'),
    MuscleDefinition(id: 'chest_right', persianName: 'سینه راست', regionGroup: 'upper'),
    MuscleDefinition(id: 'chest_left', persianName: 'سینه چپ', regionGroup: 'upper'),
    MuscleDefinition(id: 'shoulder_right', persianName: 'سرشانه راست', regionGroup: 'upper'),
    MuscleDefinition(id: 'shoulder_left', persianName: 'سرشانه چپ', regionGroup: 'upper'),
    MuscleDefinition(id: 'biceps_right', persianName: 'جلوبازو راست', regionGroup: 'arms'),
    MuscleDefinition(id: 'biceps_left', persianName: 'جلوبازو چپ', regionGroup: 'arms'),
    MuscleDefinition(id: 'triceps_right', persianName: 'پشت‌بازو راست', regionGroup: 'arms'),
    MuscleDefinition(id: 'triceps_left', persianName: 'پشت‌بازو چپ', regionGroup: 'arms'),
    MuscleDefinition(id: 'forearm_right', persianName: 'ساعد راست', regionGroup: 'arms'),
    MuscleDefinition(id: 'forearm_left', persianName: 'ساعد چپ', regionGroup: 'arms'),
    MuscleDefinition(id: 'abs', persianName: 'شکم و مرکزی', regionGroup: 'core'),
    MuscleDefinition(id: 'obliques_right', persianName: 'پهلو راست', regionGroup: 'core'),
    MuscleDefinition(id: 'obliques_left', persianName: 'پهلو چپ', regionGroup: 'core'),
    MuscleDefinition(id: 'upper_back_lats', persianName: 'پشت و زیربغل', regionGroup: 'back'),
    MuscleDefinition(id: 'lower_back', persianName: 'فیله کمر', regionGroup: 'back'),
    MuscleDefinition(id: 'glutes', persianName: 'باسن', regionGroup: 'back'),
    MuscleDefinition(id: 'quad_right', persianName: 'چهارسر ران راست', regionGroup: 'legs'),
    MuscleDefinition(id: 'quad_left', persianName: 'چهارسر ران چپ', regionGroup: 'legs'),
    MuscleDefinition(id: 'hamstring_right', persianName: 'همسترینگ راست', regionGroup: 'legs'),
    MuscleDefinition(id: 'hamstring_left', persianName: 'همسترینگ چپ', regionGroup: 'legs'),
    MuscleDefinition(id: 'calf_right', persianName: 'ساق پا راست', regionGroup: 'legs'),
    MuscleDefinition(id: 'calf_left', persianName: 'ساق پا چپ', regionGroup: 'legs'),
  ];

  static String nameOf(String muscleId) {
    final canonical = AnatomyCatalog.byId(muscleId);
    if (canonical != null) return canonical.fa;
    for (final m in all) {
      if (m.id == muscleId) return m.persianName;
    }
    return AnatomyCatalog.titleOf(muscleId);
  }
}

/// Parametric elliptical ring cross-section in 3D space
class _RingSpec {
  final double cx;
  final double y;
  final double cz;
  final double rx;
  final double rz;

  const _RingSpec({
    required this.cx,
    required this.y,
    required this.cz,
    required this.rx,
    required this.rz,
  });

  Vec3 pointAt(double phi, {double expand = 0.0}) {
    // phi = 0 is anterior (+Z); phi = pi/2 is anatomical left (+X);
    // phi = pi is posterior (-Z); phi = -pi/2 is anatomical right (-X)
    final sinP = math.sin(phi);
    final cosP = math.cos(phi);
    final x = cx + (rx + expand) * sinP;
    final z = cz + (rz + expand) * cosP;
    return Vec3(x, y, z);
  }

  Vec3 normalAt(double phi) {
    final nx = rz * math.sin(phi);
    final nz = rx * math.cos(phi);
    final len = math.sqrt(nx * nx + nz * nz);
    if (len < 1e-6) return const Vec3(0, 0, 1);
    return Vec3(nx / len, 0, nz / len);
  }
}

class ProjectedFacet {
  final List<Point2D> points;
  final double depth; // larger zRot = closer to viewer
  final double light; // [0.25..1.0] shading factor
  final String? muscleId; // null for anatomical base skin/silhouette shell
  final bool isHead;
  final bool isFaceFeature;

  const ProjectedFacet({
    required this.points,
    required this.depth,
    required this.light,
    this.muscleId,
    this.isHead = false,
    this.isFaceFeature = false,
  });
}

class AnatomyProjection {
  /// Generates all depth-sorted 2D projected facets for the 3D human body & clickable muscles
  /// at any continuous rotation angle [angleDegrees] (0..360) and [bodyType].
  static List<ProjectedFacet> projectAnatomy({
    required double angleDegrees,
    required String? bodyType,
    required double width,
    required double height,
  }) {
    final spec = BodyTypeCatalog.byId(bodyType);
    final rad = angleDegrees * math.pi / 180.0;
    final cosT = math.cos(rad);
    final sinT = math.sin(rad);

    final facets = <ProjectedFacet>[];

    final scaleX = width * 0.44;
    final scaleY = height * 0.46;
    final centerX = width * 0.5;
    final centerY = height * 0.49;

    // Helper to transform a 3D point with Y-axis rotation and subtle weak-perspective
    ({Point2D pt, double zRot}) transform(Vec3 v) {
      final xr = v.x * cosT + v.z * sinT;
      final zr = -v.x * sinT + v.z * cosT;
      final persp = 1.0 / (1.0 - 0.14 * zr);
      return (
        pt: Point2D(
          centerX + xr * persp * scaleX,
          centerY + v.y * persp * scaleY,
        ),
        zRot: zr,
      );
    }

    // Helper to add curved tube quads between two elliptical rings
    void addBand({
      required _RingSpec top,
      required _RingSpec bottom,
      required double phiStart,
      required double phiEnd,
      required int segs,
      double expand = 0.0,
      String? muscleId,
      double depthBias = 0.0,
      bool isHead = false,
      bool isFaceFeature = false,
      int rows = 1,
    }) {
      for (var r = 0; r < rows; r++) {
        final t0 = r / rows;
        final t1 = (r + 1) / rows;
        final rA = _RingSpec(
          cx: top.cx + (bottom.cx - top.cx) * t0,
          y: top.y + (bottom.y - top.y) * t0,
          cz: top.cz + (bottom.cz - top.cz) * t0,
          rx: top.rx + (bottom.rx - top.rx) * t0,
          rz: top.rz + (bottom.rz - top.rz) * t0,
        );
        final rB = _RingSpec(
          cx: top.cx + (bottom.cx - top.cx) * t1,
          y: top.y + (bottom.y - top.y) * t1,
          cz: top.cz + (bottom.cz - top.cz) * t1,
          rx: top.rx + (bottom.rx - top.rx) * t1,
          rz: top.rz + (bottom.rz - top.rz) * t1,
        );

        for (var i = 0; i < segs; i++) {
          final p0 = phiStart + (phiEnd - phiStart) * (i / segs);
          final p1 = phiStart + (phiEnd - phiStart) * ((i + 1) / segs);
          final midP = (p0 + p1) * 0.5;

          final v0 = rA.pointAt(p0, expand: expand);
          final v1 = rA.pointAt(p1, expand: expand);
          final v2 = rB.pointAt(p1, expand: expand);
          final v3 = rB.pointAt(p0, expand: expand);

          // Rotate mid-surface normal to check back-face culling
          final n = rA.normalAt(midP);
          final nzRot = -n.x * sinT + n.z * cosT;
          final nxRot = n.x * cosT + n.z * sinT;

          // Keep slightly past 90 degrees so silhouettes stay crisp
          if (nzRot < -0.06) continue;

          final tr0 = transform(v0);
          final tr1 = transform(v1);
          final tr2 = transform(v2);
          final tr3 = transform(v3);

          final avgZ = (tr0.zRot + tr1.zRot + tr2.zRot + tr3.zRot) * 0.25 + depthBias;

          // Soft directional lighting from front-top-left
          final lightDot = (0.20 * nxRot + 0.85 * nzRot).clamp(-0.2, 1.0);
          final light = (0.45 + 0.55 * math.max(0.0, lightDot)).clamp(0.35, 1.0);

          facets.add(
            ProjectedFacet(
              points: [tr0.pt, tr1.pt, tr2.pt, tr3.pt],
              depth: avgZ,
              light: light,
              muscleId: muscleId,
              isHead: isHead,
              isFaceFeature: isFaceFeature,
            ),
          );
        }
      }
    }

    // 1. HEAD (Ellipsoid slices from y=-0.95 to -0.74)
    const headSlices = [
      (y: -0.95, rx: 0.032, rz: 0.036, cz: 0.004),
      (y: -0.92, rx: 0.072, rz: 0.080, cz: 0.008),
      (y: -0.86, rx: 0.088, rz: 0.098, cz: 0.010),
      (y: -0.80, rx: 0.080, rz: 0.092, cz: 0.012),
      (y: -0.75, rx: 0.056, rz: 0.068, cz: 0.010),
    ];
    for (var i = 0; i < headSlices.length - 1; i++) {
      final a = headSlices[i];
      final b = headSlices[i + 1];
      addBand(
        top: _RingSpec(cx: 0, y: a.y, cz: a.cz, rx: a.rx, rz: a.rz),
        bottom: _RingSpec(cx: 0, y: b.y, cz: b.cz, rx: b.rx, rz: b.rz),
        phiStart: -math.pi,
        phiEnd: math.pi,
        segs: 14,
        isHead: true,
      );
    }
    // Subtle nose/brow visor strip on front (+Z) so front vs back is obvious at every glance
    addBand(
      top: const _RingSpec(cx: 0, y: -0.87, cz: 0.018, rx: 0.089, rz: 0.099),
      bottom: const _RingSpec(cx: 0, y: -0.835, cz: 0.019, rx: 0.087, rz: 0.098),
      phiStart: -0.26 * math.pi,
      phiEnd: 0.26 * math.pi,
      segs: 4,
      depthBias: 0.006,
      isHead: true,
      isFaceFeature: true,
    );

    // 2. NECK & TRAPS BASE
    final neckTop = const _RingSpec(cx: 0, y: -0.755, cz: 0.002, rx: 0.054, rz: 0.058);
    final neckMid = _RingSpec(
      cx: 0,
      y: -0.68,
      cz: -0.002,
      rx: 0.066 * (0.95 + 0.05 * spec.shoulderScale),
      rz: 0.065 * spec.depthScale,
    );
    final shoulderTop = _RingSpec(
      cx: 0,
      y: -0.615,
      cz: 0.0,
      rx: 0.195 * spec.shoulderScale,
      rz: 0.105 * spec.depthScale,
    );

    addBand(
      top: neckTop,
      bottom: neckMid,
      phiStart: -math.pi,
      phiEnd: math.pi,
      segs: 12,
    );
    addBand(
      top: neckMid,
      bottom: shoulderTop,
      phiStart: -math.pi,
      phiEnd: math.pi,
      segs: 12,
    );

    // Clickable Muscle: neck_traps (front collar & rear upper trapezius)
    addBand(
      top: neckMid,
      bottom: shoulderTop,
      phiStart: 0.65 * math.pi,
      phiEnd: 1.35 * math.pi,
      segs: 6,
      rows: 2,
      expand: 0.012,
      depthBias: 0.012,
      muscleId: 'neck_traps',
    );
    addBand(
      top: neckTop,
      bottom: neckMid,
      phiStart: -0.35 * math.pi,
      phiEnd: 0.35 * math.pi,
      segs: 4,
      rows: 2,
      expand: 0.010,
      depthBias: 0.012,
      muscleId: 'neck_traps',
    );

    // 3. TORSO SHELL (Shoulders -> Chest -> Lower Ribs -> Waist -> Hips -> Crotch)
    final chestRing = _RingSpec(
      cx: 0,
      y: -0.49,
      cz: 0.012,
      rx: 0.215 * spec.chestScale,
      rz: 0.125 * spec.depthScale,
    );
    final lowerChestRing = _RingSpec(
      cx: 0,
      y: -0.37,
      cz: 0.008,
      rx: 0.185 * spec.chestScale,
      rz: 0.112 * spec.depthScale,
    );
    final waistRing = _RingSpec(
      cx: 0,
      y: -0.22,
      cz: 0.004,
      rx: 0.162 * spec.waistScale,
      rz: 0.102 * spec.depthScale,
    );
    final hipRing = _RingSpec(
      cx: 0,
      y: -0.07,
      cz: -0.005,
      rx: 0.182 * spec.hipScale,
      rz: 0.115 * spec.depthScale,
    );
    final pelvisBottom = _RingSpec(
      cx: 0,
      y: 0.03,
      cz: -0.010,
      rx: 0.145 * spec.hipScale,
      rz: 0.095 * spec.depthScale,
    );

    final torsoRings = [shoulderTop, chestRing, lowerChestRing, waistRing, hipRing, pelvisBottom];
    for (var i = 0; i < torsoRings.length - 1; i++) {
      addBand(
        top: torsoRings[i],
        bottom: torsoRings[i + 1],
        phiStart: -math.pi,
        phiEnd: math.pi,
        segs: 14,
      );
    }

    // Torso Clickable Muscles:
    // chest_right (viewer left at 0 deg) & chest_left (viewer right at 0 deg)
    addBand(
      top: shoulderTop,
      bottom: lowerChestRing,
      phiStart: -0.44 * math.pi,
      phiEnd: -0.03 * math.pi,
      segs: 4,
      rows: 2,
      expand: 0.014,
      depthBias: 0.012,
      muscleId: 'chest_right',
    );
    addBand(
      top: shoulderTop,
      bottom: lowerChestRing,
      phiStart: 0.03 * math.pi,
      phiEnd: 0.44 * math.pi,
      segs: 4,
      rows: 2,
      expand: 0.014,
      depthBias: 0.012,
      muscleId: 'chest_left',
    );

    // abs (front midsection)
    addBand(
      top: lowerChestRing,
      bottom: hipRing,
      phiStart: -0.25 * math.pi,
      phiEnd: 0.25 * math.pi,
      segs: 4,
      rows: 3,
      expand: 0.013,
      depthBias: 0.012,
      muscleId: 'abs',
    );

    // obliques_right & obliques_left (lateral torso visible cleanly on 45°, 90°, 270°)
    addBand(
      top: lowerChestRing,
      bottom: hipRing,
      phiStart: -0.68 * math.pi,
      phiEnd: -0.28 * math.pi,
      segs: 4,
      rows: 2,
      expand: 0.013,
      depthBias: 0.012,
      muscleId: 'obliques_right',
    );
    addBand(
      top: lowerChestRing,
      bottom: hipRing,
      phiStart: 0.28 * math.pi,
      phiEnd: 0.68 * math.pi,
      segs: 4,
      rows: 2,
      expand: 0.013,
      depthBias: 0.012,
      muscleId: 'obliques_left',
    );

    // upper_back_lats (rear upper torso + side lat sweep)
    addBand(
      top: shoulderTop,
      bottom: lowerChestRing,
      phiStart: 0.56 * math.pi,
      phiEnd: 1.44 * math.pi,
      segs: 8,
      rows: 2,
      expand: 0.014,
      depthBias: 0.012,
      muscleId: 'upper_back_lats',
    );

    // lower_back (lumbar)
    addBand(
      top: lowerChestRing,
      bottom: waistRing,
      phiStart: 0.72 * math.pi,
      phiEnd: 1.28 * math.pi,
      segs: 5,
      rows: 2,
      expand: 0.014,
      depthBias: 0.012,
      muscleId: 'lower_back',
    );

    // glutes (pelvis posterior)
    addBand(
      top: waistRing,
      bottom: pelvisBottom,
      phiStart: 0.68 * math.pi,
      phiEnd: 1.32 * math.pi,
      segs: 6,
      rows: 2,
      expand: 0.015,
      depthBias: 0.012,
      muscleId: 'glutes',
    );

    // 4. ARMS (Left & Right - angled slightly away from body so muscles are easy to tap)
    void buildArm({required bool isRight}) {
      final sign = isRight ? -1.0 : 1.0;
      final suffix = isRight ? 'right' : 'left';

      final shoulderCap = _RingSpec(
        cx: sign * 0.23 * spec.shoulderScale,
        y: -0.61,
        cz: -0.008,
        rx: 0.068 * spec.limbScale,
        rz: 0.072 * spec.limbScale,
      );
      final deltBottom = _RingSpec(
        cx: sign * 0.275 * spec.shoulderScale,
        y: -0.48,
        cz: -0.010,
        rx: 0.064 * spec.limbScale,
        rz: 0.068 * spec.limbScale,
      );
      final midUpperArm = _RingSpec(
        cx: sign * 0.305 * spec.shoulderScale,
        y: -0.35,
        cz: -0.012,
        rx: 0.056 * spec.limbScale,
        rz: 0.060 * spec.limbScale,
      );
      final elbow = _RingSpec(
        cx: sign * 0.325 * spec.shoulderScale,
        y: -0.23,
        cz: -0.014,
        rx: 0.048 * spec.limbScale,
        rz: 0.050 * spec.limbScale,
      );
      final midForearm = _RingSpec(
        cx: sign * 0.348 * spec.shoulderScale,
        y: -0.09,
        cz: 0.010,
        rx: 0.045 * spec.limbScale,
        rz: 0.047 * spec.limbScale,
      );
      final wrist = _RingSpec(
        cx: sign * 0.365 * spec.shoulderScale,
        y: 0.04,
        cz: 0.030,
        rx: 0.029 * spec.limbScale,
        rz: 0.030 * spec.limbScale,
      );
      final handTip = _RingSpec(
        cx: sign * 0.375 * spec.shoulderScale,
        y: 0.125,
        cz: 0.038,
        rx: 0.022,
        rz: 0.038,
      );

      final armRings = [shoulderCap, deltBottom, midUpperArm, elbow, midForearm, wrist, handTip];
      for (var i = 0; i < armRings.length - 1; i++) {
        addBand(
          top: armRings[i],
          bottom: armRings[i + 1],
          phiStart: -math.pi,
          phiEnd: math.pi,
          segs: 10,
        );
      }

      // Shoulder (deltoid) wraps front + outer lateral + rear
      final outerStart = isRight ? -math.pi : 0.0;
      final outerEnd = isRight ? 0.0 : math.pi;
      addBand(
        top: shoulderCap,
        bottom: deltBottom,
        phiStart: outerStart,
        phiEnd: outerEnd,
        segs: 5,
        rows: 2,
        expand: 0.012,
        depthBias: 0.012,
        muscleId: 'shoulder_$suffix',
      );
      // Add slight overlap on front & back shoulder caps
      addBand(
        top: shoulderCap,
        bottom: deltBottom,
        phiStart: isRight ? -0.35 * math.pi : -0.15 * math.pi,
        phiEnd: isRight ? 0.15 * math.pi : 0.35 * math.pi,
        segs: 3,
        expand: 0.011,
        depthBias: 0.011,
        muscleId: 'shoulder_$suffix',
      );

      // Biceps (anterior hemisphere of upper arm)
      addBand(
        top: deltBottom,
        bottom: elbow,
        phiStart: -0.48 * math.pi,
        phiEnd: 0.48 * math.pi,
        segs: 4,
        rows: 2,
        expand: 0.012,
        depthBias: 0.012,
        muscleId: 'biceps_$suffix',
      );

      // Triceps (posterior hemisphere of upper arm)
      addBand(
        top: deltBottom,
        bottom: elbow,
        phiStart: 0.52 * math.pi,
        phiEnd: 1.48 * math.pi,
        segs: 4,
        rows: 2,
        expand: 0.012,
        depthBias: 0.012,
        muscleId: 'triceps_$suffix',
      );

      // Forearm (elbow to wrist, wraps 360°)
      addBand(
        top: elbow,
        bottom: wrist,
        phiStart: -math.pi,
        phiEnd: math.pi,
        segs: 8,
        rows: 2,
        expand: 0.011,
        depthBias: 0.011,
        muscleId: 'forearm_$suffix',
      );
    }

    buildArm(isRight: true);
    buildArm(isRight: false);

    // 5. LEGS (Left & Right - Thighs, Knees, Calves, Feet)
    void buildLeg({required bool isRight}) {
      final sign = isRight ? -1.0 : 1.0;
      final suffix = isRight ? 'right' : 'left';

      final hipTop = _RingSpec(
        cx: sign * 0.105 * spec.hipScale,
        y: -0.02,
        cz: -0.004,
        rx: 0.088 * spec.limbScale,
        rz: 0.096 * spec.limbScale,
      );
      final upperThigh = _RingSpec(
        cx: sign * 0.115 * spec.hipScale,
        y: 0.16,
        cz: 0.005,
        rx: 0.086 * spec.limbScale,
        rz: 0.092 * spec.limbScale,
      );
      final midThigh = _RingSpec(
        cx: sign * 0.115 * spec.hipScale,
        y: 0.33,
        cz: 0.008,
        rx: 0.072 * spec.limbScale,
        rz: 0.078 * spec.limbScale,
      );
      final knee = _RingSpec(
        cx: sign * 0.112 * spec.hipScale,
        y: 0.47,
        cz: 0.010,
        rx: 0.056 * spec.limbScale,
        rz: 0.060 * spec.limbScale,
      );
      final upperCalf = _RingSpec(
        cx: sign * 0.112 * spec.hipScale,
        y: 0.62,
        cz: -0.008,
        rx: 0.062 * spec.limbScale,
        rz: 0.070 * spec.limbScale,
      );
      final lowerCalf = _RingSpec(
        cx: sign * 0.110 * spec.hipScale,
        y: 0.79,
        cz: -0.004,
        rx: 0.042 * spec.limbScale,
        rz: 0.046 * spec.limbScale,
      );
      final ankle = _RingSpec(
        cx: sign * 0.108 * spec.hipScale,
        y: 0.89,
        cz: 0.002,
        rx: 0.032,
        rz: 0.038,
      );
      final footBase = _RingSpec(
        cx: sign * 0.108 * spec.hipScale,
        y: 0.945,
        cz: 0.050,
        rx: 0.040,
        rz: 0.082,
      );

      final legRings = [hipTop, upperThigh, midThigh, knee, upperCalf, lowerCalf, ankle, footBase];
      for (var i = 0; i < legRings.length - 1; i++) {
        addBand(
          top: legRings[i],
          bottom: legRings[i + 1],
          phiStart: -math.pi,
          phiEnd: math.pi,
          segs: 10,
        );
      }

      // Quads (anterior + lateral thigh)
      addBand(
        top: hipTop,
        bottom: knee,
        phiStart: -0.52 * math.pi,
        phiEnd: 0.52 * math.pi,
        segs: 5,
        rows: 3,
        expand: 0.012,
        depthBias: 0.012,
        muscleId: 'quad_$suffix',
      );

      // Hamstrings (posterior thigh)
      addBand(
        top: upperThigh,
        bottom: knee,
        phiStart: 0.55 * math.pi,
        phiEnd: 1.45 * math.pi,
        segs: 5,
        rows: 2,
        expand: 0.012,
        depthBias: 0.012,
        muscleId: 'hamstring_$suffix',
      );

      // Calves (knee to ankle, full wrap)
      addBand(
        top: knee,
        bottom: lowerCalf,
        phiStart: -math.pi,
        phiEnd: math.pi,
        segs: 8,
        rows: 2,
        expand: 0.012,
        depthBias: 0.012,
        muscleId: 'calf_$suffix',
      );
    }

    buildLeg(isRight: true);
    buildLeg(isRight: false);

    // Depth sort: Back-to-front (smaller zRot painted first, larger zRot painted on top)
    facets.sort((a, b) => a.depth.compareTo(b.depth));
    return facets;
  }

  /// Finds the front-most clickable muscle under screen point (tapX, tapY).
  /// Returns muscleId or null if tap did not land on a muscle facet.
  static String? hitTestMuscle({
    required double tapX,
    required double tapY,
    required List<ProjectedFacet> facets,
  }) {
    // Iterate front-to-back (end of sorted list to start)
    for (var i = facets.length - 1; i >= 0; i--) {
      final f = facets[i];
      if (f.muscleId == null) continue;
      if (_pointInPolygon(tapX, tapY, f.points)) {
        return f.muscleId;
      }
    }
    return null;
  }

  static bool _pointInPolygon(double x, double y, List<Point2D> poly) {
    if (poly.length < 3) return false;
    var inside = false;
    for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final xi = poly[i].x;
      final yi = poly[i].y;
      final xj = poly[j].x;
      final yj = poly[j].y;

      final intersect = ((yi > y) != (yj > y)) &&
          (x < (xj - xi) * (y - yi) / ((yj - yi) == 0 ? 1e-9 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  /// Friendly Persian direction label for the current 360-degree angle
  static String angleLabel(double angleDegrees) {
    final normalized = ((angleDegrees % 360) + 360) % 360;
    if (normalized < 30 || normalized >= 330) return 'نمای جلو';
    if (normalized >= 30 && normalized < 70) return 'نیم‌رخ جلو (راست)';
    if (normalized >= 70 && normalized < 115) return 'پهلوی راست';
    if (normalized >= 115 && normalized < 155) return 'نیم‌رخ پشت (راست)';
    if (normalized >= 155 && normalized < 205) return 'نمای پشت';
    if (normalized >= 205 && normalized < 250) return 'نیم‌رخ پشت (چپ)';
    if (normalized >= 250 && normalized < 295) return 'پهلوی چپ';
    return 'نیم‌رخ جلو (چپ)';
  }
}
