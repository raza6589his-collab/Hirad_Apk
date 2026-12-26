import 'package:flutter/material.dart';
import 'package:confetti/confetti.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/athlete.dart';
import '../data/athlete_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar.dart';
import '../widgets/alphabet_quick_index.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/backup_dialog.dart';
import '../widgets/reminder_dialog.dart';
import '../widgets/jalali_date_picker_dialog.dart';
import '../utils/validation.dart';
import '../utils/jalali.dart';
import 'athlete_profile_screen.dart';
import 'registration_form_screen.dart';

class AthleteListScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final bool isDarkMode;

  const AthleteListScreen({
    super.key,
    required this.onToggleTheme,
    required this.isDarkMode,
  });

  @override
  State<AthleteListScreen> createState() => _AthleteListScreenState();
}

class _AthleteListScreenState extends State<AthleteListScreen> {
  final AthleteRepository _repository = AthleteRepository();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  late final ConfettiController _confettiController;

  List<Athlete> _allAthletes = [];
  String _searchQuery = '';
  String _filterMode = 'all'; // 'all', 'debt', 'paid'
  String _sortMode = 'name-asc';
  bool _isSearchExpanded = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 2));
    _loadAthletes();

    // Check for update notification
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkUpdateNotification();
    });
  }

  void _checkUpdateNotification() async {
    // Show new version notification to the coach once per version
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasSeen = prefs.getBool('hirad_seen_v1_5_update') ?? false;
      if (!hasSeen && mounted) {
        await prefs.setBool('hirad_seen_v1_5_update', true);
        _showUpdateNotificationDialog();
      }
    } catch (_) {
      // Safe fallback
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _loadAthletes() async {
    setState(() => _isLoading = true);
    final data = await _repository.getAthletes();
    setState(() {
      _allAthletes = data;
      _isLoading = false;
    });

    if (data.isEmpty) {
      _checkAutoBackupRecovery();
    }
  }

  Future<void> _checkAutoBackupRecovery() async {
    final autoBackup = await _repository.checkAutoBackup();
    if (autoBackup != null && autoBackup.isNotEmpty && mounted) {
      showDialog(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
            title: Row(
              children: const [
                Icon(Icons.restore_page, color: AppColors.paid, size: 26),
                SizedBox(width: 8),
                Text('بازیابی خودکار سوابق', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            content: Text(
              'یک نسخه پشتیبان حاوی ${ValidationUtils.toPersianDigits(autoBackup.length)} ورزشکار از قبل در حافظه دستگاه یافت شد.\n\nآیا مایلید اطلاعات ورزشکاران و سوابق آن‌ها بازیابی شوند؟',
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
            actions: [
              TextButton(
                child: const Text('انصراف / بعداً'),
                onPressed: () => Navigator.pop(ctx),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.paid,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.check_circle),
                label: const Text('بازیابی اطلاعات'),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _repository.restoreFromAutoBackup();
                  _confettiController.play();
                  _loadAthletes();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('اطلاعات ${ValidationUtils.toPersianDigits(autoBackup.length)} ورزشکار بازیابی شد ✅'),
                        backgroundColor: AppColors.paid,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      );
    }
  }

  void _openBackupDialog() {
    showDialog(
      context: context,
      builder: (ctx) => BackupDialog(
        repository: _repository,
        athletes: _allAthletes,
        onRestored: () {
          _confettiController.play();
          _loadAthletes();
        },
      ),
    );
  }

  List<Athlete> get _filteredAthletes {
    return _allAthletes.where((ath) {
      if (_filterMode == 'debt' && !ath.hasDebt) return false;
      if (_filterMode == 'paid' && ath.hasDebt) return false;
      if (_filterMode == 'expiring' && !(ath.isExpired || ath.isExpiringSoon)) return false;

      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      return ath.fullName.toLowerCase().contains(q) ||
          ath.mobileNumber.contains(q) ||
          ath.nationalCode.contains(q);
    }).toList()
      ..sort((a, b) {
        if (_sortMode == 'name-asc') return ValidationUtils.persianCompare(a.fullName, b.fullName);
        if (_sortMode == 'name-desc') return ValidationUtils.persianCompare(b.fullName, a.fullName);
        if (_sortMode == 'debt-first') {
          return (b.tuitionUnpaid ?? 0).compareTo(a.tuitionUnpaid ?? 0);
        }
        return b.registrationDateJalali.compareTo(a.registrationDateJalali);
      });
  }

  List<String> get _availableLetters {
    if (_sortMode != 'name-asc') return [];
    final set = <String>{};
    for (final a in _filteredAthletes) {
      var first = a.firstName.trim().isNotEmpty ? a.firstName.trim()[0] : 'سایر';
      if (first == 'آ') first = 'ا';
      set.add(first);
    }
    return set.toList()..sort(ValidationUtils.persianCompare);
  }

  void _scrollToLetter(String letter) {
    final idx = _filteredAthletes.indexWhere((a) {
      var f = a.firstName.trim().isNotEmpty ? a.firstName.trim()[0] : '';
      if (f == 'آ') f = 'ا';
      return f == letter;
    });
    if (idx != -1 && _scrollController.hasClients) {
      _scrollController.animateTo(
        idx * 74.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _openAddModal() async {
    final result = await showModalBottomSheet<Athlete>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const RegistrationFormScreen(),
    );

    if (result != null) {
      await _repository.addAthlete(result);
      _confettiController.play();
      _loadAthletes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${result.fullName} با موفقیت ثبت شد'),
            backgroundColor: AppColors.paid,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showQuickAttendanceDialog() {
    final natController = TextEditingController();
    Athlete? matched;
    String feedback = '';
    String selectedDate = JalaliUtils.getTodayJalali().formatted;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final now = DateTime.now();
          final timeStr =
              '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
              title: Row(
                children: const [
                  Icon(Icons.how_to_reg, color: AppColors.paid, size: 24),
                  SizedBox(width: 8),
                  Text('ثبت سریع حضور ورزشکار', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'کد ملی ۱۰ رقمی ورزشکار را برای ثبت فوری ورود وارد کنید:',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: natController,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 2),
                    decoration: const InputDecoration(
                      hintText: '0012345679',
                      prefixIcon: Icon(Icons.credit_card),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) {
                      final clean = ValidationUtils.toEnglishDigits(val).trim();
                      if (clean.length >= 10) {
                        final found = _allAthletes.firstWhere(
                          (a) => ValidationUtils.toEnglishDigits(a.nationalCode).trim() == clean,
                          orElse: () => Athlete(
                            id: '',
                            firstName: '',
                            lastName: '',
                            mobileNumber: '',
                            nationalCode: '',
                            birthDateJalali: '',
                            registrationDateJalali: '',
                            trainingCategory: '',
                            tuitionPaid: 0,
                            lastUpdated: DateTime.now(),
                          ),
                        );
                        setDialogState(() {
                          matched = found.id.isNotEmpty ? found : null;
                          feedback = found.id.isEmpty ? 'ورزشکاری با این کد ملی یافت نشد' : '';
                        });
                      } else {
                        setDialogState(() {
                          matched = null;
                          feedback = '';
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  if (matched != null) ...[
                    Builder(
                      builder: (context) {
                        final maxSession = matched!.attendances.isEmpty
                            ? 0
                            : matched!.attendances.map((a) => a.sessionNumber).reduce((a, b) => a > b ? a : b);
                        final nextSession = maxSession + 1;
                        final cycleSessions = matched!.currentPeriodSessionsCount + 1;
                        final isPackage = matched!.feeModel == 'package_12';
                        final isPerSession = matched!.feeModel == 'per_session';

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkSubtle : Colors.grey[100],
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.paid.withOpacity(0.3)),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  AthleteAvatar(
                                    firstName: matched!.firstName,
                                    lastName: matched!.lastName,
                                    size: AvatarSize.sm,
                                    heroTag: 'quick-att-${matched!.id}',
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          matched!.fullName,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                        ),
                                        Text(
                                          '${matched!.trainingCategory} • ${matched!.mobileNumber}',
                                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // Date selection button for attendance
                              InkWell(
                                onTap: () async {
                                  final picked = await showDialog<String>(
                                    context: context,
                                    builder: (c) => JalaliDatePickerDialog(
                                      initialDate: selectedDate,
                                      title: 'انتخاب تاریخ حضور',
                                    ),
                                  );
                                  if (picked != null) {
                                    setDialogState(() {
                                      selectedDate = picked;
                                    });
                                  }
                                },
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isDark ? AppColors.darkCard : Colors.white,
                                    borderRadius: BorderRadius.circular(AppRadius.sm),
                                    border: Border.all(color: Colors.grey.withOpacity(0.3)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.event_available, size: 16, color: AppColors.brand500),
                                      const SizedBox(width: 8),
                                      Text(
                                        'تاریخ: ${ValidationUtils.toPersianDigits(selectedDate)}',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                      const Spacer(),
                                      const Text(
                                        'تغییر تاریخ',
                                        style: TextStyle(fontSize: 11, color: AppColors.brand500, fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.arrow_drop_down, size: 16, color: AppColors.brand500),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    isPackage
                                        ? 'جلسه ${ValidationUtils.toPersianDigits(cycleSessions)} از ${ValidationUtils.toPersianDigits(matched!.sessionPackageLimit)} دوره'
                                        : 'جلسه ${ValidationUtils.toPersianDigits(cycleSessions)} دوره',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: matched!.isSessionLimitReached ? AppColors.debt : AppColors.paid,
                                    ),
                                  ),
                                  Text(
                                    isPerSession
                                        ? 'شهریه: ${ValidationUtils.formatCurrencyToman(cycleSessions * matched!.perSessionRate)}'
                                        : (matched!.hasDebt
                                            ? 'بدهی: ${ValidationUtils.formatCurrencyToman(matched!.tuitionUnpaid)}'
                                            : 'شهریه تسویه'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: (isPerSession || matched!.hasDebt) ? AppColors.debt : AppColors.paid,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.paid,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.check_circle),
                                  label: Text('ثبت ورود برای ${ValidationUtils.toPersianDigits(selectedDate)}'),
                                  onPressed: () async {
                                    final record = AttendanceRecord(
                                      id: 'att-${DateTime.now().millisecondsSinceEpoch}',
                                      date: selectedDate,
                                      time: timeStr,
                                      sessionNumber: nextSession,
                                    );
                                    final updated = matched!.copyWith(
                                      attendances: [record, ...matched!.attendances],
                                      lastUpdated: DateTime.now(),
                                    );
                                    await _repository.updateAthlete(updated);
                                    _confettiController.play();
                                    _loadAthletes();
                                    if (mounted) {
                                      Navigator.pop(ctx);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'ورود ${matched!.fullName} برای تاریخ ${ValidationUtils.toPersianDigits(selectedDate)} (جلسه $nextSession) ثبت شد ✅',
                                          ),
                                          backgroundColor: AppColors.paid,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ] else if (feedback.isNotEmpty) ...[
                    Text(
                      feedback,
                      style: const TextStyle(fontSize: 12, color: AppColors.debt, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  child: const Text('بستن'),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showUpdateNotificationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
          title: Row(
            children: const [
              Icon(Icons.upgrade, color: AppColors.brand500, size: 24),
              SizedBox(width: 8),
              Text('بروزرسانی نسخه ۱.۵.۰ هیراد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: const [
                Text(
                  'نسخه جدید اپلیکیشن باشگاه هیراد (v1.5.0) با بازطراحی کامل آناتومی سه‌بعدی آماده است:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 10),
                Text('🧬 اطلس علمی سه‌بعدی آناتومی (۱۸۰ ساختار مجزا، آفلاین و بدون نیاز به اینترنت)'),
                SizedBox(height: 6),
                Text('🩻 نمایش چندلایه: عضلات سطحی، عضلات عمقی و اسکلت/تاندون و رباط‌ها'),
                SizedBox(height: 6),
                Text('🎛️ شخصی‌سازی تناسبات بدن، حجم عضلات، قفل تقارن و کانتور پایه زنانه CC0'),
                SizedBox(height: 6),
                Text('🎨 حفظ کامل وضعیت‌های چهاررنگ و سوابق ورزشکاران قبلی بدون حذف'),
                SizedBox(height: 6),
                Text('🔴 هشدار پرداخت شهریه، ثبت جلسات حضور، پشتیبان‌گیری و بازیابی کامل'),
                SizedBox(height: 10),
                Text(
                  '💡 نکته مهم: برای حفظ تمام اطلاعات، فایل نصبی جدید را بدون حذف نسخه قبلی نصب نمایید (Update). همچنین قبل از نصب می‌توانید با دکمه پشتیبان‌گیری، نسخه کپی تهیه کنید.',
                  style: TextStyle(fontSize: 11, color: AppColors.brand600, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              child: const Text('بعداً'),
              onPressed: () => Navigator.pop(ctx),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brand500,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.download),
              label: const Text('دانلود نسخه جدید (APK)'),
              onPressed: () async {
                Navigator.pop(ctx);
                final uri = Uri.parse('https://github.com/raza6589his-collab/Hirad_Apk/releases/latest');
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(Athlete athlete) {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: const Text('حذف ورزشکار', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Text('آیا از حذف پرونده ${athlete.fullName} اطمینان دارید؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.debt,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await _repository.deleteAthlete(athlete.id);
                _loadAthletes();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('پرونده ${athlete.fullName} حذف شد'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDarkMode;
    final filtered = _filteredAthletes;
    final letters = _availableLetters;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  color: const Color(0xFF0F172A),
                  border: Border.all(color: AppColors.brand500.withOpacity(0.3)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  width: 38,
                  height: 38,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, stack) => const Icon(Icons.fitness_center, color: Colors.white, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'باشگاه هیراد',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.brand500.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: AppColors.brand500.withOpacity(0.3)),
                        ),
                        child: const Text(
                          'مربی: عبداللهی',
                          style: TextStyle(
                            color: AppColors.brand600,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${ValidationUtils.toPersianDigits(_allAthletes.length)} ورزشکار ثبت شده',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            // Backup & Restore Button
            IconButton(
              icon: const Icon(Icons.settings_backup_restore, color: AppColors.brand500),
              tooltip: 'پشتیبان‌گیری و بازیابی اطلاعات',
              onPressed: _openBackupDialog,
            ),
            // Quick Attendance Button
            IconButton(
              icon: const Icon(Icons.how_to_reg, color: AppColors.paid),
              tooltip: 'ثبت سریع حضور با کد ملی',
              onPressed: _showQuickAttendanceDialog,
            ),
            // Update Notification Bell
            IconButton(
              icon: const Icon(Icons.notifications_active, color: AppColors.brand500),
              tooltip: 'اعلان نسخه جدید برنامه',
              onPressed: _showUpdateNotificationDialog,
            ),
            // Search button
            IconButton(
              icon: Icon(_isSearchExpanded ? Icons.close : Icons.search),
              onPressed: () {
                setState(() {
                  _isSearchExpanded = !_isSearchExpanded;
                  if (!_isSearchExpanded) {
                    _searchController.clear();
                    _searchQuery = '';
                  }
                });
              },
            ),
            // Sort button
            IconButton(
              icon: const Icon(Icons.sort),
              tooltip: 'مرتب‌سازی',
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  builder: (ctx) => Directionality(
                    textDirection: TextDirection.rtl,
                    child: SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.sort_by_alpha),
                            title: const Text('الفبا (الف تا ی)'),
                            selected: _sortMode == 'name-asc',
                            onTap: () {
                              setState(() => _sortMode = 'name-asc');
                              Navigator.pop(ctx);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.sort_by_alpha),
                            title: const Text('الفبا (ی تا الف)'),
                            selected: _sortMode == 'name-desc',
                            onTap: () {
                              setState(() => _sortMode = 'name-desc');
                              Navigator.pop(ctx);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.money_off),
                            title: const Text('ابتدا بدهکاران'),
                            selected: _sortMode == 'debt-first',
                            onTap: () {
                              setState(() => _sortMode = 'debt-first');
                              Navigator.pop(ctx);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            // Theme toggle button
            ThemeToggleButton(
              isDark: widget.isDarkMode,
              onToggle: widget.onToggleTheme,
            ),
          ],
        ),
        body: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _loadAthletes,
              color: AppColors.brand500,
              child: Column(
                children: [
                  // Live Search Input (if expanded)
                  if (_isSearchExpanded)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'جستجو بر اساس نام، موبایل یا کد ملی...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),
                    ),

                  // Filter Chips Row
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('all', 'همه (${ValidationUtils.toPersianDigits(_allAthletes.length)})'),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            'expiring',
                            'سررسید / منقضی (${ValidationUtils.toPersianDigits(_allAthletes.where((a) => a.isExpired || a.isExpiringSoon).length)})',
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            'debt',
                            'دارای بدهی (${ValidationUtils.toPersianDigits(_allAthletes.where((a) => a.hasDebt).length)})',
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip('paid', 'تسویه کامل'),
                        ],
                      ),
                    ),
                  ),

                  // Athlete List / Empty State
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : filtered.isEmpty
                            ? _buildEmptyState()
                            : Stack(
                                children: [
                                  ListView.separated(
                                    controller: _scrollController,
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, __) => Divider(
                                      height: 1,
                                      indent: 72,
                                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                                    ),
                                    itemBuilder: (ctx, index) {
                                      final athlete = filtered[index];
                                      return _buildAthleteRow(athlete);
                                    },
                                  ),
                                  // Alphabet quick-index bar (if name-asc)
                                  if (letters.length > 1)
                                    Positioned(
                                      top: 10,
                                      bottom: 10,
                                      right: 0,
                                      child: AlphabetQuickIndex(
                                        letters: letters,
                                        onLetterSelected: _scrollToLetter,
                                      ),
                                    ),
                                ],
                              ),
                  ),
                ],
              ),
            ),

            // Confetti
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                colors: const [
                  AppColors.brand500,
                  AppColors.paid,
                  Colors.blue,
                  Colors.amber,
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          backgroundColor: AppColors.brand500,
          foregroundColor: Colors.white,
          onPressed: _openAddModal,
          tooltip: 'افزودن ورزشکار',
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String mode, String label) {
    final isSelected = _filterMode == mode;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.brand500,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : null,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _filterMode = mode),
    );
  }

  Widget _buildAthleteRow(Athlete athlete) {
    final isDark = widget.isDarkMode;
    final heroTag = 'avatar-${athlete.id}';

    return Dismissible(
      key: Key(athlete.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        color: AppColors.debt,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (dir) async {
        _confirmDelete(athlete);
        return false;
      },
              // Athlete List Row Content
      child: InkWell(
        onTap: () async {
          await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (ctx) => AthleteProfileScreen(athleteId: athlete.id),
            ),
          );
          _loadAthletes();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Avatar
              AthleteAvatar(
                firstName: athlete.firstName,
                lastName: athlete.lastName,
                photoPath: athlete.photoPath,
                size: AvatarSize.md,
                heroTag: heroTag,
                hasDebt: athlete.hasDebt,
                needsPaymentAlert: athlete.needsTuitionPayment,
                showStatusBadge: true,
              ),
              const SizedBox(width: 14),

              // Full Name & Secondary info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            athlete.fullName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (athlete.needsTuitionPayment) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'نیاز به پرداخت یا تمدید شهریه',
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFEF4444).withOpacity(0.45),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: athlete.hasDebt ? AppColors.debt : AppColors.paid,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (athlete.hasDebt)
                          Text(
                            'بدهی: ${ValidationUtils.formatCurrencyToman(athlete.tuitionUnpaid)}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.debt,
                            ),
                          )
                        else
                          const Text(
                            'تسویه کامل',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.paid,
                            ),
                          ),
                        const SizedBox(width: 6),
                        Text('•', style: TextStyle(color: Colors.grey[500])),
                        const SizedBox(width: 6),
                        Text(
                          ValidationUtils.toPersianDigits(athlete.mobileNumber),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Trailing section: Expiry status badge, Session count, category & reminder icon
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Expiry status badge or registration date
                      if (athlete.isExpired)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.debt.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: AppColors.debt.withOpacity(0.4)),
                          ),
                          child: const Text(
                            'منقضی شده',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: AppColors.debt,
                            ),
                          ),
                        )
                      else if (athlete.isExpiringSoon)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: Colors.orange.withOpacity(0.4)),
                          ),
                          child: Text(
                            athlete.expiryStatusBadgeText,
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange,
                            ),
                          ),
                        )
                      else
                        Text(
                          ValidationUtils.toPersianDigits(
                            athlete.registrationDateJalali.split('/').skip(1).join('/'),
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (athlete.attendances.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: (athlete.isSessionLimitReached ? AppColors.debt : AppColors.paid).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Text(
                                athlete.feeModel == 'package_12'
                                    ? '${ValidationUtils.toPersianDigits(athlete.currentPeriodSessionsCount)}/${ValidationUtils.toPersianDigits(athlete.sessionPackageLimit)} جلسه'
                                    : '${ValidationUtils.toPersianDigits(athlete.currentPeriodSessionsCount)} جلسه',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: athlete.isSessionLimitReached ? AppColors.debt : AppColors.paid,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkSubtle : Colors.grey[200],
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              athlete.trainingCategory.split(' ').first,
                              style: TextStyle(
                                fontSize: 10,
                                color: isDark ? Colors.grey[300] : Colors.grey[700],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                  // Direct 1-Click Reminder button
                  IconButton(
                    icon: Icon(
                      Icons.mark_chat_unread_outlined,
                      size: 20,
                      color: athlete.isExpired
                          ? AppColors.debt
                          : (athlete.isExpiringSoon ? Colors.orange : AppColors.brand500),
                    ),
                    tooltip: 'ارسال یادآوری تمدید شهریه',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => ReminderDialog(athlete: athlete),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.brand500.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.fitness_center, size: 40, color: AppColors.brand500),
            ),
            const SizedBox(height: 16),
            const Text(
              'هنوز ورزشکاری ثبت نشده است',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'با زدن دکمه «ثبت اولین ورزشکار» شروع کنید',
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brand500,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('ثبت اولین ورزشکار', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: _openAddModal,
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                  ),
                  icon: const Icon(Icons.settings_backup_restore, color: AppColors.paid),
                  label: const Text('بازیابی اطلاعات', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: _openBackupDialog,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
