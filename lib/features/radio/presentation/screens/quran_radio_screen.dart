import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/features/radio/data/radio_repository.dart';
import 'package:islamic_daily_tracker/features/radio/data/radio_station.dart';
import 'package:islamic_daily_tracker/features/radio/providers/radio_providers.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

enum _Status { idle, connecting, playing, paused, error }

/// Live Quran radio: featured stations + the mp3quran.net network, with
/// category chips, search, persisted favorites, a now-playing mini player
/// and recording. Lives in the shell's IndexedStack, so playback continues
/// across tab switches. Only one stream plays at a time.
class QuranRadioScreen extends ConsumerStatefulWidget {
  const QuranRadioScreen({super.key});

  @override
  ConsumerState<QuranRadioScreen> createState() => _QuranRadioScreenState();
}

class _QuranRadioScreenState extends ConsumerState<QuranRadioScreen> {
  final AudioPlayer _radioPlayer = AudioPlayer();
  final AudioPlayer _recordingPlayer = AudioPlayer();
  final TextEditingController _searchController = TextEditingController();

  RadioStation? _activeStation;
  _Status _status = _Status.idle;
  RadioCategoryGroup _group = RadioCategoryGroup.all;
  String _query = '';

  /// Incremented for each play request so late callbacks of an older
  /// request are ignored.
  int _playToken = 0;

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

  @override
  void initState() {
    super.initState();
    _loadRecordings();
    _radioStateSub = _radioPlayer.playerStateStream.listen((state) {
      if (!mounted || _activeStation == null) return;
      if (_status == _Status.error) return;
      final proc = state.processingState;
      final next = switch (proc) {
        ProcessingState.loading ||
        ProcessingState.buffering => _Status.connecting,
        ProcessingState.ready =>
          state.playing ? _Status.playing : _Status.paused,
        // A live stream that "completes" has dropped.
        ProcessingState.completed => _Status.error,
        ProcessingState.idle => _status,
      };
      if (next != _status) setState(() => _status = next);
    });
    // Network/stream errors after playback started (connection lost etc.).
    _radioEventSub = _radioPlayer.playbackEventStream.listen(
      (_) {},
      onError: (Object e, StackTrace _) => _onStreamError(_playToken),
    );
    _recordingStateSub = _recordingPlayer.playerStateStream.listen((state) {
      if (!mounted) return;
      if (state.processingState == ProcessingState.completed) {
        setState(() => _playingRecordingPath = null);
      }
    });
  }

  // ------------------------------------------------------------ playback

  Future<void> _play(RadioStation station) async {
    final token = ++_playToken;
    await _stopRecording();
    await _recordingPlayer.stop();
    if (!mounted) return;
    setState(() {
      _playingRecordingPath = null;
      _activeStation = station;
      _status = _Status.connecting;
    });

    try {
      await _radioPlayer.stop();
      await _radioPlayer
          .setUrl(station.url)
          .timeout(const Duration(seconds: 20));
      if (!mounted || token != _playToken) return;
      // play() completes only when playback stops, so it isn't awaited here;
      // its errors are still handled.
      unawaited(
        _radioPlayer.play().catchError((Object _) {
          _onStreamError(token);
        }),
      );
    } catch (_) {
      _onStreamError(token);
    }
  }

  Future<void> _stop() async {
    ++_playToken;
    await _stopRecording();
    await _radioPlayer.stop();
    if (!mounted) return;
    setState(() {
      _activeStation = null;
      _status = _Status.idle;
    });
  }

  Future<void> _togglePause() async {
    if (_status == _Status.playing) {
      await _radioPlayer.pause();
    } else if (_status == _Status.paused) {
      unawaited(
        _radioPlayer.play().catchError((Object _) {
          _onStreamError(_playToken);
        }),
      );
    } else if (_status == _Status.error && _activeStation != null) {
      await _play(_activeStation!);
    }
  }

  /// Tile tap: start this station, or stop it if it's the one playing.
  Future<void> _onStationTap(RadioStation station) async {
    final isActive = _activeStation?.id == station.id;
    if (isActive &&
        (_status == _Status.playing || _status == _Status.connecting)) {
      await _stop();
    } else if (isActive && _status == _Status.paused) {
      await _togglePause();
    } else {
      await _play(station);
    }
  }

  /// Keeps the failed station in the mini player with a retry button.
  void _onStreamError(int token) {
    if (!mounted || token != _playToken || _activeStation == null) return;
    unawaited(_radioPlayer.stop().catchError((Object _) {}));
    unawaited(_stopRecording());
    setState(() => _status = _Status.error);
  }

  // ----------------------------------------------------------- recording

  Future<void> _startRecording(RadioStation station) async {
    if (_isRecording) {
      await _stopRecording();
      return;
    }

    try {
      final dir = await _recordingsDir();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final prefix = station.name
          .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
          .replaceAll(RegExp(r'\s+'), '_');
      final safePrefix = prefix.length > 40 ? prefix.substring(0, 40) : prefix;
      final filePath =
          '${dir.path}/${safePrefix}_$ts.${station.isHls ? 'aac' : 'mp3'}';

      final sink = File(filePath).openWrite();
      final client = HttpClient();
      _recordHttpClient = client;
      _recordSink = sink;
      _stopHlsLoop = false;

      if (station.isHls) {
        unawaited(_recordHlsAudioLoop(client, station.url, sink));
      } else {
        final req = await client
            .getUrl(Uri.parse(station.url))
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
    final files =
        dir
            .listSync()
            .where((f) => f.path.endsWith('.mp3') || f.path.endsWith('.aac'))
            .toList()
          ..sort((a, b) => b.path.compareTo(a.path));
    if (!mounted) return;
    setState(() => _savedRecordings = files);
  }

  Future<String> _httpGetText(HttpClient client, String url) async {
    final req = await client
        .getUrl(Uri.parse(url))
        .timeout(const Duration(seconds: 10));
    final resp = await req.close().timeout(const Duration(seconds: 10));
    final bytes = await resp.fold<List<int>>([], (acc, b) => acc..addAll(b));
    return String.fromCharCodes(bytes);
  }

  Future<List<int>> _httpGetBytes(HttpClient client, String url) async {
    final req = await client
        .getUrl(Uri.parse(url))
        .timeout(const Duration(seconds: 10));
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
      final lines = masterText
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (masterText.contains('#EXT-X-STREAM-INF')) {
        // Pick first (lowest bandwidth) variant to minimize data usage
        for (int i = 0; i < lines.length; i++) {
          if (lines[i].startsWith('#EXT-X-STREAM-INF') &&
              i + 1 < lines.length) {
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
          if (streamType == 0x0F ||
              streamType == 0x11 ||
              streamType == 0x03 ||
              streamType == 0x04) {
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم حفظ التسجيل بنجاح')));
      }
    }
  }

  Future<void> _togglePlayRecording(String path) async {
    if (_playingRecordingPath == path) {
      await _recordingPlayer.stop();
      setState(() => _playingRecordingPath = null);
      return;
    }
    await _stopRecording();
    await _radioPlayer.stop();
    if (!mounted) return;
    setState(() {
      _activeStation = null;
      _status = _Status.idle;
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
    _searchController.dispose();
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

  // ---------------------------------------------------------------- UI

  Future<void> _refreshList() async {
    final ok = await ref.read(radioCatalogProvider.notifier).refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'تم تحديث قائمة الإذاعات'
              : 'تعذر التحديث، تُعرض القائمة المحفوظة',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(radioCatalogProvider);
    final favorites = ref.watch(radioFavoritesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إذاعة القرآن الكريم'),
        actions: [
          IconButton(
            key: const ValueKey('radio_refresh'),
            tooltip: 'تحديث قائمة الإذاعات',
            icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 18),
            onPressed: _refreshList,
          ),
        ],
      ),
      bottomNavigationBar: _activeStation == null ? null : _buildMiniPlayer(),
      body: catalogAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذر تحميل الإذاعات: $e')),
        data: (catalog) => _buildList(catalog, favorites),
      ),
    );
  }

  Widget _buildList(RadioCatalog catalog, Set<String> favorites) {
    final stations = filterStations(
      catalog.stations,
      group: _group,
      query: _query,
      favorites: favorites,
    );
    final showRecordings = _query.isEmpty && _group.id == 'all';

    return CustomScrollView(
      key: const ValueKey('radio_list'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(child: _buildSearch()),
        SliverToBoxAdapter(child: _buildChips()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
            child: Text(
              '${stations.length} إذاعة',
              key: const ValueKey('radio_count'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
        if (stations.isEmpty)
          SliverToBoxAdapter(child: _buildEmpty())
        else
          SliverList.builder(
            itemCount: stations.length,
            itemBuilder: (context, i) => _buildStationTile(
              stations[i],
              favorites.contains(stations[i].id),
            ),
          ),
        if (showRecordings && _savedRecordings.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 8),
              child: Text(
                'التسجيلات المحفوظة',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          SliverList.builder(
            itemCount: _savedRecordings.length,
            itemBuilder: (context, i) =>
                _buildRecordingTile(_savedRecordings[i]),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: TextField(
        key: const ValueKey('radio_search'),
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: 'ابحث عن قارئ أو إذاعة',
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          prefixIcon: const Padding(
            padding: EdgeInsets.all(14),
            child: FaIcon(
              FontAwesomeIcons.magnifyingGlass,
              size: 16,
              color: AppColors.primary,
            ),
          ),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  key: const ValueKey('radio_search_clear'),
                  tooltip: 'مسح البحث',
                  icon: const FaIcon(FontAwesomeIcons.xmark, size: 16),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildChips() {
    return SizedBox(
      height: 52,
      child: ListView(
        key: const ValueKey('radio_chips'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: [
          for (final g in RadioCategoryGroup.groups)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                key: ValueKey('radio_chip_${g.id}'),
                label: Text(g.label),
                avatar: g.id == 'favorites'
                    ? FaIcon(
                        FontAwesomeIcons.solidHeart,
                        size: 12,
                        color: _group.id == g.id
                            ? AppColors.textOnPrimary
                            : AppColors.error,
                      )
                    : null,
                selected: _group.id == g.id,
                showCheckmark: false,
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.cardBg,
                side: BorderSide(
                  color: _group.id == g.id
                      ? AppColors.primary
                      : AppColors.beigeDark,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                labelStyle: TextStyle(
                  color: _group.id == g.id
                      ? AppColors.textOnPrimary
                      : AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _group = g),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    final favoritesEmpty = _group.id == 'favorites' && _query.isEmpty;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          FaIcon(
            favoritesEmpty
                ? FontAwesomeIcons.heart
                : FontAwesomeIcons.magnifyingGlass,
            size: 32,
            color: AppColors.textLight,
          ),
          const SizedBox(height: 16),
          Text(
            favoritesEmpty
                ? 'لا توجد إذاعات مفضلة بعد.\nاضغط على القلب بجانب أي إذاعة لإضافتها.'
                : 'لا توجد إذاعات مطابقة',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.6),
          ),
        ],
      ),
    );
  }

  FaIconData _iconFor(RadioStation s) {
    switch (s.category) {
      case 'featured':
        return FontAwesomeIcons.towerBroadcast;
      case 'translation':
        return FontAwesomeIcons.language;
      case 'tafseer':
        return FontAwesomeIcons.bookOpen;
      case 'biography_of_the_prophet':
        return FontAwesomeIcons.mosque;
      case 'adhkar':
      case 'roqyah':
        return FontAwesomeIcons.handsPraying;
      case 'quran':
        return FontAwesomeIcons.bookQuran;
      default:
        return FontAwesomeIcons.radio;
    }
  }

  Widget _buildStationTile(RadioStation station, bool isFavorite) {
    final isActive = _activeStation?.id == station.id;
    final status = isActive ? _status : _Status.idle;
    final color = station.featured ? AppColors.goldDark : AppColors.primary;
    final subtitle = switch (status) {
      _Status.connecting => 'جاري الاتصال...',
      _Status.playing => 'يُبث الآن',
      _Status.paused => 'متوقف مؤقتاً',
      _Status.error => 'تعذر التشغيل • اضغط لإعادة المحاولة',
      _Status.idle =>
        station.subtitle ??
            (station.nameEn.isNotEmpty
                ? station.nameEn
                : RadioCategoryGroup.labelFor(station.category)),
    };

    return AppCard(
      key: ValueKey('radio_station_${station.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      border: isActive
          ? Border.all(
              color: status == _Status.error ? AppColors.error : color,
              width: 1.5,
            )
          : null,
      onTap: () => _onStationTap(station),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: status == _Status.connecting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: color,
                    ),
                  )
                : FaIcon(
                    status == _Status.playing
                        ? FontAwesomeIcons.volumeHigh
                        : _iconFor(station),
                    size: 18,
                    color: color,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  station.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: switch (status) {
                      _Status.error => AppColors.error,
                      _Status.idle => AppColors.textSecondary,
                      _ => color,
                    },
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('radio_fav_${station.id}'),
            tooltip: isFavorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
            onPressed: () =>
                ref.read(radioFavoritesProvider.notifier).toggle(station.id),
            icon: FaIcon(
              isFavorite ? FontAwesomeIcons.solidHeart : FontAwesomeIcons.heart,
              size: 18,
              color: isFavorite ? AppColors.error : AppColors.textLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniPlayer() {
    final station = _activeStation!;
    final status = _status;
    final statusText = switch (status) {
      _Status.connecting => 'جاري الاتصال بالبث...',
      _Status.playing =>
        _isRecording
            ? (_isRecordingPaused
                  ? 'التسجيل متوقف مؤقتاً • ${_formatDuration(_recordingSeconds)}'
                  : 'جاري التسجيل • ${_formatDuration(_recordingSeconds)}')
            : 'يُبث الآن',
      _Status.paused => 'متوقف مؤقتاً',
      _Status.error => 'تعذر تشغيل البث، تأكد من الاتصال',
      _Status.idle => '',
    };

    return Material(
      key: const ValueKey('radio_mini_player'),
      color: AppColors.primaryDark,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: status == _Status.connecting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.goldLight,
                        ),
                      )
                    : FaIcon(
                        status == _Status.error
                            ? FontAwesomeIcons.triangleExclamation
                            : FontAwesomeIcons.towerBroadcast,
                        size: 16,
                        color: AppColors.goldLight,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      station.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      statusText,
                      key: const ValueKey('radio_mini_status'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: status == _Status.error
                            ? const Color(0xFFFFCDD2)
                            : AppColors.goldLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (status == _Status.playing)
                _miniButton(
                  key: const ValueKey('radio_record'),
                  icon: _isRecording
                      ? (_isRecordingPaused
                            ? FontAwesomeIcons.play
                            : FontAwesomeIcons.pause)
                      : FontAwesomeIcons.solidCircleDot,
                  tooltip: _isRecording
                      ? (_isRecordingPaused
                            ? 'استئناف التسجيل'
                            : 'إيقاف التسجيل مؤقتاً')
                      : 'تسجيل البث',
                  color: _isRecording
                      ? AppColors.goldLight
                      : const Color(0xFFFF8A80),
                  onPressed: _isRecording
                      ? _togglePauseRecording
                      : () => _startRecording(station),
                ),
              if (_isRecording)
                _miniButton(
                  key: const ValueKey('radio_record_save'),
                  icon: FontAwesomeIcons.solidFloppyDisk,
                  tooltip: 'إنهاء التسجيل وحفظه',
                  onPressed: _stopRecording,
                ),
              if (status == _Status.error)
                _miniButton(
                  key: const ValueKey('radio_retry'),
                  icon: FontAwesomeIcons.rotateLeft,
                  tooltip: 'إعادة المحاولة',
                  onPressed: () => _play(station),
                )
              else if (status != _Status.connecting)
                _miniButton(
                  key: const ValueKey('radio_play_pause'),
                  icon: status == _Status.playing
                      ? FontAwesomeIcons.pause
                      : FontAwesomeIcons.play,
                  tooltip: status == _Status.playing ? 'إيقاف مؤقت' : 'تشغيل',
                  onPressed: _togglePause,
                ),
              _miniButton(
                key: const ValueKey('radio_stop'),
                icon: FontAwesomeIcons.stop,
                tooltip: 'إيقاف',
                onPressed: _stop,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniButton({
    required Key key,
    required FaIconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Color color = Colors.white,
  }) {
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: FaIcon(icon, size: 18, color: color),
    );
  }

  Widget _buildRecordingTile(FileSystemEntity file) {
    final name = file.path.split(Platform.pathSeparator).last;
    final isPlayingThis = _playingRecordingPath == file.path;
    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: isPlayingThis ? 'إيقاف' : 'تشغيل التسجيل',
            icon: FaIcon(
              isPlayingThis
                  ? FontAwesomeIcons.solidCircleStop
                  : FontAwesomeIcons.solidCirclePlay,
              color: AppColors.primary,
              size: 22,
            ),
            onPressed: () => _togglePlayRecording(file.path),
          ),
          Expanded(
            child: Text(
              name
                  .replaceAll('.mp3', '')
                  .replaceAll('.aac', '')
                  .replaceAll('_', ' '),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: 'حذف التسجيل',
            icon: const FaIcon(
              FontAwesomeIcons.trashCan,
              color: AppColors.error,
              size: 16,
            ),
            onPressed: () => _confirmDeleteRecording(file.path),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteRecording(String path) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف التسجيل؟'),
        content: const Text('سيُحذف ملف التسجيل من الجهاز نهائياً.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف التسجيل'),
          ),
        ],
      ),
    );
    if (ok == true) await _deleteRecording(path);
  }
}
