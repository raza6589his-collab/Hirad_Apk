import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/athlete_repository.dart';
import '../models/athlete.dart';
import '../theme/app_theme.dart';
import '../utils/validation.dart';

class BackupDialog extends StatefulWidget {
  final AthleteRepository repository;
  final List<Athlete> athletes;
  final VoidCallback onRestored;

  const BackupDialog({
    Key? key,
    required this.repository,
    required this.athletes,
    required this.onRestored,
  }) : super(key: key);

  @override
  State<BackupDialog> createState() => _BackupDialogState();
}

class _BackupDialogState extends State<BackupDialog> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _restoreJsonController = TextEditingController();

  bool _isMergeMode = true;
  BackupValidationResult? _validationResult;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _restoreJsonController.dispose();
    super.dispose();
  }

  void _onRestoreTextChanged(String text) {
    if (text.trim().isEmpty) {
      setState(() => _validationResult = null);
      return;
    }
    final res = widget.repository.validateBackupJson(text);
    setState(() => _validationResult = res);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.isNotEmpty) {
      _restoreJsonController.text = data.text!;
      _onRestoreTextChanged(data.text!);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('حافظه موقت (کلیپ‌بورد) خالی است.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _copyBackupToClipboard() async {
    final jsonStr = widget.repository.generateBackupJson(widget.athletes);
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'کد پشتیبان حاوی ${ValidationUtils.toPersianDigits(widget.athletes.length)} ورزشکار در حافظه کپی شد ✅',
          ),
          backgroundColor: AppColors.paid,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _shareToWhatsApp() async {
    final jsonStr = widget.repository.generateBackupJson(widget.athletes);
    final summary =
        'پشتیبان اطلاعات باشگاه هیراد (${ValidationUtils.toPersianDigits(widget.athletes.length)} ورزشکار):\n\n$jsonStr';
    final uri = Uri.parse('whatsapp://send?text=${Uri.encodeComponent(summary)}');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        await _copyBackupToClipboard();
      }
    } catch (_) {
      await _copyBackupToClipboard();
    }
  }

  Future<void> _executeRestore() async {
    final text = _restoreJsonController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isProcessing = true);
    final result = await widget.repository.restoreBackup(text, mergeMode: _isMergeMode);
    setState(() => _isProcessing = false);

    if (mounted) {
      if (result.success) {
        widget.onRestored();
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: AppColors.paid,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: AppColors.debt,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final totalPayments = widget.athletes.fold<int>(0, (sum, a) => sum + a.payments.length);
    final totalAttendances = widget.athletes.fold<int>(0, (sum, a) => sum + a.attendances.length);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 600),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.settings_backup_restore, color: AppColors.brand500, size: 26),
                      SizedBox(width: 8),
                      Text(
                        'پشتیبان‌گیری و بازیابی اطلاعات',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Tabs
              TabBar(
                controller: _tabController,
                labelColor: AppColors.brand500,
                unselectedLabelColor: isDark ? Colors.grey[400] : Colors.grey[600],
                indicatorColor: AppColors.brand500,
                indicatorWeight: 3,
                tabs: const [
                  Tab(icon: Icon(Icons.cloud_upload_outlined, size: 20), text: 'پشتیبان‌گیری (خروجی)'),
                  Tab(icon: Icon(Icons.cloud_download_outlined, size: 20), text: 'بازیابی اطلاعات (ورودی)'),
                ],
              ),
              const SizedBox(height: 12),

              // Tab views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Export / Backup
                    _buildExportTab(isDark, totalPayments, totalAttendances),

                    // Tab 2: Import / Restore
                    _buildImportTab(isDark),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExportTab(bool isDark, int totalPayments, int totalAttendances) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSubtle : Colors.grey[100],
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.brand500.withOpacity(0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '📊 آمار داده‌های آماده ذخیره‌سازی:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatPill('ورزشکاران', widget.athletes.length),
                    _buildStatPill('سوابق مالی', totalPayments),
                    _buildStatPill('جلسات حضور', totalAttendances),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.brand500.withOpacity(0.08),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.brand500.withOpacity(0.3)),
            ),
            child: Row(
              children: const [
                Icon(Icons.shield_outlined, color: AppColors.brand500, size: 24),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'جهت جلوگیری از پاک شدن اطلاعات هنگام ارتقا، حذف برنامه یا تعویض گوشی، با زدن دکمه زیر کد پشتیبان را کپی کرده و در واتساپ یا یادداشت گوشی ذخیره کنید.',
                    style: TextStyle(fontSize: 12, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brand500,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
            icon: const Icon(Icons.copy),
            label: const Text('کپی کد پشتیبان در کلیپ‌بورد', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: widget.athletes.isEmpty ? null : _copyBackupToClipboard,
          ),
          const SizedBox(height: 10),

          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
            icon: const Icon(Icons.share, color: AppColors.paid),
            label: const Text('اشتراک‌گذاری در واتساپ / پیام‌رسان', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: widget.athletes.isEmpty ? null : _shareToWhatsApp,
          ),
        ],
      ),
    );
  }

  Widget _buildImportTab(bool isDark) {
    final isValid = _validationResult?.isValid == true;
    final hasError = _validationResult?.isValid == false;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'کد پشتیبان را در کادر زیر قرار دهید:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              TextButton.icon(
                icon: const Icon(Icons.paste, size: 16),
                label: const Text('چسباندن از کلیپ‌بورد', style: TextStyle(fontSize: 11)),
                onPressed: _pasteFromClipboard,
              ),
            ],
          ),
          const SizedBox(height: 6),

          TextField(
            controller: _restoreJsonController,
            maxLines: 4,
            style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
            decoration: InputDecoration(
              hintText: 'متن پشتیبان (JSON) را اینجا بچسبانید...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              contentPadding: const EdgeInsets.all(12),
            ),
            onChanged: _onRestoreTextChanged,
          ),
          const SizedBox(height: 10),

          // Validation preview card
          if (isValid) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.paid.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.paid.withOpacity(0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: AppColors.paid, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'فایل معتبر است: شامل ${ValidationUtils.toPersianDigits(_validationResult!.data!.athletes.length)} ورزشکار، ${ValidationUtils.toPersianDigits(_validationResult!.data!.totalPayments)} پرداخت و ${ValidationUtils.toPersianDigits(_validationResult!.data!.totalAttendances)} جلسه.',
                      style: const TextStyle(fontSize: 11, color: AppColors.paid, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (hasError) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.debt.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.debt.withOpacity(0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.debt, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _validationResult!.error ?? 'فرمت داده نامعتبر است',
                      style: const TextStyle(fontSize: 11, color: AppColors.debt, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Merge vs Replace mode
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSubtle : Colors.grey[100],
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              children: [
                RadioListTile<bool>(
                  value: true,
                  groupValue: _isMergeMode,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: AppColors.brand500,
                  title: const Text('ادغام هوشمند (توصیه می‌شود)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  subtitle: const Text('حفظ ورزشکاران فعلی و افزودن موارد جدید بدون تکراری شدن', style: TextStyle(fontSize: 10)),
                  onChanged: (v) => setState(() => _isMergeMode = v ?? true),
                ),
                RadioListTile<bool>(
                  value: false,
                  groupValue: _isMergeMode,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: AppColors.debt,
                  title: const Text('جایگزینی کامل (Overwrite)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  subtitle: const Text('حذف تمامی اطلاعات فعلی و بارگذاری دقیق نسخه پشتیبان', style: TextStyle(fontSize: 10)),
                  onChanged: (v) => setState(() => _isMergeMode = v ?? false),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _isMergeMode ? AppColors.paid : AppColors.debt,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
            icon: _isProcessing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.cloud_download),
            label: Text(
              _isProcessing ? 'در حال بازیابی...' : 'تأیید و اجرای بازیابی اطلاعات',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: (isValid && !_isProcessing) ? _executeRestore : null,
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill(String title, int count) {
    return Column(
      children: [
        Text(
          ValidationUtils.toPersianDigits(count),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.brand600),
        ),
        Text(
          title,
          style: const TextStyle(fontSize: 10, color: Colors.grey),
        ),
      ],
    );
  }
}
