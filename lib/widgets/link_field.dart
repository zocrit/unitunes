import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LinkField extends StatelessWidget {
  static final _radius = BorderRadius.circular(12);

  final TextEditingController controller;
  final VoidCallback onSubmit;

  const LinkField({
    super.key,
    required this.controller,
    required this.onSubmit,
  });

  Future<void> _paste(BuildContext context) async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (context.mounted && text != null) controller.text = text.trim();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.go,
      autocorrect: false,
      decoration: InputDecoration(
        hintText: 'Paste a music link...',
        filled: true,
        fillColor: colorScheme.surfaceContainerLowest,
        border: OutlineInputBorder(borderRadius: _radius),
        enabledBorder: OutlineInputBorder(
          borderRadius: _radius,
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: _radius,
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.content_paste),
              tooltip: 'Paste',
              onPressed: () => _paste(context),
            ),
            IconButton(
              icon: Icon(Icons.arrow_forward, color: colorScheme.primary),
              tooltip: 'Convert',
              onPressed: onSubmit,
            ),
          ],
        ),
      ),
      onSubmitted: (_) => onSubmit(),
    );
  }
}
