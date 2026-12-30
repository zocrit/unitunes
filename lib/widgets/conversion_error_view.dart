import 'package:flutter/material.dart';
import '../models/conversion_state.dart';
import 'artwork.dart';

class ConversionErrorView extends StatelessWidget {
  final ConversionError error;
  final VoidCallback onBack;
  final VoidCallback onRetry;

  const ConversionErrorView({
    super.key,
    required this.error,
    required this.onBack,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Artwork(error.imageUrl),
            Text(
              error.message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: onBack,
                  child: const Text('Back'),
                ),
                if (error.canRetry)
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
