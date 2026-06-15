import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'models/conversion_state.dart';
import 'models/history_entry.dart';
import 'services/history_service.dart';
import 'services/music_service.dart';
import 'services/spotify_service.dart';
import 'services/youtube_music_service.dart';
import 'services/tidal_service.dart';
import 'history_page.dart';
import 'prefs_keys.dart';
import 'settings_page.dart';
import 'utils.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(kThemeModeKey);
    if (value != null) {
      setState(() {
        _themeMode = switch (value) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
      });
    }
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kThemeModeKey, switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UniTunes',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: _themeMode,
      home: HomePage(themeMode: _themeMode, onThemeModeChanged: _setThemeMode),
    );
  }
}

class HomePage extends StatefulWidget {
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  const HomePage({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  ConversionState _conversion = const Idle();
  String? _lastSourceId;
  int _conversionCount = 0;
  String _shareTargetType = 'youtube_music';
  String _defaultAction = 'share';
  bool _launchedFromShare = false;

  late StreamSubscription _intentSub;
  StreamSubscription? _targetEventSub;
  List<MusicService> _services = [];
  HistoryService? _historyService;
  List<HistoryEntry> _recentEntries = [];

  final _pasteController = TextEditingController();
  final _servicesReady = Completer<void>();
  String? _pendingLink;
  String? _lastSharedLink;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;

  static const _targetChannel = MethodChannel(
    'io.github.zocrit.unitunes/share_target',
  );
  static const _targetEvents = EventChannel(
    'io.github.zocrit.unitunes/share_target_events',
  );

  MusicService? get _target =>
      _services.where((s) => s.id == _shareTargetType).firstOrNull;

  bool get _useMinimalOverlay =>
      _launchedFromShare && (_defaultAction == 'copy' || _defaultAction == 'share');

  void _setConversion(ConversionState value) {
    setState(() {
      _conversion = value;
      if (value is Converting) {
        if (value.sourceId != null) _lastSourceId = value.sourceId;
        if (!_pulseController.isAnimating) {
          _pulseController.value = 0.0;
          _pulseController.repeat(reverse: true);
        }
      } else {
        _pulseController.stop();
        _pulseController.animateTo(0.5, duration: const Duration(milliseconds: 200));
      }
    });
  }

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseScale = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _listenForTargetChanges();
    _initServices();

    ReceiveSharingIntent.instance.getInitialMedia().then(_handleSharedItems, onError: (e) {
      debugPrint('initial share failed: $e');
      if (mounted) _setError("Couldn't read shared link");
    });
    _intentSub = ReceiveSharingIntent.instance.getMediaStream().listen(
      _handleSharedItems,
      onError: (e) {
        debugPrint('share stream failed: $e');
        if (mounted) _setError("Couldn't read shared link");
      },
    );
  }

  Future<void> _fetchShareTarget() async {
    try {
      final result = await _targetChannel.invokeMethod<String>(
        'getShareTargetType',
      );
      if (result != null) setState(() => _shareTargetType = result);
    } catch (e) {
      debugPrint('share target fetch failed: $e');
    }
  }

  void _listenForTargetChanges() {
    _targetEventSub = _targetEvents.receiveBroadcastStream().listen((event) {
      if (event is String) setState(() => _shareTargetType = event);
    }, onError: (e) {
      debugPrint('target event stream failed: $e');
    });
  }

  Future<void> _initServices() async {
    final prefs = await SharedPreferences.getInstance();
    _defaultAction = prefs.getString(kDefaultActionKey) ?? 'share';
    _shareTargetType = prefs.getString(kDefaultTargetKey) ?? _shareTargetType;
    await _fetchShareTarget();

    const clientId = String.fromEnvironment(
      'SPOTIFY_CLIENT_ID',
      defaultValue: '',
    );
    const clientSecret = String.fromEnvironment(
      'SPOTIFY_CLIENT_SECRET',
      defaultValue: '',
    );

    SpotifyService spotifyService;
    if (clientId.isNotEmpty && clientSecret.isNotEmpty) {
      try {
        spotifyService = await SpotifyService.create(clientId, clientSecret);
      } catch (e) {
        debugPrint('Failed to init Spotify with API, using scraping only: $e');
        spotifyService = SpotifyService();
      }
    } else {
      spotifyService = SpotifyService();
    }

    _services = [spotifyService, YoutubeMusicService(), TidalService()];

    _servicesReady.complete();
    final historyService = HistoryService(prefs);
    if (!mounted) return;
    setState(() {
      _historyService = historyService;
      _recentEntries = historyService.load();
    });

    if (_pendingLink != null) {
      final link = _pendingLink!;
      _pendingLink = null;
      _convertLink(link);
    }
  }

  static final _urlPattern = RegExp(r'https?://\S+');

  Future<void> _handleSharedItems(List<SharedMediaFile> items) async {
    if (items.isEmpty) return;
    final link = await _extractLink(items);
    if (link == _lastSharedLink) return;
    _lastSharedLink = link;
    _launchedFromShare = true;
    await _convertLink(link);
    _lastSharedLink = null;
    ReceiveSharingIntent.instance.reset();
  }

  Future<String> _extractLink(List<SharedMediaFile> items) async {
    for (final item in items) {
      if (_urlPattern.hasMatch(item.path)) return item.path;
    }
    for (final item in items) {
      final msg = item.message;
      if (msg != null && _urlPattern.hasMatch(msg)) return msg;
    }
    // Some apps (e.g. Tidal) put the URL in EXTRA_TEXT but the plugin
    // discards it when EXTRA_STREAM is also present. Read it directly.
    try {
      final extraText = await _targetChannel.invokeMethod<String>('getShareText');
      if (extraText != null) return extraText;
    } catch (e) {
      debugPrint('extra share text failed: $e');
    }
    return items.first.path;
  }

  static String _cleanLink(String text) {
    final raw = _urlPattern.firstMatch(text)?.group(0);
    if (raw == null) return text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.queryParameters.containsKey('si')) return raw;
    final params = Map.of(uri.queryParameters)..remove('si');
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      path: uri.path,
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  Future<void> _convertLink(String shared) async {
    final text = _cleanLink(shared);
    _lastSourceId = null;
    if (!_servicesReady.isCompleted) {
      _pendingLink = text;
      _setConversion(Converting(link: text));
      return;
    }

    final id = ++_conversionCount;
    bool stale() => !mounted || id != _conversionCount;

    _setConversion(Converting(link: text));

    final source = _services.where((s) => s.detect(text)).firstOrNull;
    if (source == null) {
      _failConversion('Unsupported link');
      return;
    }

    final target = _target;
    if (target == null) {
      _failConversion('Unknown target service');
      return;
    }

    if (source.id == target.id) {
      _failConversion('This link is already from ${source.displayName}');
      return;
    }

    _setConversion(Converting(link: text, sourceId: source.id));

    final cached =
        _recentEntries
            .where((e) =>
                e.sourceUrl == text &&
                e.sourceId == source.id &&
                e.targetId == target.id)
            .firstOrNull;
    if (cached != null) {
      _handleResult(cached);
      return;
    }

    try {
      final params = await source.parse(text);
      if (stale()) return;
      if (params == null) {
        _failConversion('Could not parse ${source.displayName} link');
        return;
      }

      _setConversion(Converting(link: text, imageUrl: params.imageUrl, sourceId: source.id));

      final searchResult = await target.search(params);
      if (stale()) return;

      if (searchResult.results.isNotEmpty) {
        final item = searchResult.results.first;
        final entry = HistoryEntry(
          title: item.title,
          sourceUrl: text,
          targetUrl: item.url,
          sourceId: source.id,
          targetId: target.id,
          type: params.type,
          timestamp: DateTime.now(),
          imageUrl: params.imageUrl,
          artist: params.artist,
        );
        await _historyService?.add(entry);
        if (stale()) return;
        _handleResult(entry);
      } else {
        _failConversion('No results found');
      }
    } catch (e) {
      debugPrint('conversion failed: $e');
      if (stale()) return;
      _failConversion('Conversion failed');
    }
  }

  void _setError(String message) {
    final img = switch (_conversion) {
      Converting(:final imageUrl) => imageUrl,
      _ => null,
    };
    _setConversion(ConversionError(message: message, imageUrl: img));
  }

  void _failConversion(String message) {
    if (_useMinimalOverlay) {
      Fluttertoast.showToast(msg: message);
      _exitOrReset();
    } else {
      _setError(message);
    }
  }

  void _handleResult(HistoryEntry entry) {
    switch (_defaultAction) {
      case 'copy':
        _copyAndFinish(entry.targetUrl);
      case 'share':
        _shareAndFinish(entry.targetUrl);
      case 'open':
        _openAndFinish(entry.targetUrl);
      case 'show':
        _setConversion(Converted(entry: entry));
      default: // 'ask'
        _setConversion(Converted(entry: entry));
        _showActionSheet(entry);
    }
  }

  void _showActionSheet(HistoryEntry entry) {
    showEntryActionSheet(
      context,
      title: entry.title,
      targetLabel: _target?.displayName ?? 'target',
      onCopy: () => _copyAndFinish(entry.targetUrl),
      onShare: () => _shareAndFinish(entry.targetUrl),
      onOpen: () => _openAndFinish(entry.targetUrl),
      onShowDetails: () => _setConversion(Converted(entry: entry)),
    );
  }

  Future<void> _copyAndFinish(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    if (_launchedFromShare) {
      Fluttertoast.showToast(msg: 'Link copied to clipboard');
      if (_useMinimalOverlay) {
        _setConversion(const Idle());
        await Future.delayed(const Duration(milliseconds: 600));
        if (!mounted) return;
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Link copied to clipboard')),
      );
    }
    _exitOrReset();
  }

  Future<void> _shareAndFinish(String url) async {
    if (_useMinimalOverlay) _setConversion(const Idle());
    await shareLink(url);
    _exitOrReset();
  }

  Future<void> _openAndFinish(String url) async {
    await openLink(url);
    _exitOrReset();
  }

  void _exitOrReset() {
    final shouldExit = _launchedFromShare;
    _launchedFromShare = false;
    if (shouldExit) {
      SystemNavigator.pop();
    } else {
      _conversionCount++;
      _setConversion(const Idle());
      if (_historyService != null) {
        setState(() => _recentEntries = _historyService!.load());
      }
    }
  }

  Future<void> _setDefaultAction(String action) async {
    setState(() => _defaultAction = action);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kDefaultActionKey, action);
  }

  Future<void> _setDefaultTarget(String targetId) async {
    setState(() => _shareTargetType = targetId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kDefaultTargetKey, targetId);
  }

  void _submitPastedLink() {
    final text = _pasteController.text.trim();
    if (text.isEmpty) return;
    _pasteController.clear();
    _convertLink(text);
  }

  Widget _buildArtwork(String? imageUrl) {
    if (imageUrl == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          imageUrl,
          width: 200,
          height: 200,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox(
            width: 200,
            height: 200,
            child: Center(child: Icon(Icons.music_note, size: 48)),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _intentSub.cancel();
    _targetEventSub?.cancel();
    _pasteController.dispose();
    super.dispose();
  }

  Widget _buildOverlay() {
    final converting = _conversion is Converting;
    final sourceColor = _lastSourceId != null ? _services.colorFor(_lastSourceId!) : null;
    final targetColor = _services.colorFor(_shareTargetType);

    return SizedBox.expand(
      child: ColoredBox(
        color: Colors.black54,
        child: Align(
          alignment: const Alignment(0, -0.5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_lastSourceId != null) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _eye(sourceColor, open: converting),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: converting
                          ? const Padding(
                              key: ValueKey('arrow'),
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Icon(Icons.arrow_forward, color: Colors.white70, size: 16),
                            )
                          : const SizedBox(key: ValueKey('spacer'), width: 32, height: 20),
                    ),
                    _eye(targetColor, open: true),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              TweenAnimationBuilder<double>(
                key: ValueKey('blend$_conversionCount'),
                tween: Tween(end: converting ? 0.0 : 1.0),
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                builder: (context, blend, child) {
                  Widget note = child!;
                  if (blend > 0 && sourceColor != null && targetColor != null) {
                    note = ShaderMask(
                      shaderCallback: (bounds) => LinearGradient(
                        colors: [
                          Color.lerp(Colors.white, sourceColor, blend)!,
                          Color.lerp(Colors.white, targetColor, blend)!,
                        ],
                      ).createShader(bounds),
                      child: note,
                    );
                  }
                  return ScaleTransition(scale: _pulseScale, child: note);
                },
                child: const Icon(Icons.music_note, color: Colors.white, size: 32),
              ),
              const SizedBox(height: 4),
              TweenAnimationBuilder<double>(
                key: ValueKey('curve$_conversionCount'),
                tween: Tween(end: converting ? 0.0 : 1.0),
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOut,
                builder: (context, curve, _) {
                  return CustomPaint(
                    size: const Size(160, 44),
                    painter: _SmilePainter(
                      text: converting ? 'Converting...' : 'Converted!',
                      curve: curve,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eye(Color? color, {required bool open}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      width: 20,
      height: open ? 20 : 4,
      decoration: BoxDecoration(
        color: color ?? Colors.grey,
        borderRadius: BorderRadius.circular(open ? 10 : 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final inputRadius = BorderRadius.circular(12);

    return PopScope(
      canPop: _conversion is Idle,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitOrReset();
      },
      child: _useMinimalOverlay ? _buildOverlay() : Scaffold(
        appBar: AppBar(
          centerTitle: true,
          title: const Text('UniTunes'),
          actions: [
            IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (_) => SettingsPage(
                          defaultAction: _defaultAction,
                          themeMode: widget.themeMode,
                          onThemeModeChanged: widget.onThemeModeChanged,
                          onDefaultActionChanged: _setDefaultAction,
                        ),
                  ),
                );
              },
            ),
          ],
        ),
        body: switch (_conversion) {
          Idle() => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                TextField(
                  controller: _pasteController,
                  decoration: InputDecoration(
                    hintText: 'Paste a music link...',
                    filled: true,
                    fillColor: colorScheme.surfaceContainerLowest,
                    border: OutlineInputBorder(
                      borderRadius: inputRadius,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: inputRadius,
                      borderSide: BorderSide(color: colorScheme.outline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: inputRadius,
                      borderSide: BorderSide(
                        color: colorScheme.primary,
                        width: 2,
                      ),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        Icons.arrow_forward,
                        color: colorScheme.primary,
                      ),
                      onPressed: _submitPastedLink,
                    ),
                  ),
                  onSubmitted: (_) => _submitPastedLink(),
                ),
                if (_services.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: constraints.maxWidth,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children:
                                _services.map((s) {
                                  final isSelected =
                                      s.id == _shareTargetType;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: ChoiceChip(
                                      showCheckmark: false,
                                      label: Text(s.displayName),
                                      selected: isSelected,
                                      selectedColor:
                                          colorScheme.primaryContainer,
                                      labelStyle: TextStyle(
                                        color: isSelected
                                            ? colorScheme
                                                .onPrimaryContainer
                                            : colorScheme
                                                .onSurfaceVariant,
                                      ),
                                      side: isSelected
                                          ? BorderSide.none
                                          : BorderSide(
                                              color: colorScheme.outline,
                                            ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: inputRadius,
                                      ),
                                      onSelected:
                                          (_) => _setDefaultTarget(s.id),
                                    ),
                                  );
                                }).toList(),
                          ),
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 24),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const kHeaderHeight = 48.0;
                      const kTileHeight = 72.0;
                      final available =
                          constraints.maxHeight - kHeaderHeight;
                      final maxItems = (available / kTileHeight)
                          .floor()
                          .clamp(0, 10);
                      final itemCount = min(
                        _recentEntries.length,
                        maxItems,
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Recent',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      color:
                                          colorScheme.onSurfaceVariant,
                                      letterSpacing: 0.5,
                                    ),
                              ),
                              TextButton(
                                onPressed:
                                    _historyService == null
                                        ? null
                                        : () async {
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder:
                                                  (_) => HistoryPage(
                                                    historyService:
                                                        _historyService!,
                                                    services: _services,
                                                  ),
                                            ),
                                          );
                                          setState(() {
                                            _recentEntries =
                                                _historyService!.load();
                                          });
                                        },
                                child: const Text('See all'),
                              ),
                            ],
                          ),
                          if (_recentEntries.isEmpty)
                            Expanded(
                              child: Center(
                                child: Text(
                                  'No conversions yet',
                                  style: TextStyle(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            )
                          else
                            Expanded(
                              child: ListView.builder(
                                physics:
                                    const NeverScrollableScrollPhysics(),
                                itemCount: itemCount,
                                itemBuilder: (context, index) {
                                  final entry = _recentEntries[index];
                                  return HistoryTile(
                                    entry: entry,
                                    targetName: _services.displayNameFor(
                                      entry.targetId,
                                    ),
                                    onTap:
                                        () => showBrowseActionSheet(
                                          context, entry, _services,
                                        ),
                                  );
                                },
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Converted(:final entry) => ConversionDetailContent(
            entry: entry,
            services: _services,
          ),
          Converting(:final imageUrl) => Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildArtwork(imageUrl),
                  const CircularProgressIndicator(),
                ],
              ),
            ),
          ),
          ConversionError(:final message, :final imageUrl) => Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildArtwork(imageUrl),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colorScheme.error,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        },
      ),
    );
  }
}

class _SmilePainter extends CustomPainter {
  final String text;
  final double curve;

  const _SmilePainter({required this.text, required this.curve});

  @override
  void paint(Canvas canvas, Size size) {
    const style = TextStyle(
      fontFamily: 'Helvetica',
      color: Colors.white70,
      fontSize: 14,
      fontWeight: FontWeight.normal,
    );

    const spacing = 1.5;

    final painters = <TextPainter>[];
    for (var i = 0; i < text.length; i++) {
      final tp = TextPainter(
        text: TextSpan(text: text[i], style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      painters.add(tp);
    }

    // Center based on the text without trailing dots so the "C" in
    // "Converting..." and "Converted!" stays at the same x position.
    final anchorLen = text.endsWith('...') ? text.length - 3 : text.length;
    var anchorWidth = 0.0;
    for (var i = 0; i < anchorLen; i++) {
      anchorWidth += painters[i].width;
    }
    anchorWidth += spacing * (anchorLen - 1);

    final depth = 16.0 * curve;
    var x = (size.width - anchorWidth) / 2;

    for (var i = 0; i < text.length; i++) {
      final tp = painters[i];
      final charCenter = x + tp.width / 2;
      final t = (charCenter - size.width / 2) / (anchorWidth / 2);
      final y = (size.height - 14) / 2 - depth * t * t;
      final angle = atan(-4 * depth * t / anchorWidth);

      canvas.save();
      canvas.translate(charCenter, y);
      canvas.rotate(angle);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();

      x += tp.width + spacing;
    }
  }

  @override
  bool shouldRepaint(_SmilePainter old) => old.text != text || old.curve != curve;
}
