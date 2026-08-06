import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Unified motion tokens matching SevaLink's design system.
/// Single ease-out curve across all microinteractions and route transitions.
class SevaMotion {
  SevaMotion._();

  static const Curve easeOut = Cubic(0.22, 1.0, 0.36, 1.0);

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration enter = Duration(milliseconds: 300);

  static CustomTransitionPage<T> fadeSlidePage<T>({
    required LocalKey key,
    required Widget child,
  }) {
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: enter,
      reverseTransitionDuration: medium,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(parent: animation, curve: easeOut);
        final offset = Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(curved);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: offset, child: child),
        );
      },
    );
  }
}
