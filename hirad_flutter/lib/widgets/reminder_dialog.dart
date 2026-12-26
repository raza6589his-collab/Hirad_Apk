import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/athlete.dart';
import '../theme/app_theme.dart';
import '../utils/validation.dart';

class ReminderDialog extends StatefulWidget {
  final Athlete athlete;

  const ReminderDialog({
    Key? key,
    required this.athlete,
  }) : super(key: key);

  @override
  State<ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<ReminderDialog> {
  late TextEditingController _messageController;
  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _customNoteController = TextEditingController();

  static const String _prefCardKey = 'hirad_saved_card_number';

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController(
      text: widget.athlete.generateRenewalReminderMessage(),
    );
    _loadSavedCardNumber();
  }

  Future<void> _loadSavedCardNumber() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedCard = prefs.getString(_prefCardKey);
      if (savedCard != null && savedCard.isNotEmpty) {
        _cardNumberController.text = savedCard;
        _rebuildMessage();
      }
    } catch (_) {}
  }

  void _rebuildMessage() {
    final card = _cardNumberController.text.trim();
    final note = _customNoteController.text.trim();
    setState(() {
      _messageController.text = widget.athlete.generateRenewalReminderMessage(
        cardNumber: card.isNotEmpty ? card : null,
        customNote: note.isNotEmpty ? note : null,
      );
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _cardNumberController.dispose();
    _customNoteController.dispose();
    super.dispose();
  }

  Future<void> _sendViaWhatsApp() async {
    final cleanMobile = ValidationUtils.cleanMobileForWhatsApp(widget.athlete.mobileNumber);
    final msg = _messageController.text;
    final encoded = Uri.encodeComponent(msg);

    // Save card number for future use if entered
    if (_cardNumberController.text.trim().isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefCardKey, _cardNumberController.text.trim());
      } catch (_) {}
    }

    final nativeUri = Uri.parse('whatsapp://send?phone=$cleanMobile&text=$encoded');
    final webUri = Uri.parse('https://wa.me/$cleanMobile?text=$encoded');

    try {
      if (await canLaunchUrl(nativeUri)) {
        await launchUrl(nativeUri, mode: LaunchMode.externalApplication);
      } else if (await canLaunchUrl(webUri)) {
        await launchUrl(webUri, mode: LaunchMode.externalApplication);
      } else {
        await _copyMessage();
      }
    } catch (_) {
      await _copyMessage();
    }
  }

  Future<void> _sendViaSms() async {
    final cleanMobile = ValidationUtils.toEnglishDigits(widget.athlete.mobileNumber).replaceAll(RegExp(r'\D'), '');
    final msg = _messageController.text;
    final encoded = Uri.encodeComponent(msg);
    final uri = Uri.parse('sms:$cleanMobile?body=$encoded');

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await _copyMessage();
      }
    } catch (_) {
      await _copyMessage();
    }
  }

  Future<void> _copyMessage() async {
    await Clipboard.setData(ClipboardData(text: _messageController.text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('متن یادآوری در حافظه کپی شد. می‌توانید در ایتا، روبیکا یا تلگرام ارسال نمایید ✅'),
          backgroundColor: AppColors.paid,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final a = widget.athlete;

    Color statusColor;
    IconData statusIcon;
    if (a.isExpired) {
      statusColor = AppColors.debt;
      statusIcon = Icons.error_outline;
    } else if (a.isExpiringSoon) {
      statusColor = Colors.orange;
      statusIcon = Icons.hourglass_top;
    } else {
      statusColor = AppColors.paid;
      statusIcon = Icons.verified;
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 620),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.mark_chat_unread, color: AppColors.brand500, size: 24),
                      SizedBox(width: 8),
                      Text(
                        'ارسال یادآوری شهریه',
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

              // Athlete status summary card
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSubtle : Colors.grey[100],
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: statusColor.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(statusIcon, color: statusColor, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.fullName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            '${a.trainingCategory} • ${a.expiryStatusBadgeText}',
                            style: TextStyle(fontSize: 11, color: statusColor, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      ValidationUtils.formatCurrencyToman(a.monthlyFee),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Optional inputs: Card Number & Custom Note
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cardNumberController,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'شماره کارت باشگاه (اختیاری)',
                        hintText: '۶۰۳۷-۹۹...',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => _rebuildMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _customNoteController,
                      decoration: const InputDecoration(
                        labelText: 'پیام اضافه مربی (اختیاری)',
                        hintText: 'مثال: تخفیف تمدید',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => _rebuildMessage(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              const Text(
                'پیش‌نمایش پیام ارسالی (قابل ویرایش):',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
              ),
              const SizedBox(height: 4),

              // Editable Message Preview
              Expanded(
                child: TextField(
                  controller: _messageController,
                  maxLines: null,
                  expands: true,
                  style: const TextStyle(fontSize: 12, height: 1.4),
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 1-Click Action Buttons
              Row(
                children: [
                  // WhatsApp Button
                  Expanded(
                    flex: 4,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                      ),
                      icon: const Icon(Icons.send),
                      label: const Text('ارسال واتساپ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      onPressed: () {
                        _sendViaWhatsApp();
                        Navigator.pop(context);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),

                  // SMS Button
                  Expanded(
                    flex: 3,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brand500,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                      ),
                      icon: const Icon(Icons.sms),
                      label: const Text('پیامک', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      onPressed: () {
                        _sendViaSms();
                        Navigator.pop(context);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Copy Button
                  IconButton(
                    icon: const Icon(Icons.copy, color: AppColors.paid),
                    tooltip: 'کپی در کلیپ‌بورد',
                    style: IconButton.styleFrom(
                      padding: const EdgeInsets.all(12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        side: const BorderSide(color: AppColors.paid),
                      ),
                    ),
                    onPressed: _copyMessage,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
