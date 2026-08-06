import 'package:flutter/material.dart';
import '../../core/themes/seva_motion.dart';

/// Subtle 0.98 press-scale feedback for interactive cards and controls.
class SevaTapScale extends StatefulWidget {
  const SevaTapScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.98,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final BorderRadius? borderRadius;

  @override
  State<SevaTapScale> createState() => _SevaTapScaleState();
}

class _SevaTapScaleState extends State<SevaTapScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null ? (_) => _setPressed(true) : null,
      onTapUp: widget.onTap != null ? (_) => _setPressed(false) : null,
      onTapCancel: widget.onTap != null ? () => _setPressed(false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1.0,
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        child: widget.child,
      ),
    );
  }
}
