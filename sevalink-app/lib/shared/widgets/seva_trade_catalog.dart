import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/themes/app_theme.dart';
import 'seva_tap_scale.dart';

/// Descriptor for a canonical SevaLink trade category and its PickMe-style SVG asset.
@immutable
class SevaTradeItem {
  const SevaTradeItem({
    required this.key,
    required this.label,
    required this.svgAsset,
    this.aliases = const [],
  });

  final String key;
  final String label;
  final String svgAsset;
  final List<String> aliases;
}

/// Catalog of the 8 core trades with brand-unified SVGs and backend category resolution.
class SevaTradeCatalog {
  SevaTradeCatalog._();

  static const String _base = 'assets/icons/trades';

  static const List<SevaTradeItem> all = [
    SevaTradeItem(
      key: 'electrician',
      label: 'Electrician',
      svgAsset: '$_base/electrician.svg',
      aliases: ['electrical', 'electric', 'wiring', 'power'],
    ),
    SevaTradeItem(
      key: 'plumber',
      label: 'Plumber',
      svgAsset: '$_base/plumber.svg',
      aliases: ['plumbing', 'pipe', 'water', 'leak'],
    ),
    SevaTradeItem(
      key: 'carpenter',
      label: 'Carpenter',
      svgAsset: '$_base/carpenter.svg',
      aliases: ['carpentry', 'wood', 'woodwork', 'furniture'],
    ),
    SevaTradeItem(
      key: 'painter',
      label: 'Painter',
      svgAsset: '$_base/painter.svg',
      aliases: ['painting', 'paint', 'wall'],
    ),
    SevaTradeItem(
      key: 'cleaner',
      label: 'Cleaner',
      svgAsset: '$_base/cleaner.svg',
      aliases: ['cleaning', 'clean', 'housekeeping', 'maid', 'deep clean'],
    ),
    SevaTradeItem(
      key: 'mechanic',
      label: 'Mechanic',
      svgAsset: '$_base/mechanic.svg',
      aliases: ['auto', 'vehicle', 'car', 'bike', 'mechanical'],
    ),
    SevaTradeItem(
      key: 'gardener',
      label: 'Gardener',
      svgAsset: '$_base/gardener.svg',
      aliases: ['gardening', 'garden', 'lawn', 'landscaping'],
    ),
    SevaTradeItem(
      key: 'technician',
      label: 'Technician',
      svgAsset: '$_base/technician.svg',
      aliases: ['ac', 'hvac', 'appliance', 'repair', 'it', 'tech'],
    ),
  ];

  /// Returns the trade item matching [category], or technician as fallback.
  static SevaTradeItem match(String category) {
    final normalized = category.trim().toLowerCase();
    if (normalized.isEmpty) return all.last;

    for (final item in all) {
      if (item.key == normalized || item.label.toLowerCase() == normalized) {
        return item;
      }
    }
    for (final item in all) {
      if (normalized.contains(item.key) ||
          item.aliases.any((alias) => normalized.contains(alias))) {
        return item;
      }
    }
    return all.last;
  }

  /// Resolves the local SVG asset path for any category string.
  static String svgFor(String category) => match(category).svgAsset;

  /// Resolves a local trade [name] to the backend category `id` from [serverCategories].
  static int? resolveBackendCategoryId(
    String name,
    List<Map<String, dynamic>> serverCategories,
  ) {
    if (serverCategories.isEmpty) return null;
    final query = name.trim().toLowerCase();
    if (query.isEmpty) return null;

    final matchedItem = match(query);
    final candidates = <String>{
      query,
      matchedItem.key,
      matchedItem.label.toLowerCase(),
      ...matchedItem.aliases,
    };

    int? parseId(dynamic raw) {
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      if (raw is String) return int.tryParse(raw);
      return null;
    }

    String readName(Map<String, dynamic> cat) {
      final raw = cat['name'] ?? cat['title'] ?? cat['slug'] ?? '';
      return raw.toString().trim().toLowerCase();
    }

    for (final cat in serverCategories) {
      final serverName = readName(cat);
      if (serverName == query ||
          serverName == matchedItem.label.toLowerCase() ||
          serverName == matchedItem.key) {
        return parseId(cat['id']);
      }
    }

    for (final cat in serverCategories) {
      final serverName = readName(cat);
      if (serverName.isEmpty) continue;
      if (candidates.any((c) => serverName.contains(c) || c.contains(serverName))) {
        return parseId(cat['id']);
      }
    }

    return null;
  }
}

/// Single 18px squircle surface tile displaying a PickMe-style trade SVG and label.
class SevaTradeTile extends StatelessWidget {
  const SevaTradeTile({
    super.key,
    required this.item,
    this.selected = false,
    this.onTap,
    this.iconSize = 36,
  });

  final SevaTradeItem item;
  final bool selected;
  final VoidCallback? onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final surface = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? c.accentSoft : c.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? c.accent : c.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SvgPicture.asset(
            item.svgAsset,
            width: iconSize,
            height: iconSize,
          ),
          const SizedBox(height: 6),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? c.accent : c.textPrimary,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              height: 1.2,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return surface;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: SevaTapScale(onTap: onTap, child: surface),
    );
  }
}
