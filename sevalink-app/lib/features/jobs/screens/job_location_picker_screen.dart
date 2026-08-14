import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/services/google_maps_service.dart';
import '../../../core/themes/app_theme.dart';
import '../../../shared/widgets/seva_widgets.dart';

class JobLocationPickerScreen extends StatefulWidget {
  final LatLng? initialLocation;
  const JobLocationPickerScreen({super.key, this.initialLocation});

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
  bool _isSuggestionsVisible = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLocation != null) {
      _cameraPosition = widget.initialLocation!;
      _reverseGeocode(_cameraPosition);
    } else {
      _setCurrentLocation();
    }
  }

  Future<void> _setCurrentLocation() async {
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
          CameraPosition(target: target, zoom: 14),
        ),
      );
      _reverseGeocode(target);
    } catch (e) {
      debugPrint('Error getting current location: $e');
      _reverseGeocode(_cameraPosition);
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

    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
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
      } else {
        _formattedAddress = 'Unknown location';
      }
    });
  }

  Future<void> _selectSuggestion(Map<String, dynamic> suggestion) async {
    final placeId = suggestion['place_id'];
    final description = suggestion['description'];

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

    return Scaffold(
      backgroundColor: c.bodyBg,
      appBar: SevaAppBar(
        title: 'Select location',
        showBack: true,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _cameraPosition,
              zoom: 14,
            ),
            myLocationButtonEnabled: true,
            myLocationEnabled: true,
            zoomControlsEnabled: false,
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
          Center(
            child: Transform.translate(
              offset: const Offset(0, -22),
              child: const Icon(
                Icons.location_on_rounded,
                color: AppTheme.primaryColor,
                size: 44,
              ),
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: c.cardBg,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    border: Border.all(color: c.border),
                  ),
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    onChanged: _onSearchChanged,
                    style: TextStyle(color: c.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search location...',
                      hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
                      prefixIcon: Icon(
                        LucideIcons.search,
                        color: c.accent,
                        size: 18,
                      ),
                      suffixIcon: _isSearching
                          ? Padding(
                              padding: const EdgeInsets.all(12.0),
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
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                if (_isSuggestionsVisible)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    constraints: const BoxConstraints(maxHeight: 250),
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
                      border: Border.all(color: c.border),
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
                          leading: Icon(
                            LucideIcons.mapPin,
                            color: c.textMuted,
                            size: 18,
                          ),
                          title: Text(
                            suggestion['description'] ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              color: c.textPrimary,
                            ),
                          ),
                          onTap: () => _selectSuggestion(suggestion),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            bottom: 24,
            left: 16,
            right: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SevaCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(LucideIcons.mapPin, color: c.accent, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Selected location',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            _isGeocoding
                                ? Text(
                                    'Loading address...',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: c.textSecondary,
                                    ),
                                  )
                                : Text(
                                    _formattedAddress,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SevaButton(
                  label: 'Confirm location',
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
    );
  }
}
