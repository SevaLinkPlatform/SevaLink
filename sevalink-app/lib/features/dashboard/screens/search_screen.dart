import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/distance_helper.dart';
import '../../../core/utils/seva_currency.dart';
import '../../../data/models/search_suggestion.dart';
import '../../../data/models/worker_search_result.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/search_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

// CATEGORY DATA

class _CategoryOption {
  final String label;
  final String apiValue;
  final IconData icon;
  const _CategoryOption(this.label, this.apiValue, this.icon);
}

const _kCategories = [
  _CategoryOption('Electrician', 'ELECTRICIAN', LucideIcons.zap),
  _CategoryOption('Plumber', 'PLUMBER', LucideIcons.wrench),
  _CategoryOption('Carpenter', 'CARPENTER', LucideIcons.hammer),
  _CategoryOption('Painter', 'PAINTER', LucideIcons.paintbrush),
  _CategoryOption('Cleaner', 'CLEANER', LucideIcons.sparkles),
  _CategoryOption('Mechanic', 'MECHANIC', LucideIcons.settings),
  _CategoryOption('Gardener', 'GARDENER', LucideIcons.leaf),
  _CategoryOption('Technician', 'TECHNICIAN', LucideIcons.laptop),
];

// ENUMS

enum _ActivePanel { none, filters, sort }

enum _SortOption {
  relevant,
  ratingHigh,
  mostReviews,
  priceLow,
  priceHigh,
  mostExperienced,
}

extension _SortOptionX on _SortOption {
  String get label {
    switch (this) {
      case _SortOption.relevant:
        return 'Relevance';
      case _SortOption.ratingHigh:
        return 'Highest rated';
      case _SortOption.mostReviews:
        return 'Most reviews';
      case _SortOption.priceLow:
        return 'Price: Low to high';
      case _SortOption.priceHigh:
        return 'Price: High to low';
      case _SortOption.mostExperienced:
        return 'Most experienced';
    }
  }

  String get shortLabel {
    switch (this) {
      case _SortOption.relevant:
        return 'Relevance';
      case _SortOption.ratingHigh:
        return 'Top rated';
      case _SortOption.mostReviews:
        return 'Most reviews';
      case _SortOption.priceLow:
        return 'Price low';
      case _SortOption.priceHigh:
        return 'Price high';
      case _SortOption.mostExperienced:
        return 'Experience';
    }
  }
}

enum _MinRating { fourHalf, four, threeHalf, all }

extension _MinRatingX on _MinRating {
  String get label {
    switch (this) {
      case _MinRating.fourHalf:
        return '4.5+';
      case _MinRating.four:
        return '4.0+';
      case _MinRating.threeHalf:
        return '3.5+';
      case _MinRating.all:
        return 'All';
    }
  }

  double? get value {
    switch (this) {
      case _MinRating.fourHalf:
        return 4.5;
      case _MinRating.four:
        return 4.0;
      case _MinRating.threeHalf:
        return 3.5;
      case _MinRating.all:
        return null;
    }
  }
}

enum _PriceBand { any, under1000, band1000_1500, band1500_2000, above2000 }

extension _PriceBandX on _PriceBand {
  String get label {
    switch (this) {
      case _PriceBand.any:
        return 'Any price';
      case _PriceBand.under1000:
        return 'Under Rs. 1,000';
      case _PriceBand.band1000_1500:
        return 'Rs. 1,000 – 1,500';
      case _PriceBand.band1500_2000:
        return 'Rs. 1,500 – 2,000';
      case _PriceBand.above2000:
        return 'Above Rs. 2,000';
    }
  }

  bool matches(int rate) {
    switch (this) {
      case _PriceBand.any:
        return true;
      case _PriceBand.under1000:
        return rate < 1000;
      case _PriceBand.band1000_1500:
        return rate >= 1000 && rate <= 1500;
      case _PriceBand.band1500_2000:
        return rate > 1500 && rate <= 2000;
      case _PriceBand.above2000:
        return rate > 2000;
    }
  }
}

// SEARCH SCREEN

class SearchScreen extends ConsumerStatefulWidget {
  final String? initialCategory;
  const SearchScreen({super.key, this.initialCategory});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _debounce;
  Timer? _debounceSuggestions;

  _SortOption _sortOption = _SortOption.relevant;
  _MinRating _minRating = _MinRating.all;
  _PriceBand _priceBand = _PriceBand.any;
  bool _verifiedOnly = false;
  String? _selectedCategory;
  _ActivePanel _activePanel = _ActivePanel.none;

  final List<String> _recentSearches = [];

  double? _lat;
  double? _lng;

  List<WorkerSearchResult> _applyFilters(List<WorkerSearchResult> raw) {
    final isAvailableOnly = ref.watch(searchProvider).isAvailableOnly;
    final list = raw.where((w) {
      if (isAvailableOnly && !w.isAvailable) return false;
      if (_verifiedOnly && !w.isVerified) return false;
      final minVal = _minRating.value;
      if (minVal != null && w.rating < minVal) return false;
      if (!_priceBand.matches(w.hourlyRate)) return false;
      return true;
    }).toList();

    switch (_sortOption) {
      case _SortOption.ratingHigh:
        list.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case _SortOption.priceLow:
        list.sort((a, b) => a.hourlyRate.compareTo(b.hourlyRate));
        break;
      case _SortOption.priceHigh:
        list.sort((a, b) => b.hourlyRate.compareTo(a.hourlyRate));
        break;
      case _SortOption.mostReviews:
        list.sort((a, b) => b.totalReviews.compareTo(a.totalReviews));
        break;
      case _SortOption.mostExperienced:
        list.sort((a, b) => b.totalJobs.compareTo(a.totalJobs));
        break;
      default:
        break;
    }
    return list;
  }

  void _addToRecent(String query) {
    if (query.trim().isEmpty) return;
    setState(() {
      _recentSearches.remove(query.trim());
      _recentSearches.insert(0, query.trim());
      if (_recentSearches.length > 5) _recentSearches.removeLast();
    });
  }

  String _mapDbCategoryToApiValue(String name) {
    switch (name.toLowerCase()) {
      case 'electrical':
      case 'electrician':
        return 'ELECTRICIAN';
      case 'plumbing':
      case 'plumber':
        return 'PLUMBER';
      case 'carpentry':
      case 'carpenter':
        return 'CARPENTER';
      case 'painting':
      case 'painter':
        return 'PAINTER';
      case 'cleaning':
      case 'cleaner':
        return 'CLEANER';
      case 'mechanic':
        return 'MECHANIC';
      case 'gardener':
        return 'GARDENER';
      case 'technician':
        return 'TECHNICIAN';
      default:
        return name.toUpperCase();
    }
  }

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) setState(() {});
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialCategory == null) {
        ref.read(searchProvider.notifier).reset();
        if (mounted) {
          setState(() {
            _controller.clear();
            _selectedCategory = null;
            _sortOption = _SortOption.relevant;
            _minRating = _MinRating.all;
            _priceBand = _PriceBand.any;
            _verifiedOnly = false;
          });
        }
      }
    });

    _fetchLocation().then((_) {
      if (widget.initialCategory != null) {
        _selectedCategory = widget.initialCategory;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ref.read(searchProvider.notifier).searchByCategory(
                widget.initialCategory!,
                lat: _lat,
                lng: _lng,
              );
        });
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusNode.requestFocus();
        });
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _debounceSuggestions?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _fetchLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) return;
      }
      if (perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 5),
        ),
      );
      if (mounted) {
        setState(() {
          _lat = pos.latitude;
          _lng = pos.longitude;
        });
      }
    } catch (_) {}
  }

  void _onQueryChanged(String value) {
    _debounceSuggestions?.cancel();
    _debounceSuggestions = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      ref.read(searchProvider.notifier).fetchSuggestions(value);
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      if (value.trim().isEmpty) {
        ref.read(searchProvider.notifier).reset();
        return;
      }
      final trimmed = value.trim().toUpperCase();
      final matchedCat = _kCategories.firstWhere(
        (c) => c.apiValue == trimmed || c.label.toUpperCase() == trimmed,
        orElse: () => const _CategoryOption('', '', LucideIcons.search),
      );
      if (matchedCat.apiValue.isNotEmpty) {
        setState(() => _selectedCategory = matchedCat.apiValue);
        ref
            .read(searchProvider.notifier)
            .searchByCategory(matchedCat.apiValue, lat: _lat, lng: _lng);
      } else {
        ref
            .read(searchProvider.notifier)
            .search(value, category: _selectedCategory, lat: _lat, lng: _lng);
      }
    });
  }

  void _submitSearch(String value) {
    if (value.trim().isEmpty) return;
    _focusNode.unfocus();
    _addToRecent(value.trim());
    ref
        .read(searchProvider.notifier)
        .search(value, category: _selectedCategory, lat: _lat, lng: _lng);
  }

  void _clearSearch() {
    _controller.clear();
    setState(() {
      _selectedCategory = null;
      _sortOption = _SortOption.relevant;
      _minRating = _MinRating.all;
      _priceBand = _PriceBand.any;
      _verifiedOnly = false;
    });
    ref.read(searchProvider.notifier).reset();
    _focusNode.requestFocus();
  }

  void _tapRecent(String query) {
    _controller.text = query;
    _focusNode.unfocus();
    _addToRecent(query);
    ref
        .read(searchProvider.notifier)
        .search(query, category: _selectedCategory, lat: _lat, lng: _lng);
  }

  void _tapTrendingTrade(SevaTradeItem trade) {
    _controller.text = trade.label;
    _focusNode.unfocus();
    final apiValue = trade.key.toUpperCase();
    setState(() => _selectedCategory = apiValue);
    _addToRecent(trade.label);
    ref
        .read(searchProvider.notifier)
        .searchByCategory(apiValue, lat: _effectiveLat, lng: _effectiveLng);
  }

  double? get _effectiveLat {
    if (_lat != null) return _lat;
    try {
      return ref.read(authProvider).profileExtra.latitude;
    } catch (_) {
      return null;
    }
  }

  double? get _effectiveLng {
    if (_lng != null) return _lng;
    try {
      return ref.read(authProvider).profileExtra.longitude;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final searchState = ref.watch(searchProvider);
    double? savedLat;
    double? savedLng;
    try {
      final extra = ref.watch(authProvider.select((s) => s.profileExtra));
      savedLat = extra.latitude;
      savedLng = extra.longitude;
    } catch (_) {}
    final clientLat = _lat ?? savedLat;
    final clientLng = _lng ?? savedLng;

    return Scaffold(
      backgroundColor: c.bodyBg,
      body: Column(
        children: [
          _buildTopBar(c),
          Expanded(child: _buildBody(c, searchState, clientLat, clientLng)),
        ],
      ),
    );
  }

  Widget _buildTopBar(SevaLinkColors c) {
    return Container(
      decoration: BoxDecoration(
        color: c.canopyBg,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 16, 14),
          child: Row(
            children: [
              SevaTapScale(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B2623),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF3A332F),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    LucideIcons.arrowLeft,
                    size: 18,
                    color: Color(0xFFFAF8F5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: c.cardBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.border, width: 1),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.search, size: 18, color: c.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          onChanged: _onQueryChanged,
                          onSubmitted: _submitSearch,
                          textInputAction: TextInputAction.search,
                          style: TextStyle(fontSize: 14.5, color: c.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Search specialists or services...',
                            hintStyle: TextStyle(
                              color: c.textMuted,
                              fontSize: 14,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      if (_controller.text.isNotEmpty)
                        GestureDetector(
                          onTap: _clearSearch,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: c.insetWell,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              LucideIcons.x,
                              color: c.textPrimary,
                              size: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    SevaLinkColors c,
    SearchState state,
    double? clientLat,
    double? clientLng,
  ) {
    if (_focusNode.hasFocus &&
        state.suggestions.isNotEmpty &&
        _controller.text.isNotEmpty) {
      return _buildSuggestions(c, state.suggestions);
    }

    switch (state.status) {
      case SearchStatus.initial:
        return _buildPreSearch(c);
      case SearchStatus.loading:
        return _buildLoading();
      case SearchStatus.error:
        return _buildError(state.errorMessage ?? 'Unknown error');
      case SearchStatus.success:
        final filtered = _applyFilters(state.results);
        return _buildResultsView(
          c,
          state.results,
          filtered,
          state.query,
          clientLat,
          clientLng,
        );
    }
  }

  Widget _buildPreSearch(SevaLinkColors c) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_recentSearches.isNotEmpty) ...[
          _sectionHeader(c, LucideIcons.history, 'Recent searches'),
          const SizedBox(height: 12),
          ..._recentSearches.map((q) => _recentItem(c, q)),
          const SizedBox(height: 24),
        ],
        _sectionHeader(c, LucideIcons.compass, 'Popular trades'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 10,
          children: SevaTradeCatalog.all
              .map((trade) => _trendingTradeChip(c, trade))
              .toList(),
        ),
      ],
    );
  }

  Widget _sectionHeader(SevaLinkColors c, IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 18, color: c.accent),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _recentItem(SevaLinkColors c, String query) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SevaCard(
        onTap: () => _tapRecent(query),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(LucideIcons.search, size: 16, color: c.textMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                query,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: c.textPrimary,
                ),
              ),
            ),
            Icon(Icons.north_west_rounded, size: 16, color: c.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _trendingTradeChip(SevaLinkColors c, SevaTradeItem trade) {
    return SevaTapScale(
      onTap: () => _tapTrendingTrade(trade),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              trade.svgAsset,
              width: 18,
              height: 18,
            ),
            const SizedBox(width: 8),
            Text(
              trade.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuggestions(SevaLinkColors c, List<SearchSuggestion> suggestions) {
    return Container(
      color: c.cardBg,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        itemCount: suggestions.length,
        separatorBuilder: (_, _) => Divider(color: c.divider, height: 1),
        itemBuilder: (context, i) {
          final item = suggestions[i];
          if (item.type == 'WORKER') return const SizedBox.shrink();

          IconData icon;
          Color color;
          if (item.type == 'CATEGORY') {
            icon = Icons.category_rounded;
            color = c.accent;
          } else if (item.type == 'SKILL') {
            icon = Icons.construction_rounded;
            color = c.accent;
          } else {
            icon = LucideIcons.search;
            color = c.textMuted;
          }

          return ListTile(
            leading: Icon(icon, color: color, size: 20),
            title: RichText(
              text: TextSpan(
                style: TextStyle(fontSize: 15, color: c.textPrimary),
                children: _highlightMatch(c, item.text, _controller.text),
              ),
            ),
            trailing:
                Icon(Icons.north_west_rounded, color: c.textMuted, size: 16),
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            onTap: () {
              _controller.text = item.text;
              _focusNode.unfocus();
              if (item.type == 'CATEGORY') {
                final mapped = _mapDbCategoryToApiValue(item.text);
                final matched = _kCategories.firstWhere(
                  (cat) =>
                      cat.apiValue == mapped ||
                      cat.label.toUpperCase() == item.text.toUpperCase() ||
                      cat.apiValue == item.text.toUpperCase(),
                  orElse: () =>
                      const _CategoryOption('', '', LucideIcons.search),
                );
                if (matched.apiValue.isNotEmpty) {
                  setState(() => _selectedCategory = matched.apiValue);
                  _addToRecent(item.text);
                  ref
                      .read(searchProvider.notifier)
                      .searchByCategory(matched.apiValue, lat: _lat, lng: _lng);
                  return;
                }
              }
              _submitSearch(item.text);
            },
          );
        },
      ),
    );
  }

  List<TextSpan> _highlightMatch(
    SevaLinkColors c,
    String text,
    String query,
  ) {
    if (query.isEmpty) return [TextSpan(text: text)];
    final lo = text.toLowerCase();
    final lq = query.toLowerCase();
    final idx = lo.indexOf(lq);
    if (idx == -1) return [TextSpan(text: text)];
    return [
      TextSpan(text: text.substring(0, idx)),
      TextSpan(
        text: text.substring(idx, idx + query.length),
        style: TextStyle(fontWeight: FontWeight.w600, color: c.accent),
      ),
      TextSpan(text: text.substring(idx + query.length)),
    ];
  }

  Widget _buildResultsView(
    SevaLinkColors c,
    List<WorkerSearchResult> raw,
    List<WorkerSearchResult> filtered,
    String query,
    double? clientLat,
    double? clientLng,
  ) {
    return Column(
      children: [
        _buildFilterSortBar(c, raw.length, filtered.length),
        _buildQuickTradeStrip(c),
        Divider(color: c.divider, height: 1),
        if (_activePanel == _ActivePanel.filters) ...[
          _buildFiltersPanel(c),
          Divider(color: c.divider, height: 1),
        ],
        if (_activePanel == _ActivePanel.sort) ...[
          _buildSortPanel(c),
          Divider(color: c.divider, height: 1),
        ],
        Expanded(
          child: filtered.isEmpty
              ? _buildEmpty(query, _selectedCategory)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (ctx, i) => _buildWorkerCard(
                    c,
                    filtered[i],
                    clientLat,
                    clientLng,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildQuickTradeStrip(SevaLinkColors c) {
    return Container(
      width: double.infinity,
      color: c.cardBg,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            GestureDetector(
              onTap: () {
                setState(() => _selectedCategory = null);
                ref.read(searchProvider.notifier).search(
                      _controller.text,
                      category: null,
                      lat: _effectiveLat,
                      lng: _effectiveLng,
                    );
              },
              child: _filterChip(
                c,
                'All',
                isActive: _selectedCategory == null,
              ),
            ),
            const SizedBox(width: 8),
            ..._kCategories.map(
              (cat) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () {
                    final next = _selectedCategory == cat.apiValue
                        ? null
                        : cat.apiValue;
                    setState(() => _selectedCategory = next);
                    ref.read(searchProvider.notifier).search(
                          _controller.text,
                          category: next,
                          lat: _effectiveLat,
                          lng: _effectiveLng,
                        );
                  },
                  child: _filterChip(
                    c,
                    cat.label,
                    isActive: _selectedCategory == cat.apiValue,
                    icon: cat.icon,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int get _activeFilterCount {
    var count = 0;
    if (_selectedCategory != null) count++;
    if (_minRating != _MinRating.all) count++;
    if (_priceBand != _PriceBand.any) count++;
    if (_verifiedOnly) count++;
    if (ref.read(searchProvider).isAvailableOnly) count++;
    return count;
  }

  Widget _buildFilterSortBar(SevaLinkColors c, int total, int shown) {
    final countText = shown == total
        ? '$shown result${shown == 1 ? '' : 's'}'
        : '$shown of $total';
    final filterCount = _activeFilterCount;

    return Container(
      width: double.infinity,
      color: c.cardBg,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _ActionPill(
                  icon: LucideIcons.slidersHorizontal,
                  label: filterCount > 0 ? 'Filters ($filterCount)' : 'Filters',
                  isActive:
                      _activePanel == _ActivePanel.filters || filterCount > 0,
                  onTap: () {
                    _focusNode.unfocus();
                    setState(() {
                      _activePanel = _activePanel == _ActivePanel.filters
                          ? _ActivePanel.none
                          : _ActivePanel.filters;
                    });
                  },
                ),
                _ActionPill(
                  icon: LucideIcons.arrowUpDown,
                  label: _sortOption.shortLabel,
                  isActive: _activePanel == _ActivePanel.sort ||
                      _sortOption != _SortOption.relevant,
                  onTap: () {
                    _focusNode.unfocus();
                    setState(() {
                      _activePanel = _activePanel == _ActivePanel.sort
                          ? _ActivePanel.none
                          : _ActivePanel.sort;
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              countText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: c.textMuted,
                fontWeight: FontWeight.w500,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltersPanel(SevaLinkColors c) {
    final labelStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: c.textSecondary,
      letterSpacing: 0,
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 290),
      child: SingleChildScrollView(
        child: Container(
          color: c.cardBg,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Trade category', style: labelStyle),
              const SizedBox(height: 10),
              _buildCategoryChipsInline(c),
              const SizedBox(height: 16),
              Text('Minimum rating', style: labelStyle),
              const SizedBox(height: 10),
              _buildRatingRowInline(c),
              const SizedBox(height: 16),
              Text('Rate range', style: labelStyle),
              const SizedBox(height: 10),
              _buildPriceGridInline(c),
              const SizedBox(height: 16),
              _buildTogglePillsInline(c),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChipsInline(SevaLinkColors c) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        GestureDetector(
          onTap: () {
            setState(() {
              _selectedCategory = null;
            });
            ref.read(searchProvider.notifier).search(
                  _controller.text,
                  category: null,
                  lat: _effectiveLat,
                  lng: _effectiveLng,
                );
          },
          child: _filterChip(c, 'All', isActive: _selectedCategory == null),
        ),
        ..._kCategories.map(
          (cat) => GestureDetector(
            onTap: () {
              final nextCategory =
                  _selectedCategory == cat.apiValue ? null : cat.apiValue;
              setState(() {
                _selectedCategory = nextCategory;
              });
              ref.read(searchProvider.notifier).search(
                    _controller.text,
                    category: nextCategory,
                    lat: _effectiveLat,
                    lng: _effectiveLng,
                  );
            },
            child: _filterChip(
              c,
              cat.label,
              isActive: _selectedCategory == cat.apiValue,
              icon: cat.icon,
            ),
          ),
        ),
      ],
    );
  }

  Widget _filterChip(
    SevaLinkColors c,
    String label, {
    required bool isActive,
    IconData? icon,
  }) {
    return AnimatedContainer(
      duration: SevaMotion.fast,
      curve: SevaMotion.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: isActive ? c.accent : c.cardBg2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isActive ? c.accent : c.border,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 14,
              color: isActive ? Colors.white : c.accent,
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: isActive ? Colors.white : c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRatingRowInline(SevaLinkColors c) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _MinRating.values.map((r) {
        final active = _minRating == r;
        return GestureDetector(
          onTap: () {
            setState(() {
              _minRating = r;
            });
          },
          child: AnimatedContainer(
            duration: SevaMotion.fast,
            curve: SevaMotion.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: active ? c.accent : c.cardBg2,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: active ? c.accent : c.border,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (r != _MinRating.all) ...[
                  Icon(
                    LucideIcons.star,
                    size: 13,
                    color: active ? Colors.white : c.warning,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  r.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: active ? Colors.white : c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPriceGridInline(SevaLinkColors c) {
    final bands = _PriceBand.values.skip(1).toList();
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _priceChipInline(c, bands[0])),
            const SizedBox(width: 10),
            Expanded(child: _priceChipInline(c, bands[1])),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _priceChipInline(c, bands[2])),
            const SizedBox(width: 10),
            Expanded(child: _priceChipInline(c, bands[3])),
          ],
        ),
      ],
    );
  }

  Widget _priceChipInline(SevaLinkColors c, _PriceBand band) {
    final active = _priceBand == band;
    return GestureDetector(
      onTap: () {
        setState(() {
          _priceBand = active ? _PriceBand.any : band;
        });
      },
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? c.accent : c.cardBg2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? c.accent : c.border,
            width: 1,
          ),
        ),
        child: Text(
          band.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: active ? Colors.white : c.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildTogglePillsInline(SevaLinkColors c) {
    final isAvailableOnly = ref.watch(searchProvider).isAvailableOnly;
    return Row(
      children: [
        Expanded(
          child: _toggleChipInline(
            c,
            icon: LucideIcons.shieldCheck,
            label: 'Verified only',
            active: _verifiedOnly,
            onTap: () {
              setState(() {
                _verifiedOnly = !_verifiedOnly;
              });
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _toggleChipInline(
            c,
            icon: LucideIcons.clock,
            label: 'Available now',
            active: isAvailableOnly,
            onTap: () {
              ref.read(searchProvider.notifier).toggleAvailabilityFilter(
                    lat: _effectiveLat,
                    lng: _effectiveLng,
                  );
            },
          ),
        ),
      ],
    );
  }

  Widget _toggleChipInline(
    SevaLinkColors c, {
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? c.accent : c.cardBg2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? c.accent : c.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? Colors.white : c.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: active ? Colors.white : c.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortPanel(SevaLinkColors c) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 240),
      child: SingleChildScrollView(
        child: Container(
          color: c.cardBg,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _sortChipInline(c, _SortOption.relevant)),
                  const SizedBox(width: 10),
                  Expanded(child: _sortChipInline(c, _SortOption.ratingHigh)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _sortChipInline(c, _SortOption.mostReviews)),
                  const SizedBox(width: 10),
                  Expanded(child: _sortChipInline(c, _SortOption.priceLow)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _sortChipInline(c, _SortOption.priceHigh)),
                  const SizedBox(width: 10),
                  Expanded(child: _sortChipInline(c, _SortOption.mostExperienced)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sortChipInline(SevaLinkColors c, _SortOption opt) {
    final active = _sortOption == opt;
    return GestureDetector(
      onTap: () {
        setState(() {
          _sortOption = opt;
        });
      },
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? c.accent : c.cardBg2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? c.accent : c.border,
            width: 1,
          ),
        ),
        child: Text(
          opt.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: active ? Colors.white : c.textPrimary,
          ),
        ),
      ),
    );
  }

  String? _formatWorkerDistance(
    WorkerSearchResult worker,
    double? clientLat,
    double? clientLng,
  ) {
    final computed = DistanceHelper.formatDistanceKm(
      clientLat,
      clientLng,
      worker.latitude,
      worker.longitude,
    );
    if (computed != null) return computed;

    final km = worker.distanceKm;
    if (km == null || !km.isFinite || km <= 0) return null;
    if (km < 0.1) return '< 0.1 km';
    if (km < 10.0) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }

  Widget _buildWorkerCard(
    SevaLinkColors c,
    WorkerSearchResult worker,
    double? clientLat,
    double? clientLng,
  ) {
    final distanceLabel =
        _formatWorkerDistance(worker, clientLat, clientLng);
    final rateText = worker.hourlyRate > 0
        ? SevaCurrency.formatLkr(worker.hourlyRate)
        : 'Quote';
    final rateUnit = worker.hourlyRate > 0
        ? SevaCurrency.formatRateUnit(worker.rateType)
        : 'on request';

    return SevaCard(
      onTap: () => _showWorkerDetails(context, worker, distanceLabel),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SevaAvatar(
            imageUrl: worker.imageUrl,
            name: worker.name,
            radius: 26,
            verified: worker.isVerified,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            worker.name,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: c.surface2,
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.radiusTag),
                                  border: Border.all(color: c.border),
                                ),
                                child: Text(
                                  worker.profession,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                              SevaStatusBadge(
                                label:
                                    worker.isAvailable ? 'Available' : 'Busy',
                                tone: worker.isAvailable
                                    ? SevaStatusTone.positive
                                    : SevaStatusTone.neutral,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          rateText,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                        Text(
                          rateUnit,
                          style: TextStyle(
                            fontSize: 11,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (worker.location.isNotEmpty || distanceLabel != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(LucideIcons.mapPin, size: 13, color: c.textMuted),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          worker.location.isNotEmpty
                              ? worker.location
                              : 'Nearby',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: c.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (distanceLabel != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.insetWell,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            distanceLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(LucideIcons.star, color: c.warning, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      worker.rating.toStringAsFixed(1),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${worker.experienceYears} yrs exp',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textMuted,
                        ),
                      ),
                    ),
                    if (worker.isVerified) ...[
                      const SizedBox(width: 6),
                      const Flexible(
                        child: SevaStatusBadge(
                          label: 'Verified',
                          tone: SevaStatusTone.positive,
                          icon: LucideIcons.shieldCheck,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showWorkerDetails(
    BuildContext context,
    WorkerSearchResult worker,
    String? distanceLabel,
  ) {
    final c = context.sevaColors;
    final rateLabel = worker.hourlyRate > 0
        ? SevaCurrency.formatRate(worker.hourlyRate, worker.rateType)
        : 'Quote on request';
    final locationLabel = distanceLabel != null && worker.location.isNotEmpty
        ? '${worker.location} ($distanceLabel)'
        : (worker.location.isNotEmpty
            ? worker.location
            : (distanceLabel ?? 'Not specified'));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppTheme.radiusSheet),
          ),
          border: Border(top: BorderSide(color: c.border, width: 1)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    SevaAvatar(
                      imageUrl: worker.imageUrl,
                      name: worker.name,
                      radius: 32,
                      verified: worker.isVerified,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            worker.name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.surface2,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusTag),
                              border: Border.all(color: c.border),
                            ),
                            child: Text(
                              worker.profession,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(LucideIcons.star, color: c.warning, size: 15),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  worker.rating.toStringAsFixed(1),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              if (worker.isVerified) ...[
                                const SizedBox(width: 10),
                                const Flexible(
                                  child: SevaStatusBadge(
                                    label: 'Verified',
                                    tone: SevaStatusTone.positive,
                                    icon: LucideIcons.shieldCheck,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Divider(color: c.divider, height: 1),
                const SizedBox(height: 16),
                _detailRow(c, LucideIcons.mapPin, 'Location', locationLabel),
                const SizedBox(height: 12),
                _detailRow(
                  c,
                  LucideIcons.briefcase,
                  'Experience',
                  '${worker.experienceYears} years',
                ),
                const SizedBox(height: 12),
                _detailRow(
                  c,
                  LucideIcons.creditCard,
                  'Rate',
                  rateLabel,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SevaButton(
                        label: 'Message',
                        variant: SevaButtonVariant.secondary,
                        icon: LucideIcons.messageSquare,
                        onPressed: () {
                          Navigator.pop(context);
                          context.push(
                            '/client/chat/${worker.id}',
                            extra: {'name': worker.name},
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SevaButton(
                        label: 'View profile',
                        icon: LucideIcons.user,
                        onPressed: () {
                          Navigator.pop(context);
                          context.push('/client/worker/${worker.id}');
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(
    SevaLinkColors c,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      children: [
        Icon(icon, size: 18, color: c.textMuted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: c.textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                value.isEmpty ? 'Not specified' : value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoading() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, _) => SevaCard(
        child: Row(
          children: [
            const SevaSkeleton(
              width: 56,
              height: 56,
              radius: AppTheme.radiusCard,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  SevaSkeleton(width: 140, height: 14),
                  SizedBox(height: 8),
                  SevaSkeleton(width: 100, height: 12),
                  SizedBox(height: 8),
                  SevaSkeleton(width: 160, height: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(String message) {
    return SevaEmptyState(
      icon: LucideIcons.alertTriangle,
      title: 'Search failed',
      message: message,
      actionLabel: 'Retry',
      onAction: () => ref.read(searchProvider.notifier).search(
            _controller.text,
            category: _selectedCategory,
            lat: _lat,
            lng: _lng,
          ),
    );
  }

  Widget _buildEmpty(String query, String? category) {
    return const SevaEmptyState(
      icon: LucideIcons.search,
      title: 'No results found',
      message: 'Try different keywords or clear some filters.',
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ActionPill({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: SevaMotion.fast,
        curve: SevaMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? c.accent : c.cardBg2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isActive ? c.accent : c.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isActive ? Colors.white : c.textPrimary,
              size: 15,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isActive ? Colors.white : c.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
