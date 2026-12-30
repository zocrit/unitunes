import 'package:flutter/material.dart';
import '../services/music_service.dart';

class TargetChips extends StatelessWidget {
  final List<MusicService> services;
  final String selectedId;
  final ValueChanged<String> onSelected;

  const TargetChips({
    super.key,
    required this.services,
    required this.selectedId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      children: [for (final s in services) _chip(s, colorScheme)],
    );
  }

  Widget _chip(MusicService s, ColorScheme colorScheme) {
    final isSelected = s.id == selectedId;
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (_) => onSelected(s.id),
    );
  }
}
