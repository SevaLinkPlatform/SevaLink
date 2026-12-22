import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/services/google_maps_service.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../core/utils/location_helper.dart';
import '../../../shared/widgets/seva_widgets.dart';

class JobLocationPickerScreen extends StatefulWidget {
  final LatLng? initialLocation;
  final String? initialAddress;

  const JobLocationPickerScreen({
    super.key,
    this.initialLocation,
    this.initialAddress,
  });

  @override
  State<JobLocationPickerScreen> createState() =>
      _JobLocationPickerScreenState();
}

class _JobLocationPickerScreenState extends State<JobLocationPickerScreen> {
  final GoogleMapsService _mapsService = GoogleMapsService();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  GoogleMapController? _mapController;
  LatLng _cameraPosition = const LatLng(6.9271, 79.8612);
  String _formattedAddress = '';

  List<Map<String, dynamic>> _suggestions = [];
  Timer? _debounceTimer;
  bool _isSearching = false;
  bool _isGeocoding = false;
  bool _isLocating = false;
  bool _isSuggestionsVisible = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialAddress != null &&
        widget.initialAddress!.trim().isNotEmpty) {
      _formattedAddress = widget.initialAddress!.trim();
      _searchController.text = _formattedAddress;
    }
    if (widget.initialLocation != null) {
      _cameraPosition = widget.initialLocation!;
      if (_formattedAddress.isEmpty) {
        _reverseGeocode(_cameraPosition);
      }
    } else {
      _setCurrentLocation();
    }
  }

  Future<void> _setCurrentLocation() async {
    if (mounted) setState(() => _isLocating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _reverseGeocode(_cameraPosition);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _reverseGeocode(_cameraPosition);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _reverseGeocode(_cameraPosition);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );

      if (!mounted) return;
      final target = LatLng(position.latitude, position.longitude);
      setState(() {
        _cameraPosition = target;
      });
      _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: target, zoom: 15),
        ),
      );
      _reverseGeocode(target);
    } catch (e) {
      debugPrint('Error getting current location: $e');
      _reverseGeocode(_cameraPosition);
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _suggestions = [];
        _isSuggestionsVisible = false;
      });
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      setState(() => _isSearching = true);
      final results = await _mapsService.getAutocompleteSuggestions(query);
      if (!mounted) return;
      setState(() {
        _suggestions = results;
        _isSearching = false;
        _isSuggestionsVisible = results.isNotEmpty;
      });
    });
  }

  Future<void> _reverseGeocode(LatLng coordinates) async {
    if (!mounted) return;
    setState(() => _isGeocoding = true);
    final address = await _mapsService.reverseGeocode(
      coordinates.latitude,
      coordinates.longitude,
    );
    if (!mounted) return;
    setState(() {
      _isGeocoding = false;
      if (address != null && address.isNotEmpty) {
        _formattedAddress = address;
        if (!_searchFocusNode.hasFocus) {
          _searchController.text = address;
        }
      } else if (_formattedAddress.isEmpty) {
        _formattedAddress = 'Selected map pin';
      }
    });
  }

  Future<void> _selectSuggestion(Map<String, dynamic> suggestion) async {
    final placeId = suggestion['place_id'];
    final description = (suggestion['description'] ?? '').toString();

    _searchFocusNode.unfocus();
    setState(() {
      _isSuggestionsVisible = false;
      _searchController.text = description;
      _formattedAddress = description;
    });

    final latLng = await _mapsService.getPlaceLatLng(placeId);
    if (latLng != null && mounted) {
      final target = LatLng(latLng['lat']!, latLng['lng']!);
      _cameraPosition = target;

      _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: target, zoom: 16),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final approxArea = getApproximateLocation(_formattedAddress);

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Service location',
        subtitle: 'Drag the map to place the pin',
        showBack: true,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _cameraPosition,
              zoom: 15,
            ),
            myLocationButtonEnabled: false,
            myLocationEnabled: true,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            onMapCreated: (controller) {
              _mapController = controller;
              if (widget.initialLocation == null &&
                  _cameraPosition != const LatLng(6.9271, 79.8612)) {
                _mapController?.moveCamera(
                  CameraUpdate.newLatLng(_cameraPosition),
                );
              }
            },
            onCameraMove: (position) {
              _cameraPosition = position.target;
            },
            onCameraIdle: () {
              _reverseGeocode(_cameraPosition);
            },
          ),

          // Center pin marker with ground anchor dot
          IgnorePointer(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.translate(
                    offset: const Offset(0, -14),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        LucideIcons.mapPin,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(0, -10),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: c.accent.withValues(alpha: 0.35),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Floating Search Input & Suggestions
          Positioned(
            top: 14,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: c.cardBg,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: c.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    onChanged: _onSearchChanged,
                    style: TextStyle(color: c.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search street, area, or landmark...',
                      hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
                      prefixIcon: Icon(
                        LucideIcons.search,
                        color: c.accent,
                        size: 18,
                      ),
                      suffixIcon: _isSearching
                          ? Padding(
                              padding: const EdgeInsets.all(14),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.accent,
                                ),
                              ),
                            )
                          : _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear search',
                                  icon: Icon(
                                    LucideIcons.x,
                                    color: c.textMuted,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                  },
                                )
                              : null,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: SevaMotion.fast,
                  child: _isSuggestionsVisible
                      ? Container(
                          key: const ValueKey('suggestions'),
                          margin: const EdgeInsets.only(top: 8),
                          constraints: const BoxConstraints(maxHeight: 230),
                          decoration: BoxDecoration(
                            color: c.cardBg,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusCard),
                            border: Border.all(color: c.border),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            itemCount: _suggestions.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: c.divider),
                            itemBuilder: (context, index) {
                              final suggestion = _suggestions[index];
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  LucideIcons.mapPin,
                                  color: c.accent,
                                  size: 17,
                                ),
                                title: Text(
                                  (suggestion['description'] ?? '').toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: c.textPrimary,
                                  ),
                                ),
                                onTap: () => _selectSuggestion(suggestion),
                              );
                            },
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),

          // Floating GPS control + Bottom Location Card
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: SevaTapScale(
                      onTap: _isLocating ? null : _setCurrentLocation,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: c.cardBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_isLocating)
                              SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.accent,
                                ),
                              )
                            else
                              Icon(
                                LucideIcons.locateFixed,
                                color: c.accent,
                                size: 16,
                              ),
                            const SizedBox(width: 6),
                            Text(
                              'Use GPS',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSheet),
                      border: Border.all(color: c.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: c.accentSoft,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusControl,
                                ),
                              ),
                              child: Icon(
                                LucideIcons.mapPin,
                                color: c.accent,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Selected location',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: c.textMuted,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      if (approxArea.isNotEmpty &&
                                          !_isGeocoding) ...[
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: c.cardBg2,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                AppTheme.radiusTag,
                                              ),
                                              border:
                                                  Border.all(color: c.border),
                                            ),
                                            child: Text(
                                              approxArea,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: c.textSecondary,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  if (_isGeocoding)
                                    const SevaSkeleton(
                                      width: double.infinity,
                                      height: 16,
                                    )
                                  else
                                    Text(
                                      _formattedAddress.isNotEmpty
                                          ? _formattedAddress
                                          : 'Move map to choose an address',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        height: 1.35,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SevaButton(
                          label: 'Confirm location',
                          icon: LucideIcons.check,
                          onPressed: _isGeocoding
                              ? null
                              : () {
                                  Navigator.of(context).pop({
                                    'latitude': _cameraPosition.latitude,
                                    'longitude': _cameraPosition.longitude,
                                    'address': _formattedAddress,
                                  });
                                },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
