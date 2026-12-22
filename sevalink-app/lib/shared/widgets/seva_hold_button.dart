import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/themes/app_theme.dart';
import '../../core/themes/seva_motion.dart';

/// Hold-to-confirm button requiring a continuous 850ms press to fire [onConfirmed].
class SevaHoldButton extends StatefulWidget {
  const SevaHoldButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.holdingLabel,
    this.icon,
    this.loading = false,
    this.enabled = true,
    this.fillColor,
    this.height = 52,
    this.holdDuration = const Duration(milliseconds: 850),
  });

  final String label;
  final VoidCallback? onConfirmed;
  final String? holdingLabel;
  final IconData? icon;
  final bool loading;
  final bool enabled;
  final Color? fillColor;
  final double height;
  final Duration holdDuration;

  @override
  State<SevaHoldButton> createState() => _SevaHoldButtonState();
}

class _SevaHoldButtonState extends State<SevaHoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _holding = false;
  bool _fired = false;

  bool get _isInteractive =>
      widget.enabled && !widget.loading && widget.onConfirmed != null;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.holdDuration,
    )..addStatusListener(_onStatusChanged);
  }

  @override
  void didUpdateWidget(covariant SevaHoldButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holdDuration != widget.holdDuration) {
      _controller.duration = widget.holdDuration;
    }
    if (!_isInteractive && _holding) {
      _holding = false;
      _fired = false;
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_fired) {
      _fired = true;
      _holding = false;
      HapticFeedback.mediumImpact();
      widget.onConfirmed?.call();
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _startHold() {
    if (!_isInteractive || _holding) return;
    setState(() {
      _holding = true;
      _fired = false;
    });
    _controller.forward(from: 0);
  }

  void _cancelOrFinishHold() {
    if (_fired) {
      _fired = false;
      _holding = false;
      if (mounted) {
        _controller.reset();
        setState(() {});
      }
      return;
    }
    if (!_holding) return;
    setState(() => _holding = false);
    _controller.animateBack(
      0,
      duration: const Duration(milliseconds: 160),
      curve: SevaMotion.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final accent = widget.fillColor ?? c.accent;
    final activeLabel = _holding && widget.holdingLabel != null
        ? widget.holdingLabel!
        : widget.label;

    return Semantics(
      button: true,
      enabled: _isInteractive,
      label: widget.label,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _startHold(),
        onPointerUp: (_) => _cancelOrFinishHold(),
        onPointerCancel: (_) => _cancelOrFinishHold(),
        child: AnimatedOpacity(
          duration: SevaMotion.fast,
          opacity: _isInteractive ? 1.0 : 0.55,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            child: Container(
              constraints: BoxConstraints(minHeight: widget.height),
              width: double.infinity,
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                border: Border.all(color: accent.withValues(alpha: 0.45)),
              ),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final progress = _controller.value.clamp(0.0, 1.0);
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      _HoldButtonContent(
                        label: activeLabel,
                        icon: widget.icon,
                        loading: widget.loading,
                        color: accent,
                        height: widget.height,
                      ),
                      if (progress > 0)
                        Positioned.fill(
                          child: ClipRect(
                            clipper: _HorizontalClipper(progress),
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: accent),
                              child: _HoldButtonContent(
                                label: activeLabel,
                                icon: widget.icon,
                                loading: widget.loading,
                                color: Colors.white,
                                height: widget.height,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HorizontalClipper extends CustomClipper<Rect> {
  const _HorizontalClipper(this.progress);

  final double progress;

  @override
  Rect getClip(Size size) {
    return Rect.fromLTWH(0, 0, size.width * progress, size.height);
  }

  @override
  bool shouldReclip(covariant _HorizontalClipper oldClipper) {
    return oldClipper.progress != progress;
  }
}

class _HoldButtonContent extends StatelessWidget {
  const _HoldButtonContent({
    required this.label,
    required this.color,
    required this.height,
    this.icon,
    this.loading = false,
  });

  final String label;
  final Color color;
  final double height;
  final IconData? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (loading)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else ...[
            if (icon != null) ...[
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: color,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
