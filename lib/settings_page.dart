import 'package:flutter/material.dart';
import 'models/default_action.dart';

class SettingsPage extends StatefulWidget {
  final DefaultAction defaultAction;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<DefaultAction> onDefaultActionChanged;

  const SettingsPage({
    super.key,
    required this.defaultAction,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onDefaultActionChanged,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late DefaultAction _selected;
  late ThemeMode _themeMode;

  static const _themeLabels = {
    ThemeMode.system: 'System default',
    ThemeMode.light: 'Light',
    ThemeMode.dark: 'Dark',
  };

  @override
  void initState() {
    super.initState();
    _selected = widget.defaultAction;
    _themeMode = widget.themeMode;
  }

  Future<T?> _pick<T>(String title, Map<T, String> options, T current) {
    return showDialog<T>(
      context: context,
      builder:
          (ctx) => SimpleDialog(
            title: Text(title),
            children: [
              RadioGroup<T>(
                groupValue: current,
                onChanged: (v) => Navigator.pop(ctx, v),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final entry in options.entries)
                      RadioListTile<T>(
                        title: Text(entry.value),
                        value: entry.key,
                      ),
                  ],
                ),
              ),
            ],
          ),
    );
  }

  Future<void> _showThemeDialog() async {
    final result = await _pick('Theme', _themeLabels, _themeMode);
    if (result != null) {
      setState(() => _themeMode = result);
      widget.onThemeModeChanged(result);
    }
  }

  Future<void> _showActionDialog() async {
    final result = await _pick('Default action', {
      for (final a in DefaultAction.values) a: a.label,
    }, _selected);
    if (result != null) {
      setState(() => _selected = result);
      widget.onDefaultActionChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            title: const Text('Theme'),
            subtitle: Text(_themeLabels[_themeMode]!),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showThemeDialog,
          ),
          ListTile(
            title: const Text('Default action'),
            subtitle: Text(_selected.label),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showActionDialog,
          ),
        ],
      ),
    );
  }
}
