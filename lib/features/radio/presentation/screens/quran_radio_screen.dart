import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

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
  final AudioPlayer _radioPlayer = AudioPlayer();
  final AudioPlayer _recordingPlayer = AudioPlayer();

  String? _activeStationId;
  bool _isBuffering = false;
  bool _isPlaying = false;

  // Live Recording State
  bool _isRecording = false;
  bool _isRecordingPaused = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  StreamSubscription<List<int>>? _recordStreamSub;
  IOSink? _recordSink;
  HttpClient? _recordHttpClient;

  List<FileSystemEntity> _savedRecordings = [];
  String? _playingRecordingPath;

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
    _loadRecordings();
    _radioPlayer.playerStateStream.listen((state) {
      if (!mounted) return;
      final proc = state.processingState;
      setState(() {
        _isPlaying = state.playing && proc == ProcessingState.ready;
        _isBuffering =
            proc == ProcessingState.loading || proc == ProcessingState.buffering;
      });
    });
    _recordingPlayer.playerStateStream.listen((state) {
      if (!mounted) return;
      if (state.processingState == ProcessingState.completed) {
        setState(() => _playingRecordingPath = null);
      }
    });
  }

  Future<Directory> _recordingsDir() async {
    final docDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${docDir.path}/radio_recordings');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> _loadRecordings() async {
    final dir = await _recordingsDir();
    final files = dir
        .listSync()
        .where((f) => f.path.endsWith('.mp3'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    if (!mounted) return;
    setState(() => _savedRecordings = files);
  }

  Future<void> _toggleStation(_RadioStation station) async {
    if (_activeStationId == station.id && (_isPlaying || _isBuffering)) {
      await _stopRecording();
      await _radioPlayer.stop();
      if (!mounted) return;
      setState(() {
        _activeStationId = null;
        _isPlaying = false;
        _isBuffering = false;
      });
      return;
    }

    await _stopRecording();
    await _recordingPlayer.stop();
    if (!mounted) return;
    setState(() {
      _playingRecordingPath = null;
      _activeStationId = station.id;
      _isBuffering = true;
      _isPlaying = false;
    });

    try {
      await _radioPlayer.stop();
      await _radioPlayer.setUrl(station.streamUrl);
      unawaited(_radioPlayer.play());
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

  Future<void> _startRecording(_RadioStation station) async {
    if (_isRecording) {
      await _stopRecording();
      return;
    }

    try {
      final dir = await _recordingsDir();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final prefix = station.id == 'cairo' ? 'القاهرة' : 'السعودية';
      final filePath = '${dir.path}/إذاعة_${prefix}_$ts.mp3';

      final client = HttpClient();
      final req = await client
          .getUrl(Uri.parse(station.streamUrl))
          .timeout(const Duration(seconds: 10));
      final resp = await req.close().timeout(const Duration(seconds: 10));

      final sink = File(filePath).openWrite();
      _recordHttpClient = client;
      _recordSink = sink;
      _recordStreamSub = resp.listen(
        (chunk) {
          if (!_isRecordingPaused) {
            sink.add(chunk);
          }
        },
        onError: (_) => _stopRecording(),
        onDone: () => _stopRecording(),
      );

      _recordingTimer?.cancel();
      setState(() {
        _isRecording = true;
        _isRecordingPaused = false;
        _recordingSeconds = 0;
      });
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _isRecordingPaused) return;
        setState(() => _recordingSeconds++);
      });
    } catch (_) {
      await _stopRecording();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر بدء التسجيل من البث المباشر'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _togglePauseRecording() {
    if (!_isRecording) return;
    setState(() => _isRecordingPaused = !_isRecordingPaused);
  }

  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    await _recordStreamSub?.cancel();
    _recordStreamSub = null;
    try {
      await _recordSink?.flush();
      await _recordSink?.close();
    } catch (_) {}
    _recordSink = null;
    _recordHttpClient?.close(force: true);
    _recordHttpClient = null;

    if (mounted && _isRecording) {
      setState(() {
        _isRecording = false;
        _isRecordingPaused = false;
        _recordingSeconds = 0;
      });
      await _loadRecordings();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ التسجيل بنجاح')),
        );
      }
    }
  }

  Future<void> _togglePlayRecording(String path) async {
    if (_playingRecordingPath == path) {
      await _recordingPlayer.stop();
      setState(() => _playingRecordingPath = null);
      return;
    }
    await _radioPlayer.stop();
    setState(() {
      _activeStationId = null;
      _isPlaying = false;
      _isBuffering = false;
      _playingRecordingPath = path;
    });
    await _recordingPlayer.setFilePath(path);
    unawaited(_recordingPlayer.play());
  }

  Future<void> _deleteRecording(String path) async {
    if (_playingRecordingPath == path) {
      await _recordingPlayer.stop();
      setState(() => _playingRecordingPath = null);
    }
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
    await _loadRecordings();
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _recordStreamSub?.cancel();
    _recordSink?.close();
    _recordHttpClient?.close(force: true);
    _radioPlayer.dispose();
    _recordingPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeStation = _stations
        .where((s) => s.id == _activeStationId)
        .firstOrNull;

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
                        'استمع وسجّل تلاوات عطرة من القاهرة والسعودية',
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

          // Record Control Bar when a station is active
          if (activeStation != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: _isRecording
                  ? Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isRecordingPaused
                                  ? AppColors.emerald
                                  : AppColors.goldDark,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: _togglePauseRecording,
                            icon: Icon(
                              _isRecordingPaused
                                  ? Icons.play_arrow_rounded
                                  : Icons.pause_rounded,
                              color: Colors.white,
                            ),
                            label: Text(
                              _isRecordingPaused
                                  ? 'استئناف (${_formatDuration(_recordingSeconds)})'
                                  : 'إيقاف مؤقت (${_formatDuration(_recordingSeconds)})',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.error,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: _stopRecording,
                            icon: const Icon(
                              Icons.stop_rounded,
                              color: Colors.white,
                            ),
                            label: const Text(
                              'إنهاء وحفظ',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.goldDark,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => _startRecording(activeStation),
                      icon: const Icon(
                        Icons.fiber_manual_record_rounded,
                        color: Colors.white,
                      ),
                      label: Text(
                        'تسجيل من ${activeStation.title}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
            ),

          if (_savedRecordings.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Text(
                'التسجيلات المحفوظة',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            ..._savedRecordings.map((file) {
              final name = file.path.split(Platform.pathSeparator).last;
              final isPlayingThis = _playingRecordingPath == file.path;
              return AppCard(
                margin:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        isPlayingThis
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_outline_rounded,
                        color: AppColors.primary,
                        size: 30,
                      ),
                      onPressed: () => _togglePlayRecording(file.path),
                    ),
                    Expanded(
                      child: Text(
                        name.replaceAll('.mp3', ''),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.error, size: 20),
                      onPressed: () => _deleteRecording(file.path),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
