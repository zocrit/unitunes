import 'package:flutter/material.dart';

class Artwork extends StatelessWidget {
  static final _radius = BorderRadius.circular(16);

  final String? url;

  const Artwork(this.url, {super.key});

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    if (url == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: _radius,
          boxShadow: [
            BoxShadow(
              color: Theme.of(
                context,
              ).colorScheme.shadow.withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: _radius,
          child: Image.network(
            url,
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
      ),
    );
  }
}
