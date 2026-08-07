import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/themes/app_theme.dart';

/// Unified avatar with safe image URL rewriting, initials fallback, and optional verified stamp.
class SevaAvatar extends StatelessWidget {
  const SevaAvatar({
    super.key,
    this.imageUrl,
    this.name = '',
    this.radius = 22,
    this.verified = false,
  });

  final String? imageUrl;
  final String name;
  final double radius;
  final bool verified;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'S';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final resolved = (imageUrl != null && imageUrl!.trim().isNotEmpty)
        ? ApiEndpoints.rewriteImageUrl(imageUrl!.trim())
        : null;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: radius * 2,
          height: radius * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.accentSoft,
            border: Border.all(color: c.border, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: resolved != null
              ? Image.network(
                  resolved,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _buildInitials(c),
                )
              : _buildInitials(c),
        ),
        if (verified)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: radius * 0.72,
              height: radius * 0.72,
              decoration: BoxDecoration(
                color: c.positive,
                shape: BoxShape.circle,
                border: Border.all(color: c.cardBg, width: 1.5),
              ),
              child: Icon(
                LucideIcons.check,
                size: radius * 0.42,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInitials(SevaLinkColors c) {
    return Center(
      child: Text(
        _initials,
        style: TextStyle(
          color: c.accent,
          fontSize: radius * 0.72,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
