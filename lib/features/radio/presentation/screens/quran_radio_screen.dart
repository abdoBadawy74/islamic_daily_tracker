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
  String? _errorStationId;
  bool _isBuffering = false;
  bool _isPlaying = false;
  StreamSubscription<PlayerState>? _radioStateSub;
  StreamSubscription<PlaybackEvent>? _radioEventSub;
  StreamSubscription<PlayerState>? _recordingStateSub;

  // Live Recording State
  bool _isRecording = false;
  bool _isRecordingPaused = false;
  bool _stopHlsLoop = false;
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
    _RadioStation(
      id: 'sunnah',
      title: 'إذاعة السنة النبوية — السعودية',
      subtitle: 'البث المباشر من المسجد النبوي الشريف • المدينة المنورة',
      streamUrl:
          'https://cdn-globecast.akamaized.net/live/eds/saudi_sunnah/hls_roku/index.m3u8',
      color: AppColors.goldDark,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadRecordings();
    _radioStateSub = _radioPlayer.playerStateStream.listen((state) {
      if (!mounted) return;
      final proc = state.processingState;
      setState(() {
        _isPlaying = state.playing && proc == ProcessingState.ready;
        _isBuffering = _activeStationId != null &&
            (proc == ProcessingState.loading ||
                proc == ProcessingState.buffering);
      });
    });
    // Network/stream errors after playback started (connection lost etc.).
    _radioEventSub = _radioPlayer.playbackEventStream.listen(
      (_) {},
      onError: (Object e, StackTrace _) => _onStreamError(),
    );
    _recordingStateSub = _recordingPlayer.playerStateStream.listen((state) {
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
        .where((f) => f.path.endsWith('.mp3') || f.path.endsWith('.aac'))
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
      _errorStationId = null;
      _isBuffering = true;
      _isPlaying = false;
    });

    try {
      await _radioPlayer.stop();
      await _radioPlayer
          .setUrl(station.streamUrl)
          .timeout(const Duration(seconds: 20));
      if (!mounted || _activeStationId != station.id) return;
      // play() completes only when playback stops, so it isn't awaited here;
      // its errors are still handled.
      unawaited(_radioPlayer.play().catchError((Object _) {
        _onStreamError();
      }));
    } catch (_) {
      if (_activeStationId != station.id) return;
      _onStreamError();
    }
  }

  /// Resets playback state and shows an error for the active station.
  void _onStreamError() {
    if (!mounted) return;
    final failedId = _activeStationId;
    if (failedId == null) return;
    unawaited(_radioPlayer.stop().catchError((Object _) {}));
    unawaited(_stopRecording());
    setState(() {
      _errorStationId = failedId;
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

  Future<void> _startRecording(_RadioStation station) async {
    if (_isRecording) {
      await _stopRecording();
      return;
    }

    try {
      final dir = await _recordingsDir();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final prefix = station.id == 'cairo'
          ? 'القاهرة'
          : (station.id == 'saudi' ? 'السعودية' : 'السنة_النبوية');
      final isHls = station.streamUrl.toLowerCase().contains('.m3u8');
      final filePath = '${dir.path}/إذاعة_${prefix}_$ts.${isHls ? 'aac' : 'mp3'}';

      final sink = File(filePath).openWrite();
      final client = HttpClient();
      _recordHttpClient = client;
      _recordSink = sink;
      _stopHlsLoop = false;

      if (isHls) {
        unawaited(_recordHlsAudioLoop(client, station.streamUrl, sink));
      } else {
        final req = await client
            .getUrl(Uri.parse(station.streamUrl))
            .timeout(const Duration(seconds: 10));
        final resp = await req.close().timeout(const Duration(seconds: 10));
        _recordStreamSub = resp.listen(
          (chunk) {
            if (!_isRecordingPaused) {
              sink.add(chunk);
            }
          },
          onError: (_) => _stopRecording(),
          onDone: () => _stopRecording(),
        );
      }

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

  Future<String> _httpGetText(HttpClient client, String url) async {
    final req = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 10));
    final resp = await req.close().timeout(const Duration(seconds: 10));
    final bytes = await resp.fold<List<int>>([], (acc, b) => acc..addAll(b));
    return String.fromCharCodes(bytes);
  }

  Future<List<int>> _httpGetBytes(HttpClient client, String url) async {
    final req = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 10));
    final resp = await req.close().timeout(const Duration(seconds: 10));
    return resp.fold<List<int>>([], (acc, b) => acc..addAll(b));
  }

  /// Records pure AAC audio packets from an HLS (.m3u8) live stream without video.
  Future<void> _recordHlsAudioLoop(
    HttpClient client,
    String masterUrl,
    IOSink sink,
  ) async {
    try {
      final masterText = await _httpGetText(client, masterUrl);
      String mediaUrl = masterUrl;
      final masterBase = Uri.parse(masterUrl);
      final lines = masterText.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
      if (masterText.contains('#EXT-X-STREAM-INF')) {
        // Pick first (lowest bandwidth) variant to minimize data usage
        for (int i = 0; i < lines.length; i++) {
          if (lines[i].startsWith('#EXT-X-STREAM-INF') && i + 1 < lines.length) {
            mediaUrl = masterBase.resolve(lines[i + 1]).toString();
            break;
          }
        }
      }

      final mediaBase = Uri.parse(mediaUrl);
      final seenSegments = <String>{};
      int? audioPid;
      bool firstPoll = true;

      while (!_stopHlsLoop && mounted) {
        final playlistText = await _httpGetText(client, mediaUrl);
        final segLines = playlistText
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty && !l.startsWith('#'))
            .toList();

        // On first poll, skip older segments and start from the latest live segment
        final toProcess = firstPoll && segLines.isNotEmpty
            ? <String>[segLines.last]
            : segLines;
        firstPoll = false;

        for (final seg in toProcess) {
          if (_stopHlsLoop) break;
          if (!seenSegments.add(seg)) continue;
          if (_isRecordingPaused) continue;

          final segUrl = mediaBase.resolve(seg).toString();
          final tsBytes = await _httpGetBytes(client, segUrl);
          if (_isRecordingPaused || _stopHlsLoop) continue;

          audioPid ??= _detectMpegTsAudioPid(tsBytes);
          if (audioPid != null) {
            final aacBytes = _extractAacFromMpegTs(tsBytes, audioPid);
            if (aacBytes.isNotEmpty) {
              sink.add(aacBytes);
            }
          }
        }

        if (seenSegments.length > 60) {
          seenSegments.remove(seenSegments.first);
        }
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    } catch (_) {
      if (!_stopHlsLoop) {
        await _stopRecording();
      }
    }
  }

  /// Parses MPEG-TS PAT/PMT tables to find the AAC audio elementary stream PID.
  int? _detectMpegTsAudioPid(List<int> ts) {
    int? pmtPid;
    for (int off = 0; off + 188 <= ts.length; off += 188) {
      if (ts[off] != 0x47) continue;
      final pid = ((ts[off + 1] & 0x1F) << 8) | ts[off + 2];
      final pusi = (ts[off + 1] & 0x40) != 0;
      if (!pusi) continue;
      final afc = (ts[off + 3] >> 4) & 0x03;
      int idx = off + 4;
      if (afc == 2 || afc == 3) {
        idx += 1 + ts[idx];
      }
      if (idx >= off + 188) continue;
      final pointer = ts[idx];
      idx += 1 + pointer;
      if (idx + 3 >= off + 188) continue;

      if (pid == 0 && ts[idx] == 0x00) {
        // PAT
        final sectionLen = ((ts[idx + 1] & 0x0F) << 8) | ts[idx + 2];
        int p = idx + 8;
        final end = idx + 3 + sectionLen - 4;
        while (p + 4 <= end && p + 4 <= off + 188) {
          final progNum = (ts[p] << 8) | ts[p + 1];
          final mappedPid = ((ts[p + 2] & 0x1F) << 8) | ts[p + 3];
          if (progNum != 0) {
            pmtPid = mappedPid;
            break;
          }
          p += 4;
        }
      } else if (pmtPid != null && pid == pmtPid && ts[idx] == 0x02) {
        // PMT
        final sectionLen = ((ts[idx + 1] & 0x0F) << 8) | ts[idx + 2];
        final progInfoLen = ((ts[idx + 10] & 0x0F) << 8) | ts[idx + 11];
        int p = idx + 12 + progInfoLen;
        final end = idx + 3 + sectionLen - 4;
        while (p + 5 <= end && p + 5 <= off + 188) {
          final streamType = ts[p];
          final esPid = ((ts[p + 1] & 0x1F) << 8) | ts[p + 2];
          final esInfoLen = ((ts[p + 3] & 0x0F) << 8) | ts[p + 4];
          // 0x0F = ADTS AAC, 0x11 = LATM AAC, 0x03/0x04 = MP3
          if (streamType == 0x0F || streamType == 0x11 || streamType == 0x03 || streamType == 0x04) {
            return esPid;
          }
          p += 5 + esInfoLen;
        }
      }
    }
    return null;
  }

  /// Extracts raw ADTS AAC PES payload bytes for the given audio PID.
  List<int> _extractAacFromMpegTs(List<int> ts, int audioPid) {
    final out = <int>[];
    bool inPes = false;
    int pesHeaderSkip = 0;

    for (int off = 0; off + 188 <= ts.length; off += 188) {
      if (ts[off] != 0x47) continue;
      final pid = ((ts[off + 1] & 0x1F) << 8) | ts[off + 2];
      if (pid != audioPid) continue;
      final pusi = (ts[off + 1] & 0x40) != 0;
      final afc = (ts[off + 3] >> 4) & 0x03;
      if (afc == 0 || afc == 2) continue;

      int idx = off + 4;
      if (afc == 3) {
        idx += 1 + ts[idx];
      }
      if (idx >= off + 188) continue;

      if (pusi) {
        // New PES header: 00 00 01 <stream_id> <len_hi> <len_lo> <flags1> <flags2> <hdr_len>
        if (idx + 9 <= off + 188 &&
            ts[idx] == 0x00 &&
            ts[idx + 1] == 0x00 &&
            ts[idx + 2] == 0x01) {
          final hdrDataLen = ts[idx + 8];
          idx += 9 + hdrDataLen;
          inPes = true;
          if (idx > off + 188) {
            pesHeaderSkip = idx - (off + 188);
            continue;
          }
          pesHeaderSkip = 0;
        }
      } else if (pesHeaderSkip > 0) {
        idx += pesHeaderSkip;
        if (idx > off + 188) {
          pesHeaderSkip = idx - (off + 188);
          continue;
        }
        pesHeaderSkip = 0;
      }

      if (inPes && idx < off + 188) {
        out.addAll(ts.sublist(idx, off + 188));
      }
    }
    return out;
  }

  void _togglePauseRecording() {
    if (!_isRecording) return;
    setState(() => _isRecordingPaused = !_isRecordingPaused);
  }

  Future<void> _stopRecording() async {
    _stopHlsLoop = true;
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
    try {
      await _recordingPlayer.setFilePath(path);
      unawaited(_recordingPlayer.play().catchError((Object _) {}));
    } catch (_) {
      if (!mounted) return;
      setState(() => _playingRecordingPath = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر تشغيل التسجيل'),
          backgroundColor: AppColors.error,
        ),
      );
    }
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
    _stopHlsLoop = true;
    _recordingTimer?.cancel();
    _radioStateSub?.cancel();
    _radioEventSub?.cancel();
    _recordingStateSub?.cancel();
    final sub = _recordStreamSub;
    final sink = _recordSink;
    _recordStreamSub = null;
    _recordSink = null;
    // Stop the source first, then flush buffered bytes before closing so the
    // last part of an in-progress recording isn't lost.
    unawaited(() async {
      try {
        await sub?.cancel();
        await sink?.flush();
        await sink?.close();
      } catch (_) {}
    }());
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
                        'استمع وسجّل من القاهرة والسعودية والسنة النبوية',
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
            final hasErrorHere = _errorStationId == station.id;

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
                              : hasErrorHere
                                  ? 'تعذر الاتصال بالبث • اضغط لإعادة المحاولة'
                                  : station.subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: isBufferingHere
                                ? station.color
                                : hasErrorHere
                                    ? AppColors.error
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
                        name.replaceAll('.mp3', '').replaceAll('.aac', ''),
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
