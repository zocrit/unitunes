import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'models/conversion_state.dart';
import 'models/default_action.dart';
import 'models/history_entry.dart';
import 'services/history_service.dart';
import 'services/music_service.dart';
import 'services/spotify_service.dart';
import 'services/youtube_music_service.dart';
import 'services/tidal_service.dart';
import 'pages/history_page.dart';
import 'widgets/artwork.dart';
import 'widgets/entry_actions.dart';
import 'widgets/entry_detail.dart';
import 'widgets/history_tile.dart';
import 'prefs_keys.dart';
import 'pages/settings_page.dart';
import 'utils.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MyApp(prefs: await SharedPreferences.getInstance()));
}

class MyApp extends StatefulWidget {
  final SharedPreferences prefs;

  const MyApp({super.key, required this.prefs});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late ThemeMode _themeMode =
      ThemeMode.values.asNameMap()[widget.prefs.getString(kThemeModeKey)] ??
      ThemeMode.system;

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
    widget.prefs.setString(kThemeModeKey, mode.name);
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
      home: HomePage(
        prefs: widget.prefs,
        themeMode: _themeMode,
        onThemeModeChanged: _setThemeMode,
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  final SharedPreferences prefs;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  const HomePage({
    super.key,
    required this.prefs,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  ConversionState _conversion = const Idle();
  String? _lastSourceId;
  int _conversionCount = 0;
  late String _shareTargetType =
      widget.prefs.getString(kDefaultTargetKey) ?? 'youtube_music';
  late DefaultAction _defaultAction =
      DefaultAction.values.asNameMap()[widget.prefs.getString(
        kDefaultActionKey,
      )] ??
      DefaultAction.share;
  bool _launchedFromShare = false;
  bool _closing = false;

  late final StreamSubscription _intentSub;
  late final StreamSubscription _targetEventSub;
  final List<MusicService> _services = [
    SpotifyService(
      clientId: const String.fromEnvironment('SPOTIFY_CLIENT_ID'),
      clientSecret: const String.fromEnvironment('SPOTIFY_CLIENT_SECRET'),
    ),
    YoutubeMusicService(),
    TidalService(),
  ];
  late final _historyService = HistoryService(widget.prefs);
  late List<HistoryEntry> _recentEntries = _historyService.load();

  final _pasteController = TextEditingController();
  final _targetReady = Completer<void>();
  String? _lastSharedLink;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;

  static const _targetChannel = MethodChannel(
    'io.github.zocrit.unitunes/share_target',
  );
  static const _targetEvents = EventChannel(
    'io.github.zocrit.unitunes/share_target_events',
  );

  MusicService? get _target => _services.byId(_shareTargetType);

  bool get _useMinimalOverlay =>
      (_launchedFromShare || _closing) &&
      (_defaultAction == DefaultAction.copy ||
          _defaultAction == DefaultAction.share);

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
        _pulseController.animateTo(
          0.5,
          duration: const Duration(milliseconds: 200),
        );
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
    _fetchShareTarget().then((_) => _targetReady.complete());

    ReceiveSharingIntent.instance.getInitialMedia().then(
      _handleSharedItems,
      onError: (e) {
        debugPrint('initial share failed: $e');
        if (mounted) _setError("Couldn't read shared link");
      },
    );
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
      if (result != null && mounted) setState(() => _shareTargetType = result);
    } catch (e) {
      debugPrint('share target fetch failed: $e');
    }
  }

  void _listenForTargetChanges() {
    _targetEventSub = _targetEvents.receiveBroadcastStream().listen(
      (event) {
        if (event is String) setState(() => _shareTargetType = event);
      },
      onError: (e) {
        debugPrint('target event stream failed: $e');
      },
    );
  }

  static final _urlPattern = RegExp(r'https?://\S+');
  static final _trailingPunctuation = RegExp(r'''[.,;:!?)\]}'"]+$''');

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
      final extraText = await _targetChannel.invokeMethod<String>(
        'getShareText',
      );
      if (extraText != null) return extraText;
    } catch (e) {
      debugPrint('extra share text failed: $e');
    }
    return items.first.path;
  }

  static String _cleanLink(String text) {
    final raw = _urlPattern
        .firstMatch(text)
        ?.group(0)
        ?.replaceFirst(_trailingPunctuation, '');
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
    _closing = false;

    final id = ++_conversionCount;
    bool stale() => !mounted || id != _conversionCount;

    _setConversion(const Converting());
    await _targetReady.future;
    if (stale()) return;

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

    _setConversion(Converting(sourceId: source.id));

    final cached = _recentEntries
        .where(
          (e) =>
              e.sourceUrl == text &&
              e.sourceId == source.id &&
              e.targetId == target.id,
        )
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

      _setConversion(
        Converting(imageUrl: params.imageUrl, sourceId: source.id),
      );

      final match = await target.search(params);
      if (stale()) return;

      if (match != null) {
        final entry = HistoryEntry(
          title: match.title,
          sourceUrl: text,
          targetUrl: match.url,
          sourceId: source.id,
          targetId: target.id,
          timestamp: DateTime.now(),
          imageUrl: params.imageUrl,
          artist: params.artist,
        );
        await _historyService.add(entry);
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
      case DefaultAction.copy:
        _copyAndFinish(entry.targetUrl);
      case DefaultAction.share:
        _shareAndFinish(entry.targetUrl);
      case DefaultAction.open:
        _openAndFinish(entry.targetUrl);
      case DefaultAction.show:
        _setConversion(Converted(entry: entry));
      case DefaultAction.ask:
        _setConversion(Converted(entry: entry));
        _showActionSheet(entry);
    }
  }

  void _showActionSheet(HistoryEntry entry) {
    showEntryActionSheet(
      context,
      title: entry.title,
      targetLabel: _services.displayNameFor(entry.targetId),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Link copied to clipboard')));
    }
    _exitOrReset();
  }

  Future<void> _shareAndFinish(String url) async {
    if (_useMinimalOverlay) _setConversion(const Idle());
    await shareLink(url);
    if (mounted) _exitOrReset();
  }

  Future<void> _openAndFinish(String url) async {
    await openLink(url);
    if (mounted) _exitOrReset();
  }

  void _exitOrReset() {
    final shouldExit = _launchedFromShare;
    _launchedFromShare = false;
    if (shouldExit) {
      _closing = true;
      SystemNavigator.pop();
    } else {
      _conversionCount++;
      _recentEntries = _historyService.load();
      _setConversion(const Idle());
    }
  }

  void _setDefaultAction(DefaultAction action) {
    setState(() => _defaultAction = action);
    widget.prefs.setString(kDefaultActionKey, action.name);
  }

  void _setDefaultTarget(String targetId) {
    setState(() => _shareTargetType = targetId);
    widget.prefs.setString(kDefaultTargetKey, targetId);
  }

  void _submitPastedLink() {
    final text = _pasteController.text.trim();
    if (text.isEmpty) return;
    _pasteController.clear();
    _convertLink(text);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _intentSub.cancel();
    _targetEventSub.cancel();
    _pasteController.dispose();
    super.dispose();
  }

  Widget _buildOverlay() {
    final converting = _conversion is Converting;
    final sourceColor = _lastSourceId != null
        ? _services.colorFor(_lastSourceId!)
        : null;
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
                              child: Icon(
                                Icons.arrow_forward,
                                color: Colors.white70,
                                size: 16,
                              ),
                            )
                          : const SizedBox(
                              key: ValueKey('spacer'),
                              width: 32,
                              height: 20,
                            ),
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
                child: const Icon(
                  Icons.music_note,
                  color: Colors.white,
                  size: 32,
                ),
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
    return PopScope(
      canPop: _conversion is Idle,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitOrReset();
      },
      child: _useMinimalOverlay
          ? _buildOverlay()
          : Scaffold(
              appBar: AppBar(
                centerTitle: true,
                title: const Text('UniTunes'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.settings),
                    onPressed: _openSettings,
                  ),
                ],
              ),
              body: switch (_conversion) {
                Idle() => _buildHome(context),
                Converted(:final entry) => ConversionDetailContent(
                  entry: entry,
                  services: _services,
                ),
                Converting(:final imageUrl) => _buildStatus(
                  imageUrl,
                  const CircularProgressIndicator(),
                ),
                ConversionError(:final message, :final imageUrl) =>
                  _buildStatus(
                    imageUrl,
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 14,
                      ),
                    ),
                  ),
              },
            ),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          defaultAction: _defaultAction,
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          onDefaultActionChanged: _setDefaultAction,
        ),
      ),
    );
  }

  Future<void> _openHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            HistoryPage(historyService: _historyService, services: _services),
      ),
    );
    if (mounted) setState(() => _recentEntries = _historyService.load());
  }

  Widget _buildStatus(String? imageUrl, Widget child) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Artwork(imageUrl), child],
        ),
      ),
    );
  }

  Widget _buildHome(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(12);

    return Padding(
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
              border: OutlineInputBorder(borderRadius: radius),
              enabledBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: colorScheme.outline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: colorScheme.primary, width: 2),
              ),
              suffixIcon: IconButton(
                icon: Icon(Icons.arrow_forward, color: colorScheme.primary),
                onPressed: _submitPastedLink,
              ),
            ),
            onSubmitted: (_) => _submitPastedLink(),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final s in _services) _targetChip(s, colorScheme, radius),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  letterSpacing: 0.5,
                ),
              ),
              TextButton(onPressed: _openHistory, child: const Text('See all')),
            ],
          ),
          Expanded(
            child: _recentEntries.isEmpty
                ? Center(
                    child: Text(
                      'No conversions yet',
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    itemCount: min(_recentEntries.length, 10),
                    itemBuilder: (context, index) {
                      final entry = _recentEntries[index];
                      return HistoryTile(
                        entry: entry,
                        targetName: _services.displayNameFor(entry.targetId),
                        onTap: () =>
                            showBrowseActionSheet(context, entry, _services),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _targetChip(
    MusicService s,
    ColorScheme colorScheme,
    BorderRadius radius,
  ) {
    final isSelected = s.id == _shareTargetType;
    return ChoiceChip(
      showCheckmark: false,
      label: Text(s.displayName),
      selected: isSelected,
      selectedColor: colorScheme.primaryContainer,
      labelStyle: TextStyle(
        color: isSelected
            ? colorScheme.onPrimaryContainer
            : colorScheme.onSurfaceVariant,
      ),
      side: isSelected
          ? BorderSide.none
          : BorderSide(color: colorScheme.outline),
      shape: RoundedRectangleBorder(borderRadius: radius),
      onSelected: (_) => _setDefaultTarget(s.id),
    );
  }
}

class _SmilePainter extends CustomPainter {
  final String text;
  final double curve;

  const _SmilePainter({required this.text, required this.curve});

  @override
  void paint(Canvas canvas, Size size) {
    const style = TextStyle(color: Colors.white70, fontSize: 14);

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
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_SmilePainter old) =>
      old.text != text || old.curve != curve;
}
