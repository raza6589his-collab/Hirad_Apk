import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/anatomy_geometry.dart';

/// Faint-by-default summary strip displaying athlete body type & muscle status info
/// at the top of pages. Tapping turns it crisp, vivid, and fully clear (opacity 1.0).
class BodyInfoTopBanner extends StatefulWidget {
  final String? bodyType;
  final Map<String, String> muscleAssessments;
  final String? bodyNote;

  const BodyInfoTopBanner({
    super.key,
    required this.bodyType,
    required this.muscleAssessments,
    this.bodyNote,
  });

  @override
  State<BodyInfoTopBanner> createState() => _BodyInfoTopBannerState();
}

class _BodyInfoTopBannerState extends State<BodyInfoTopBanner> {
  bool _isClear = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasAnyData = (widget.bodyType != null && widget.bodyType!.isNotEmpty) ||
        widget.muscleAssessments.isNotEmpty ||
        (widget.bodyNote != null && widget.bodyNote!.trim().isNotEmpty);

    // Group muscle Persian names by status color
    final grouped = <String, List<String>>{
      MuscleStatusCatalog.injured: [],
      MuscleStatusCatalog.weak: [],
      MuscleStatusCatalog.needsVolume: [],
      MuscleStatusCatalog.strong: [],
    };
    widget.muscleAssessments.forEach((muscleId, status) {
      if (grouped.containsKey(status)) {
        grouped[status]!.add(AnatomyMuscles.nameOf(muscleId));
      }
    });

    final bodyTypeTitle = BodyTypeCatalog.titleOf(widget.bodyType);

    return GestureDetector(
      onTap: () => setState(() => _isClear = !_isClear),
      child: AnimatedOpacity(
        opacity: _isClear ? 1.0 : 0.30,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _isClear
                ? (isDark ? AppColors.darkSubtle : AppColors.brand50.withOpacity(0.85))
                : (isDark ? AppColors.darkCard.withOpacity(0.5) : Colors.grey[100]),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: _isClear
                  ? AppColors.brand500.withOpacity(0.5)
                  : (isDark ? AppColors.darkBorder : Colors.grey[300]!),
              width: _isClear ? 1.4 : 1.0,
            ),
            boxShadow: _isClear
                ? [
                    BoxShadow(
                      color: AppColors.brand500.withOpacity(0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    )
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isClear ? Icons.visibility : Icons.accessibility_new,
                        size: 15,
                        color: _isClear ? AppColors.brand500 : Colors.grey,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'خلاصه وضعیت بدنی و آناتومی ورزشکار',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _isClear
                              ? (isDark ? Colors.white : const Color(0xFF0F172A))
                              : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _isClear ? 'شفاف ✓ (کلیک برای محو)' : 'برای شفاف شدن کلیک کنید',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: _isClear ? AppColors.brand600 : Colors.grey[500],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (!hasAnyData)
                Text(
                  'تیپ بدنی و نقاط عضلانی هنوز مشخص نشده است؛ از بخش «مشخصات فردی» تعیین نمایید.',
                  style: TextStyle(
                    fontSize: 11,
                    color: _isClear
                        ? (isDark ? Colors.grey[200] : Colors.grey[800])
                        : Colors.grey[600],
                  ),
                )
              else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (widget.bodyType != null && widget.bodyType!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.brand500.withOpacity(_isClear ? 0.16 : 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(
                            color: AppColors.brand500.withOpacity(_isClear ? 0.45 : 0.2),
                          ),
                        ),
                        child: Text(
                          'تیپ بدنی: $bodyTypeTitle',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _isClear
                                ? (isDark ? AppColors.brand100 : AppColors.brand700)
                                : Colors.grey[700],
                          ),
                        ),
                      ),
                    ...MuscleStatusCatalog.all.map((statusSpec) {
                      final names = grouped[statusSpec.id] ?? [];
                      if (names.isEmpty) return const SizedBox.shrink();
                      final c = Color(statusSpec.colorValue);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: c.withOpacity(_isClear ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: c.withOpacity(_isClear ? 0.5 : 0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '${statusSpec.shortTitle}: ${names.join('، ')}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: _isClear
                                      ? (isDark ? Colors.white : const Color(0xFF0F172A))
                                      : Colors.grey[700],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
                if (widget.bodyNote != null && widget.bodyNote!.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    'توضیحات بدنی: ${widget.bodyNote}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _isClear
                          ? (isDark ? Colors.grey[200] : Colors.grey[800])
                          : Colors.grey[600],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
