import 'package:flutter/material.dart';
import 'smile_painter.dart';

class ConversionOverlay extends StatefulWidget {
  final Color? sourceColor;
  final Color? targetColor;
  final bool converted;

  const ConversionOverlay({
    super.key,
    required this.sourceColor,
    required this.targetColor,
    required this.converted,
  });

  @override
  State<ConversionOverlay> createState() => _ConversionOverlayState();
}

class _ConversionOverlayState extends State<ConversionOverlay>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final _pulseScale = Tween<double>(
    begin: 0.85,
    end: 1.15,
  ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut));

  @override
  void initState() {
    super.initState();
    if (widget.converted) {
      _pulse.value = 0.5;
    } else {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(ConversionOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.converted && !oldWidget.converted) {
      _pulse.animateTo(0.5, duration: const Duration(milliseconds: 200));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ColoredBox(
        color: const Color(0xCC000000),
        child: Align(
          alignment: const Alignment(0, -0.5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.sourceColor != null) ...[
                _eyes(),
                const SizedBox(height: 10),
              ],
              _note(),
              const SizedBox(height: 4),
              _smile(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eyes() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _eye(widget.sourceColor, open: !widget.converted),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: widget.converted
              ? const SizedBox(key: ValueKey('spacer'), width: 32, height: 20)
              : const Padding(
                  key: ValueKey('arrow'),
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.arrow_forward,
                    color: Colors.white70,
                    size: 16,
                  ),
                ),
        ),
        _eye(widget.targetColor, open: true),
      ],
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

  Widget _note() {
    final sourceColor = widget.sourceColor;
    final targetColor = widget.targetColor;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.converted ? 1.0 : 0.0),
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
    );
  }

  Widget _smile(BuildContext context) {
    final text = widget.converted ? 'Converted!' : 'Converting...';
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2);
    final fontSize = scaler.scale(14);
    return Semantics(
      label: text,
      liveRegion: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: widget.converted ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        builder: (context, curve, _) => CustomPaint(
          size: const Size(160, 44) * (fontSize / 14),
          painter: SmilePainter(text: text, curve: curve, fontSize: fontSize),
        ),
      ),
    );
  }
}
