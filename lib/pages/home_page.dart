import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../conversion_controller.dart';
import '../models/conversion_state.dart';
import '../models/default_action.dart';
import '../models/history_entry.dart';
import '../prefs_keys.dart';
import '../services/history_service.dart';
import '../services/music_service.dart';
import '../services/share_intents.dart';
import '../services/spotify_service.dart';
import '../services/tidal_service.dart';
import '../services/youtube_music_service.dart';
import '../utils.dart';
import '../widgets/artwork.dart';
import '../widgets/conversion_error_view.dart';
import '../widgets/conversion_overlay.dart';
import '../widgets/entry_actions.dart';
import '../widgets/entry_detail.dart';
import '../widgets/history_tile.dart';
import '../widgets/link_field.dart';
import '../widgets/target_chips.dart';
import 'history_page.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  final SharedPreferences prefs;
  final Share? initialShare;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  const HomePage({
    super.key,
    required this.prefs,
    required this.initialShare,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<MusicService> _services = [
    SpotifyService(
      clientId: const String.fromEnvironment('SPOTIFY_CLIENT_ID'),
      clientSecret: const String.fromEnvironment('SPOTIFY_CLIENT_SECRET'),
    ),
    YoutubeMusicService(),
    TidalService(token: const String.fromEnvironment('TIDAL_TOKEN')),
  ];
  late final _history = HistoryService(widget.prefs);
  late final _controller = ConversionController(
    services: _services,
    history: _history,
  );
  final _linkController = TextEditingController();
  late final StreamSubscription<Share> _shareSub;
  late final AppLifecycleListener _lifecycle;

  String get _defaultTarget =>
      widget.prefs.getString(kDefaultTargetKey) ?? 'youtube_music';
  DefaultAction get _defaultAction =>
      DefaultAction.values.asNameMap()[widget.prefs.getString(
        kDefaultActionKey,
      )] ??
      DefaultAction.share;

  bool get _fromShare => _controller.session?.fromShare ?? false;

  bool get _useMinimalOverlay =>
      _fromShare &&
      (_defaultAction == DefaultAction.copy ||
          _defaultAction == DefaultAction.share);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    final share = widget.initialShare;
    if (share != null) _convertShare(share);
    _shareSub = incomingShares().listen(
      (share) async {
        await _refresh();
        if (mounted) _convertShare(share);
      },
      onError: (e) {
        debugPrint('share stream failed: $e');
        Fluttertoast.showToast(msg: "Couldn't read shared link");
      },
    );
  }

  @override
  void dispose() {
    _shareSub.cancel();
    _lifecycle.dispose();
    _controller.dispose();
    _history.dispose();
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _history.reload();
    if (mounted) setState(() {});
  }

  void _convertShare(Share share) => _convert(
    share.text,
    targetId: share.targetId ?? _defaultTarget,
    fromShare: true,
  );

  void _convertTypedLink() {
    final text = _linkController.text.trim();
    if (text.isNotEmpty) _convert(text, targetId: _defaultTarget);
  }

  void _retry() {
    final session = _controller.session!;
    _convert(
      session.link,
      targetId: session.targetId,
      fromShare: session.fromShare,
    );
  }

  Future<void> _convert(
    String text, {
    required String targetId,
    bool fromShare = false,
  }) async {
    final result = await _controller.convert(
      text,
      targetId: targetId,
      fromShare: fromShare,
    );
    if (result is Converted && !fromShare) _linkController.clear();
    _onFinished(result);
  }

  void _onFinished(ConversionState? state) {
    switch (state) {
      case Converted(:final entry):
        _handleResult(entry);
      case ConversionError(:final message) when _useMinimalOverlay:
        Fluttertoast.showToast(msg: message);
        _close();
      default:
    }
  }

  void _handleResult(HistoryEntry entry) {
    switch (_defaultAction) {
      case DefaultAction.copy:
        _copyAndFinish(entry.targetUrl);
      case DefaultAction.share:
        _finishAfter(shareLink(entry.targetUrl));
      case DefaultAction.open:
        _finishAfter(openLink(entry.targetUrl));
      case DefaultAction.show:
        break;
      case DefaultAction.ask:
        showEntryActionSheet(
          context,
          title: entry.title,
          targetLabel: _services.displayNameFor(entry.targetId),
          onCopy: () => _copyAndFinish(entry.targetUrl),
          onShare: () => _finishAfter(shareLink(entry.targetUrl)),
          onOpen: () => _finishAfter(openLink(entry.targetUrl)),
          onShowDetails: () {},
        );
    }
  }

  void _copyAndFinish(String url) {
    copyLink(url);
    if (_useMinimalOverlay) {
      _finishAfter(Future.delayed(const Duration(milliseconds: 600)));
    } else {
      _close();
    }
  }

  Future<void> _finishAfter(Future<void> action) async {
    final session = _controller.session;
    await action;
    if (mounted && identical(session, _controller.session)) _close();
  }

  void _close() {
    if (_fromShare) {
      _controller.cancel();
      SystemNavigator.pop();
    } else {
      _controller.reset();
    }
  }

  void _setDefaultAction(DefaultAction action) {
    widget.prefs.setString(kDefaultActionKey, action.name);
    setState(() {});
  }

  void _setDefaultTarget(String targetId) {
    widget.prefs.setString(kDefaultTargetKey, targetId);
    setState(() {});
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

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HistoryPage(history: _history, services: _services),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => PopScope(
        canPop: _controller.state is Idle,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: _useMinimalOverlay ? _buildOverlay() : _buildScaffold(context),
      ),
    );
  }

  Widget _buildOverlay() {
    final session = _controller.session!;
    return ConversionOverlay(
      key: ObjectKey(session),
      sourceColor: session.source?.brandColor,
      targetColor: _services.colorFor(session.targetId),
      converted: _controller.state is Converted,
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: _controller.state is Idle
            ? null
            : BackButton(onPressed: _close),
        title: const Text('UniTunes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: _openSettings,
          ),
        ],
      ),
      body: switch (_controller.state) {
        Idle() => _buildHome(context),
        Converted(:final entry) => ConversionDetailContent(
          entry: entry,
          services: _services,
        ),
        Converting(:final imageUrl) => _buildProgress(imageUrl),
        final ConversionError error => ConversionErrorView(
          error: error,
          onBack: _close,
          onRetry: _retry,
        ),
      },
    );
  }

  Widget _buildProgress(String? imageUrl) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Artwork(imageUrl),
          const CircularProgressIndicator(semanticsLabel: 'Converting'),
        ],
      ),
    );
  }

  Widget _buildHome(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          LinkField(controller: _linkController, onSubmit: _convertTypedLink),
          const SizedBox(height: 16),
          _sectionLabel(context, 'Convert to'),
          const SizedBox(height: 8),
          TargetChips(
            services: _services,
            selectedId: _defaultTarget,
            onSelected: _setDefaultTarget,
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionLabel(context, 'Recent'),
              TextButton(onPressed: _openHistory, child: const Text('See all')),
            ],
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _history,
              builder: (context, _) => _recentList(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _recentList(BuildContext context) {
    final entries = _history.entries;
    if (entries.isEmpty) {
      return Center(
        child: Text(
          'No conversions yet',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: min(entries.length, 10),
      itemBuilder: (context, index) => HistoryTile(
        entry: entries[index],
        services: _services,
        history: _history,
        contentPadding: EdgeInsets.zero,
      ),
    );
  }
}
