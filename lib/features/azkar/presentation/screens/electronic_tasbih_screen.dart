import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';
import 'package:vibration/vibration.dart';

class ElectronicTasbihScreen extends ConsumerStatefulWidget {
  const ElectronicTasbihScreen({super.key});

  @override
  ConsumerState<ElectronicTasbihScreen> createState() =>
      _ElectronicTasbihScreenState();
}

class _ElectronicTasbihScreenState
    extends ConsumerState<ElectronicTasbihScreen> {
  static const _builtInDhikr = [
    'أَسْتَغْفِرُ اللَّهَ',
    'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ',
    'سُبْحَانَ اللَّهِ',
    'الْحَمْدُ لِلَّهِ',
    'اللَّهُ أَكْبَرُ',
    'لَا إِلَهَ إِلَّا اللَّهُ',
    'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
    'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
  ];

  int _counter = 0;
  int _target = 100;
  int _totalSessionCount = 0; // total for today (persisted per day)
  String _totalDay = _todayStr(); // the day _totalSessionCount belongs to
  final Map<String, int> _dailyTotals = {};
  bool _hapticEnabled = true;

  final List<String> _customDhikr = [];
  late String _activeDhikr;

  late final AzkarRepository _repo;
  Timer? _saveDebounce;
  bool _loaded = false;
  bool _dirty = false;

  List<String> get _dhikrList => [..._customDhikr, ..._builtInDhikr];

  static String _todayStr() {
    final d = DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _activeDhikr = _builtInDhikr[0];
    _repo = ref.read(azkarRepositoryProvider);
    _restore();
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    if (_dirty) {
      // Flush pending changes (fire-and-forget; repo outlives the widget).
      _repo.saveTasbihState(_snapshot());
    }
    super.dispose();
  }

  Future<void> _restore() async {
    TasbihState? saved;
    try {
      saved = await _repo.loadTasbihState();
    } catch (_) {
      saved = null;
    }
    if (!mounted) return;
    setState(() {
      if (saved != null) {
        _customDhikr
          ..clear()
          ..addAll(saved.customDhikr);
        _counter = saved.counter;
        _target = saved.target;
        _hapticEnabled = saved.hapticEnabled;
        final active = saved.activeDhikr;
        if (active != null && _dhikrList.contains(active)) {
          _activeDhikr = active;
        }
        _dailyTotals.addAll(saved.dailyTotals);
        _totalDay = _todayStr();
        _totalSessionCount = saved.totalDate == _totalDay
            ? saved.todayTotal
            : 0;
      }
      _loaded = true;
    });
  }

  TasbihState _snapshot() => TasbihState(
    counter: _counter,
    target: _target,
    activeDhikr: _activeDhikr,
    hapticEnabled: _hapticEnabled,
    customDhikr: List.unmodifiable(_customDhikr),
    todayTotal: _totalSessionCount,
    totalDate: _totalDay,
    dailyTotals: {
      ..._dailyTotals,
      if (_totalSessionCount > 0 || _dailyTotals.containsKey(_totalDay))
        _totalDay: _totalSessionCount,
    },
  );

  /// Starts a new daily total when midnight passed with the screen open.
  void _rollOverIfNewDay() {
    final today = _todayStr();
    if (_totalDay == today) return;
    _dailyTotals[_totalDay] = _totalSessionCount;
    _totalDay = today;
    _totalSessionCount = 0;
  }

  /// Debounced save so rapid taps don't hammer the database.
  void _persist() {
    if (!_loaded) return;
    _dirty = true;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), () {
      _dirty = false;
      _repo.saveTasbihState(_snapshot());
    });
  }

  /// setState + persist.
  void _update(VoidCallback fn) {
    setState(fn);
    _persist();
  }

  Future<void> _triggerVibration({int durationMs = 45}) async {
    if (!_hapticEnabled) return;
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        await Vibration.vibrate(duration: durationMs);
        return;
      }
    } catch (_) {}
    HapticFeedback.mediumImpact();
  }

  void _increment() {
    if (!_loaded) return;
    _triggerVibration(durationMs: 40);
    _update(() {
      _rollOverIfNewDay();
      _counter++;
      _totalSessionCount++;
    });

    if (_target > 0 && _counter == _target) {
      _triggerVibration(durationMs: 220);
      _showCompletionNotice();
    }
  }

  void _decrement() {
    if (_counter > 0) {
      _triggerVibration(durationMs: 25);
      _update(() {
        _rollOverIfNewDay();
        _counter--;
        if (_totalSessionCount > 0) _totalSessionCount--;
      });
    }
  }

  void _reset() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('تصفير العداد؟'),
        content: const Text('هل ترغب في إعادة ضبط عداد التسبيح الحالي؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              _update(() => _counter = 0);
              Navigator.pop(context);
            },
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
  }

  void _showCompletionNotice() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('بارك الله فيك! أتممت الورد المستهدف ($_target مرة)'),
        backgroundColor: AppColors.emerald,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _addNewDhikr() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('إضافة ذكر جديد'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'اكتب الذكر هنا...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                _update(() {
                  if (!_dhikrList.contains(text)) _customDhikr.insert(0, text);
                  _activeDhikr = text;
                  _counter = 0;
                });
              }
              Navigator.pop(context);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  void _selectTarget() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final targets = [33, 100, 300, 1000, 0];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Text(
                  'حدد الهدف للذكر',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              const SizedBox(height: 8),
              ...targets.map((t) {
                final isSelected = _target == t;
                return ListTile(
                  title: Text(t == 0 ? 'مفتوح (بدون هدف محدد)' : '$t مرة'),
                  trailing: isSelected
                      ? const FaIcon(
                          FontAwesomeIcons.check,
                          size: 16,
                          color: AppColors.emerald,
                        )
                      : null,
                  onTap: () {
                    _update(() => _target = t);
                    Navigator.pop(context);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = _target > 0 ? (_counter / _target).clamp(0.0, 1.0) : 0.0;
    final reached = _target > 0 && _counter >= _target;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المسبحة الإلكترونية'),
        actions: [
          IconButton(
            key: const ValueKey('tasbih_add_dhikr'),
            icon: const FaIcon(FontAwesomeIcons.plus, size: 18),
            tooltip: 'إضافة ذكر جديد',
            onPressed: _addNewDhikr,
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Ring scales with the available space so nothing overflows on
            // small screens or with large text.
            final ringSize = (constraints.maxHeight * 0.36)
                .clamp(150.0, 240.0)
                .clamp(0.0, constraints.maxWidth - 64);
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(height: 8),
                    _buildDhikrChips(),
                    const SizedBox(height: 16),

                    // Active dhikr + big counter
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _activeDhikr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                          height: 1.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _roundButton(
                          key: const ValueKey('tasbih_decrement'),
                          icon: FontAwesomeIcons.minus,
                          tooltip: 'إنقاص واحد',
                          onPressed: _counter > 0 ? _decrement : null,
                        ),
                        const SizedBox(width: 24),
                        Flexible(
                          child: FittedBox(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 150),
                              transitionBuilder: (child, anim) =>
                                  FadeTransition(opacity: anim, child: child),
                              child: Text(
                                '$_counter',
                                key: ValueKey(_counter),
                                style: TextStyle(
                                  fontSize: 72,
                                  fontWeight: FontWeight.bold,
                                  color: reached
                                      ? AppColors.emerald
                                      : AppColors.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 24),
                        _roundButton(
                          key: const ValueKey('tasbih_increment'),
                          icon: FontAwesomeIcons.plus,
                          tooltip: 'زيادة واحد',
                          onPressed: _increment,
                        ),
                      ],
                    ),
                    Text(
                      _target > 0
                          ? 'الهدف $_target • المتبقي ${(_target - _counter).clamp(0, _target)}'
                          : 'بدون هدف محدد',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Big tap ring
                    Semantics(
                      button: true,
                      label: 'تسبيح',
                      child: GestureDetector(
                        key: const ValueKey('tasbih_tap_ring'),
                        onTap: _increment,
                        child: SizedBox(
                          width: ringSize,
                          height: ringSize,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox.expand(
                                child: CircularProgressIndicator(
                                  value: _target > 0 ? progress : 0.0,
                                  strokeWidth: 8,
                                  strokeCap: StrokeCap.round,
                                  backgroundColor: AppColors.beigeDark
                                      .withValues(alpha: 0.6),
                                  color: reached
                                      ? AppColors.gold
                                      : AppColors.primary,
                                ),
                              ),
                              Container(
                                width: ringSize - 28,
                                height: ringSize - 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppColors.primary,
                                      AppColors.primaryDark,
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primaryDark.withValues(
                                        alpha: 0.25,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: FaIcon(
                                    FontAwesomeIcons.fingerprint,
                                    size: ringSize * 0.22,
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Bottom controls
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      child: Row(
                        children: [
                          _roundButton(
                            key: const ValueKey('tasbih_haptic_toggle'),
                            icon: FontAwesomeIcons.mobileScreenButton,
                            tooltip: _hapticEnabled
                                ? 'إيقاف الاهتزاز'
                                : 'تفعيل الاهتزاز',
                            active: _hapticEnabled,
                            onPressed: () =>
                                _update(() => _hapticEnabled = !_hapticEnabled),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OutlinedButton.icon(
                                  key: const ValueKey('tasbih_target'),
                                  onPressed: _selectTarget,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: const FaIcon(
                                    FontAwesomeIcons.bullseye,
                                    size: 14,
                                  ),
                                  label: Text(
                                    _target == 0
                                        ? 'الهدف: مفتوح'
                                        : 'الهدف: $_target',
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'إجمالي اليوم: $_totalSessionCount',
                                  key: const ValueKey('tasbih_today_total'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          _roundButton(
                            key: const ValueKey('tasbih_reset'),
                            icon: FontAwesomeIcons.rotateLeft,
                            tooltip: 'إعادة ضبط العداد',
                            onPressed: _reset,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _roundButton({
    required Key key,
    required FaIconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    bool active = true,
  }) {
    return IconButton.filledTonal(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: active
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.beigeDark.withValues(alpha: 0.5),
        foregroundColor: active ? AppColors.primary : AppColors.textLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: FaIcon(icon, size: 18),
    );
  }

  Widget _buildDhikrChips() {
    return SizedBox(
      height: 48,
      child: ListView(
        key: const ValueKey('tasbih_dhikr_chips'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final d in _dhikrList)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(d),
                selected: d == _activeDhikr,
                showCheckmark: false,
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.cardBg,
                side: BorderSide(
                  color: d == _activeDhikr
                      ? AppColors.primary
                      : AppColors.beigeDark,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                labelStyle: TextStyle(
                  color: d == _activeDhikr
                      ? AppColors.textOnPrimary
                      : AppColors.textPrimary,
                  fontWeight: d == _activeDhikr
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
                onSelected: (_) {
                  if (d == _activeDhikr) return;
                  _update(() {
                    _activeDhikr = d;
                    _counter = 0;
                  });
                },
              ),
            ),
        ],
      ),
    );
  }
}
