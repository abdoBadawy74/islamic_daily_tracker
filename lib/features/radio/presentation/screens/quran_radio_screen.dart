import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';

class _RadioStation {
  final String id;
  final String title;
  final String subtitle;
  final String streamUrl;
  final Color color;

  const _RadioStation({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.streamUrl,
    required this.color,
  });
}

class QuranRadioScreen extends StatefulWidget {
  const QuranRadioScreen({super.key});

  @override
  State<QuranRadioScreen> createState() => _QuranRadioScreenState();
}

class _QuranRadioScreenState extends State<QuranRadioScreen> {
  final AudioPlayer _player = AudioPlayer();
  String? _activeStationId;
  bool _isBuffering = false;
  bool _isPlaying = false;

  static const List<_RadioStation> _stations = [
    _RadioStation(
      id: 'cairo',
      title: 'إذاعة القرآن الكريم — القاهرة',
      subtitle: 'البث المباشر من القاهرة • جمهورية مصر العربية',
      streamUrl: 'https://n12.radiojar.com/8s5u5tpdtwzuv',
      color: AppColors.primary,
    ),
    _RadioStation(
      id: 'saudi',
      title: 'إذاعة القرآن الكريم — السعودية',
      subtitle: 'البث المباشر من المملكة العربية السعودية',
      streamUrl: 'https://stream.radiojar.com/0tpy1h0kxtzuv',
      color: AppColors.emerald,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlaying = state == PlayerState.playing;
        if (state == PlayerState.playing ||
            state == PlayerState.stopped ||
            state == PlayerState.completed) {
          _isBuffering = false;
        }
      });
    });
  }

  Future<void> _toggleStation(_RadioStation station) async {
    if (_activeStationId == station.id && (_isPlaying || _isBuffering)) {
      await _player.stop();
      if (!mounted) return;
      setState(() {
        _activeStationId = null;
        _isPlaying = false;
        _isBuffering = false;
      });
      return;
    }

    setState(() {
      _activeStationId = station.id;
      _isBuffering = true;
      _isPlaying = false;
    });

    try {
      await _player.stop();
      await _player.play(UrlSource(station.streamUrl));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _activeStationId = null;
        _isBuffering = false;
        _isPlaying = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر تشغيل البث المباشر، تأكد من اتصال الإنترنت'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إذاعة القرآن الكريم'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryDark, AppColors.emerald],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Row(
              children: [
                Icon(Icons.radio_rounded, color: AppColors.goldLight, size: 32),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'البث المباشر لإذاعات القرآن الكريم',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'استمع لتلاوات عطرة على مدار الساعة من القاهرة والسعودية',
                        style: TextStyle(
                          color: AppColors.goldLight,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ..._stations.map((station) {
            final isSelected = _activeStationId == station.id;
            final isPlayingHere = isSelected && _isPlaying;
            final isBufferingHere = isSelected && _isBuffering;

            return AppCard(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              padding: const EdgeInsets.all(16),
              border: isSelected
                  ? Border.all(color: station.color, width: 1.5)
                  : null,
              onTap: () => _toggleStation(station),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: station.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      color: station.color,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                station.title,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (isPlayingHere)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.error,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'مباشر',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isBufferingHere
                              ? 'جاري الاتصال بالبث المباشر...'
                              : station.subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: isBufferingHere
                                ? station.color
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  isBufferingHere
                      ? SizedBox(
                          width: 36,
                          height: 36,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: station.color,
                            ),
                          ),
                        )
                      : IconButton(
                          onPressed: () => _toggleStation(station),
                          icon: Icon(
                            isPlayingHere
                                ? Icons.stop_circle_rounded
                                : Icons.play_circle_filled_rounded,
                            color: station.color,
                            size: 40,
                          ),
                        ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
