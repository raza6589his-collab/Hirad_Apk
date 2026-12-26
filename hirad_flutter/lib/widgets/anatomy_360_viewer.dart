import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../anatomy/catalog.dart';
import '../anatomy/local_anatomy_server.dart';
import '../theme/app_theme.dart';
import '../utils/anatomy_geometry.dart';
import '../utils/validation.dart';

/// Interactive 360-degree Multi-Layer 3D Anatomy Viewer & Evaluation Widget.
/// Powered by shared offline Three.js engine via `flutter_inappwebview` and internal localhost server.
class Anatomy360Viewer extends StatefulWidget {
  final String? bodyType;
  final Map<String, String> muscleAssessments;
  final BodyProfileConfig? bodyProfile;
  final ValueChanged<String?>? onBodyTypeChanged;
  final ValueChanged<Map<String, String>>? onMusclesChanged;
  final ValueChanged<BodyProfileConfig>? onBodyProfileChanged;
  final bool showBodyTypeSelector;
  final bool readOnly;

  const Anatomy360Viewer({
    super.key,
    required this.bodyType,
    required this.muscleAssessments,
    this.bodyProfile,
    this.onBodyTypeChanged,
    this.onMusclesChanged,
    this.onBodyProfileChanged,
    this.showBodyTypeSelector = true,
    this.readOnly = false,
  });

  @override
  State<Anatomy360Viewer> createState() => _Anatomy360ViewerState();
}

class _Anatomy360ViewerState extends State<Anatomy360Viewer> {
  InAppWebViewController? _webController;
  String? _serverUrl;
  bool _serverFailed = false;
  bool _isLoading3D = true;
  String? _loadError;
  String _qualityMode = 'auto';
  String _resolvedQuality = 'balanced';
  bool _isExpandedStage = false;

  late BodyProfileConfig _localProfile;
  final Map<String, bool> _layers = {'A': true, 'B': false, 'C': true};
  String? _selectedId;
  Map<String, dynamic>? _hoverInfo;

  // Collapsible drawer tabs: 'none' | 'body' | 'catalog' | 'licenses'
  String _activeToolTab = 'none';
  String _searchQuery = '';
  String _regionFilter = 'all';
  bool _onlyAssessed = false;

  @override
  void initState() {
    super.initState();
    _localProfile = AnatomyCatalog.normalizeProfile(
      widget.bodyProfile,
      bodyType: widget.bodyType,
    );
    _initLocalServer();
  }

  @override
  void didUpdateWidget(covariant Anatomy360Viewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bodyProfile != widget.bodyProfile ||
        oldWidget.bodyType != widget.bodyType) {
      _localProfile = AnatomyCatalog.normalizeProfile(
        widget.bodyProfile,
        bodyType: widget.bodyType,
      );
      _pushStateToWebView();
    } else if (!mapEquals(oldWidget.muscleAssessments, widget.muscleAssessments)) {
      _pushStateToWebView();
    }
  }

  Future<void> _initLocalServer() async {
    if (!LocalAnatomyServer.isWebViewPlatformReady) {
      if (mounted) {
        setState(() {
          _isLoading3D = false;
          _serverUrl = null;
        });
      }
      return;
    }
    try {
      final url = await LocalAnatomyServer.ensureStarted();
      if (mounted) {
        setState(() {
          _serverUrl = url;
          _serverFailed = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _serverFailed = true;
          _isLoading3D = false;
          _loadError = 'امکان راه‌اندازی سرور آفلاین مدل سه‌بعدی وجود نداشت: $e';
        });
      }
    }
  }

  Future<void> _pushStateToWebView() async {
    final ctrl = _webController;
    if (ctrl == null) return;
    final payload = jsonEncode({
      'assessments': widget.muscleAssessments,
      'bodyProfile': _localProfile.toJson(),
      'layers': _layers,
      'quality': _qualityMode,
      'selectedId': _selectedId,
    });
    try {
      await ctrl.evaluateJavascript(
        source: 'window.HiradAnatomyBridge && window.HiradAnatomyBridge.setState($payload);',
      );
    } catch (_) {
      // Ignore transient navigation/dispose race
    }
  }

  Future<void> _callBridge(String jsCall) async {
    final ctrl = _webController;
    if (ctrl == null) return;
    try {
      await ctrl.evaluateJavascript(source: jsCall);
    } catch (_) {}
  }

  void _handleWebViewEvent(List<dynamic> args) {
    if (args.isEmpty || args.first is! Map) return;
    final msg = Map<String, dynamic>.from(args.first as Map);
    final type = msg['type'] as String?;
    if (!mounted) return;

    switch (type) {
      case 'ready':
        _pushStateToWebView();
        break;
      case 'loading':
        setState(() {
          _isLoading3D = (msg['loading'] as bool?) ?? false;
          _loadError = msg['error'] as String?;
          _resolvedQuality = (msg['resolvedQuality'] as String?) ?? _resolvedQuality;
        });
        break;
      case 'select':
        setState(() {
          _selectedId = msg['id'] as String?;
        });
        break;
      case 'hover':
        final rawInfo = msg['info'];
        setState(() {
          _hoverInfo = rawInfo is Map ? Map<String, dynamic>.from(rawInfo) : null;
        });
        break;
      case 'webgl_error':
        setState(() {
          _isLoading3D = false;
          _loadError = (msg['message'] as String?) ?? 'خطای رندر WebGL در دستگاه';
        });
        break;
    }
  }

  void _commitProfile(BodyProfileConfig next) {
    setState(() => _localProfile = next);
    widget.onBodyProfileChanged?.call(next);
    _pushStateToWebView();
  }

  void _selectSomatotype(String id) {
    if (widget.readOnly) return;
    final nextType = widget.bodyType == id ? null : id;
    widget.onBodyTypeChanged?.call(nextType);
    _commitProfile(AnatomyCatalog.bodyProfileForSomatotype(nextType, existing: _localProfile));
  }

  void _selectMuscleStatus(String status) {
    if (widget.readOnly || _selectedId == null) return;
    final updated = AnatomyCatalog.applyMuscleStatusChange(
      widget.muscleAssessments,
      _selectedId!,
      status,
    );
    widget.onMusclesChanged?.call(updated);
  }

  void _clearSelectedMuscle() {
    if (widget.readOnly || _selectedId == null) return;
    final updated = AnatomyCatalog.applyMuscleStatusChange(
      widget.muscleAssessments,
      _selectedId!,
      null,
    );
    widget.onMusclesChanged?.call(updated);
  }

  void _focusCatalogItem(AnatomicalStructureSpec item) {
    setState(() {
      if (!(_layers[item.layer] ?? true)) {
        _layers[item.layer] = true;
      }
      _selectedId = item.id;
    });
    _pushStateToWebView();
    if (_localProfile.biologicalModel == 'male') {
      _callBridge('window.HiradAnatomyBridge && window.HiradAnatomyBridge.focusStructure(${jsonEncode(item.id)});');
    }
  }

  void _updateVolumeOverride(String id, double val) {
    final nextVol = Map<String, double>.from(_localProfile.muscleVolumeOverrides);
    nextVol[id] = val;
    if (_localProfile.symmetryLock) {
      final twin = AnatomyCatalog.getBilateralCounterpartId(id);
      if (twin != null) nextVol[twin] = val;
    }
    _commitProfile(_localProfile.copyWith(muscleVolumeOverrides: nextVol));
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStatuses = AnatomyCatalog.resolveEffectiveAssessments(widget.muscleAssessments);
    final unmappedKeys = AnatomyCatalog.findUnmappedKeys(widget.muscleAssessments);
    final isFemale = _localProfile.biologicalModel == 'female';
    final selectedSpec = _selectedId != null ? AnatomyCatalog.byId(_selectedId!) : null;
    final selectedStatus = _selectedId != null ? effectiveStatuses[_selectedId!] : null;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0A0F1D),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: const Color(0xFF1E293B), width: 1.2),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Header + Biological Model Switcher
            Row(
              children: [
                const Icon(Icons.accessibility_new, size: 17, color: const Color(0xFFFB923C)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'آناتومی ۳۶۰ درجه هیراد (${ValidationUtils.toPersianDigits(AnatomyCatalog.structures.length)} ساختار)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _bioChip('مردانه FMA', !isFemale, () {
                  _commitProfile(_localProfile.copyWith(biologicalModel: 'male'));
                }),
                const SizedBox(width: 4),
                _bioChip('زنانه CC0', isFemale, () {
                  _commitProfile(_localProfile.copyWith(biologicalModel: 'female'));
                }),
              ],
            ),

            // Somatotype Pills
            if (widget.showBodyTypeSelector) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: BodyTypeCatalog.all.map((bt) {
                  final active = widget.bodyType == bt.id;
                  return InkWell(
                    onTap: widget.readOnly ? null : () => _selectSomatotype(bt.id),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: active ? AppColors.brand500.withOpacity(0.22) : const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active ? const Color(0xFFFB923C) : const Color(0xFF1F2937),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (active) ...[
                            const Icon(Icons.check, size: 13, color: const Color(0xFFFDBA74)),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            bt.title,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active ? const Color(0xFFFDBA74) : const Color(0xFFCBD5E1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            // Transparent Scientific Disclosure Banner for CC0 Female Contour
            if (isFemale) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: const Color(0xFF4C0519).withOpacity(0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFB7185).withOpacity(0.45)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFFFDA4AF)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${AnatomyCatalog.poseNotesFa['female'] ?? ''} برای ویرایش وضعیت عضلات در این حالت، از «فهرست عضلات» زیر استفاده کنید.',
                        style: const TextStyle(fontSize: 10.5, color: Color(0xFFFFE4E6), height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 8),

            // 2. Layers & Quality Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1E293B)),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _layerChip('A', 'A: سطحی', isFemale),
                  _layerChip('B', 'B: عمقی', isFemale),
                  _layerChip('C', 'C: اسکلت/تاندون', isFemale),
                  DropdownButton<String>(
                    value: _qualityMode,
                    isDense: true,
                    dropdownColor: const Color(0xFF0F172A),
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                    items: [
                      DropdownMenuItem(value: 'auto', child: Text('کیفیت خودکار ($_resolvedQuality)')),
                      const DropdownMenuItem(value: 'high', child: Text('بالا (339k)')),
                      const DropdownMenuItem(value: 'balanced', child: Text('متعادل (161k)')),
                      const DropdownMenuItem(value: 'lite', child: Text('سبک (81k)')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _qualityMode = v);
                      _callBridge('window.HiradAnatomyBridge && window.HiradAnatomyBridge.setQuality("$v");');
                    },
                  ),
                  IconButton(
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    color: Colors.white70,
                    onPressed: () => setState(() => _isExpandedStage = !_isExpandedStage),
                    icon: Icon(_isExpandedStage ? Icons.fullscreen_exit : Icons.fullscreen),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // 3. Offline WebView Three.js Interactive 3D Viewport
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: _isExpandedStage ? 500 : 350,
                child: Stack(
                  children: [
                    if (LocalAnatomyServer.isWebViewPlatformReady && _serverUrl != null && !_serverFailed)
                      InAppWebView(
                        initialUrlRequest: URLRequest(url: WebUri(_serverUrl!)),
                        initialSettings: InAppWebViewSettings(
                          javaScriptEnabled: true,
                          transparentBackground: false,
                          supportZoom: false,
                          useHybridComposition: true,
                        ),
                        gestureRecognizers: {
                          Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
                        },
                        onWebViewCreated: (controller) {
                          _webController = controller;
                          controller.addJavaScriptHandler(
                            handlerName: 'onAnatomyEvent',
                            callback: (args) {
                              _handleWebViewEvent(args);
                              return null;
                            },
                          );
                        },
                        onLoadStop: (controller, url) {
                          _pushStateToWebView();
                        },
                      )
                    else
                      Container(
                        color: const Color(0xFF090E1A),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.view_in_ar_rounded, size: 40, color: const Color(0xFFFB923C)),
                            const SizedBox(height: 8),
                            Text(
                              _loadError ??
                                  'موتور آناتومی ۳۶۰ درجه (آماده اجرا در وب‌ویو بومی)',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),

                    if (_isLoading3D)
                      Container(
                        color: const Color(0xDD090E1A),
                        alignment: Alignment.center,
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: const Color(0xFFFB923C), strokeWidth: 2.5),
                            SizedBox(height: 10),
                            Text(
                              'در حال بارگذاری مدل علمی آفلاین...',
                              style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),

                    // Hover / Structure Badge
                    if (_hoverInfo != null)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IgnorePointer(
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 230),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xE6090E1A),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFFB923C).withOpacity(0.6)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  (_hoverInfo!['fa'] as String?) ?? '',
                                  style: const TextStyle(color: const Color(0xFFFDBA74), fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  (_hoverInfo!['en'] as String?) ?? '',
                                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 9.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Camera Controls Overlay
                    Positioned(
                      bottom: 8,
                      left: 8,
                      right: 8,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xD9090E1A),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF1E293B)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _camBtn('جلو', 'front'),
                                _camBtn('پشت', 'back'),
                                _camBtn('راست', 'right'),
                                _camBtn('چپ', 'left'),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xD9090E1A),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF1E293B)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _iconCamBtn(Icons.zoom_in, 'zoom(0.84)'),
                                _iconCamBtn(Icons.zoom_out, 'zoom(1.18)'),
                                _iconCamBtn(Icons.refresh, 'setCameraPreset("reset")'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 8),

            // 4. Selected Structure & Exact 4-Color Status Panel
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF1E293B)),
              ),
              child: selectedSpec == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'روی عضله دلخواه در مدل سه‌بعدی کلیک کنید یا از «فهرست عضلات» انتخاب کنید:',
                          style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: MuscleStatusCatalog.all
                              .map((st) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(
                                          color: Color(st.colorValue),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(st.shortTitle, style: const TextStyle(fontSize: 10, color: Colors.white70)),
                                    ],
                                  ))
                              .toList(),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selectedSpec.fa,
                                    style: const TextStyle(color: const Color(0xFFFDBA74), fontSize: 12.5, fontWeight: FontWeight.w800),
                                  ),
                                  Text(
                                    '${selectedSpec.en}${selectedSpec.fmaId.isNotEmpty ? ' · ${selectedSpec.fmaId}' : ''} · لایه ${selectedSpec.layer}',
                                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                            if (!widget.readOnly && selectedStatus != null)
                              TextButton.icon(
                                onPressed: _clearSelectedMuscle,
                                icon: const Icon(Icons.delete_outline, size: 15, color: Color(0xFFFDA4AF)),
                                label: const Text('پاک کردن', style: TextStyle(fontSize: 10.5, color: Color(0xFFFDA4AF))),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: MuscleStatusCatalog.all.map((st) {
                            final active = selectedStatus == st.id;
                            final color = Color(st.colorValue);
                            return InkWell(
                              onTap: widget.readOnly ? null : () => _selectMuscleStatus(st.id),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: active ? color.withOpacity(0.25) : const Color(0xFF0A0F1D),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: active ? color : const Color(0xFF334155)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      st.title,
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        if (!widget.readOnly && !isFemale && selectedSpec.layer != 'C') ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Text('حجم موضعی:', style: TextStyle(color: Colors.white70, fontSize: 10.5)),
                              Expanded(
                                child: Slider(
                                  min: -0.25,
                                  max: 0.45,
                                  divisions: 14,
                                  activeColor: const Color(0xFFFB923C),
                                  value: (_localProfile.muscleVolumeOverrides[selectedSpec.id] ?? 0.0).clamp(-0.25, 0.45),
                                  onChanged: (v) => _updateVolumeOverride(selectedSpec.id, v),
                                ),
                              ),
                              IconButton(
                                iconSize: 16,
                                tooltip: _localProfile.symmetryLock ? 'قفل تقارن چپ و راست فعال' : 'تنظیم مستقل چپ و راست',
                                color: _localProfile.symmetryLock ? const Color(0xFF34D399) : Colors.white54,
                                icon: Icon(_localProfile.symmetryLock ? Icons.lock : Icons.lock_open),
                                onPressed: () => _commitProfile(
                                  _localProfile.copyWith(symmetryLock: !_localProfile.symmetryLock),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
            ),

            if (unmappedKeys.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'رکوردهای حفاظت‌شده (${unmappedKeys.length}): ${unmappedKeys.map(AnatomyMuscles.nameOf).join('، ')}',
                style: const TextStyle(color: const Color(0xFFFDBA74), fontSize: 10),
              ),
            ],

            const SizedBox(height: 8),

            // 5. Bottom Collapsible Tool Buttons
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _tabBtn('body', Icons.tune, 'فرم بدن'),
                _tabBtn('catalog', Icons.search, 'فهرست عضلات (${AnatomyCatalog.structures.length})'),
                _tabBtn('licenses', Icons.info_outline, 'منابع و مجوزها'),
              ],
            ),

            if (_activeToolTab == 'body') _buildBodyCustomizationPanel(),
            if (_activeToolTab == 'catalog') _buildCatalogSearchPanel(effectiveStatuses),
            if (_activeToolTab == 'licenses') _buildLicensesPanel(),
          ],
        ),
      ),
    );
  }

  Widget _bioChip(String label, bool active, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? AppColors.brand500.withOpacity(0.25) : const Color(0xFF111827),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? const Color(0xFFFB923C) : const Color(0xFF1F2937)),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: active ? const Color(0xFFFDBA74) : Colors.white60),
        ),
      ),
    );
  }

  Widget _layerChip(String layerId, String label, bool disabled) {
    final on = _layers[layerId] ?? false;
    return InkWell(
      onTap: disabled
          ? null
          : () {
              setState(() => _layers[layerId] = !on);
              _pushStateToWebView();
            },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: disabled
              ? const Color(0xFF0A0F1D)
              : on
                  ? const Color(0xFF0284C7).withOpacity(0.25)
                  : const Color(0xFF090E1A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: disabled
                ? const Color(0xFF1E293B)
                : on
                    ? const Color(0xFF38BDF8)
                    : const Color(0xFF1E293B),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: disabled ? Colors.white24 : (on ? const Color(0xFFBAE6FD) : Colors.white60),
          ),
        ),
      ),
    );
  }

  Widget _camBtn(String label, String preset) {
    return InkWell(
      onTap: () => _callBridge('window.HiradAnatomyBridge && window.HiradAnatomyBridge.setCameraPreset("$preset");'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
      ),
    );
  }

  Widget _iconCamBtn(IconData icon, String method) {
    return InkWell(
      onTap: () => _callBridge('window.HiradAnatomyBridge && window.HiradAnatomyBridge.$method;'),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Icon(icon, size: 15, color: Colors.white),
      ),
    );
  }

  Widget _tabBtn(String tab, IconData icon, String label) {
    final active = _activeToolTab == tab;
    return InkWell(
      onTap: () => setState(() => _activeToolTab = active ? 'none' : tab),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.brand500.withOpacity(0.2) : const Color(0xFF111827),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? const Color(0xFFFB923C) : const Color(0xFF1E293B)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? const Color(0xFFFDBA74) : Colors.white70),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: active ? const Color(0xFFFED7AA) : Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBodyCustomizationPanel() {
    Widget sliderRow(String label, double value, double min, double max, ValueChanged<double> onChanged) {
      return Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(label, style: const TextStyle(fontSize: 10.5, color: Colors.white70, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Slider(
              min: min,
              max: max,
              value: value.clamp(min, max),
              activeColor: const Color(0xFFFB923C),
              onChanged: widget.readOnly ? null : onChanged,
            ),
          ),
          SizedBox(
            width: 36,
            child: Text('${(value * 100).round()}%', style: const TextStyle(fontSize: 10, color: const Color(0xFFFDBA74))),
          ),
        ],
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('تنظیم تناسبات بدن (بدون تغییر رنگ عضلات)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFFDBA74))),
              TextButton(
                onPressed: () => _commitProfile(BodyProfileConfig(biologicalModel: _localProfile.biologicalModel)),
                child: const Text('بازنشانی', style: TextStyle(fontSize: 10.5, color: Colors.white60)),
              ),
            ],
          ),
          sliderRow('قد کلی', _localProfile.heightScale, 0.88, 1.14, (v) => _commitProfile(_localProfile.copyWith(heightScale: v))),
          sliderRow('عرض شانه', _localProfile.shoulderWidth, 0.84, 1.24, (v) => _commitProfile(_localProfile.copyWith(shoulderWidth: v))),
          sliderRow('حجم سینه', _localProfile.chestVolume, 0.84, 1.26, (v) => _commitProfile(_localProfile.copyWith(chestVolume: v))),
          sliderRow('ابعاد کمر', _localProfile.waistWidth, 0.80, 1.30, (v) => _commitProfile(_localProfile.copyWith(waistWidth: v))),
          sliderRow('عرض لگن', _localProfile.hipWidth, 0.85, 1.24, (v) => _commitProfile(_localProfile.copyWith(hipWidth: v))),
          sliderRow('تناسب بازو', _localProfile.armGirth, 0.80, 1.32, (v) => _commitProfile(_localProfile.copyWith(armGirth: v))),
          sliderRow('تناسب پا', _localProfile.legGirth, 0.82, 1.30, (v) => _commitProfile(_localProfile.copyWith(legGirth: v))),
          sliderRow('رشد عضلانی', _localProfile.overallMuscleGrowth, 0.85, 1.32, (v) => _commitProfile(_localProfile.copyWith(overallMuscleGrowth: v))),
        ],
      ),
    );
  }

  Widget _buildCatalogSearchPanel(Map<String, String> effectiveStatuses) {
    final q = _searchQuery.trim().toLowerCase();
    final items = AnatomyCatalog.structures.where((s) {
      if (_regionFilter != 'all' && s.region != _regionFilter) return false;
      if (_onlyAssessed && !effectiveStatuses.containsKey(s.id)) return false;
      if (q.isEmpty) return true;
      return s.fa.toLowerCase().contains(q) ||
          s.en.toLowerCase().contains(q) ||
          s.fmaId.toLowerCase().contains(q) ||
          s.id.toLowerCase().contains(q);
    }).toList();

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  style: const TextStyle(color: Colors.white, fontSize: 11.5),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFF090E1A),
                    hintText: 'جستجو (مثلاً: دلتوئید، شکم، پکتورالیس)...',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 11),
                    prefixIcon: const Icon(Icons.search, size: 16, color: Colors.white54),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),
              const SizedBox(width: 6),
              FilterChip(
                selected: _onlyAssessed,
                label: const Text('علامت‌خورده‌ها', style: TextStyle(fontSize: 10)),
                onSelected: (v) => setState(() => _onlyAssessed = v),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 28,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: AnatomyCatalog.regionsFa.map((r) {
                final sel = _regionFilter == r['id'];
                return Padding(
                  padding: const EdgeInsets.only(left: 5),
                  child: ChoiceChip(
                    selected: sel,
                    label: Text(r['labelFa']!, style: const TextStyle(fontSize: 10)),
                    onSelected: (_) => setState(() => _regionFilter = r['id']!),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 190,
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 4),
              itemBuilder: (ctx, idx) {
                final item = items[idx];
                final st = effectiveStatuses[item.id];
                final stSpec = st != null ? MuscleStatusCatalog.byId(st) : null;
                return InkWell(
                  onTap: () => _focusCatalogItem(item),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: _selectedId == item.id
                          ? AppColors.brand500.withOpacity(0.16)
                          : const Color(0xFF090E1A),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _selectedId == item.id ? const Color(0xFFFB923C) : const Color(0xFF1E293B),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.fa, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                              Text('${item.en} · لایه ${item.layer}', style: const TextStyle(color: Colors.white54, fontSize: 9.5)),
                            ],
                          ),
                        ),
                        if (stSpec != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: Color(stSpec.colorValue),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(stSpec.shortTitle, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLicensesPanel() {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• ${AnatomyCatalog.poseNotesFa['male']}', style: const TextStyle(fontSize: 10, color: Colors.white70)),
          const SizedBox(height: 4),
          Text('• ${AnatomyCatalog.poseNotesFa['female']}', style: const TextStyle(fontSize: 10, color: Colors.white70)),
          const Divider(height: 12, color: Color(0xFF1E293B)),
          ...AnatomyCatalog.licenses.map((lic) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${lic['name']} (${lic['license']}): ${lic['attribution']}',
                  style: const TextStyle(fontSize: 9.5, color: Colors.white54),
                ),
              )),
        ],
      ),
    );
  }
}
