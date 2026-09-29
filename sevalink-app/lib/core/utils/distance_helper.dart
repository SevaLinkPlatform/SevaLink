import 'dart:math' as math;

/// Haversine distance calculator and safe formatter for Sri Lankan service coordinates.
class DistanceHelper {
  DistanceHelper._();

  static const double _earthRadiusKm = 6371.0;

  /// Returns `true` if a coordinate pair is non-null, finite, and non-zero.
  static bool isValidCoord(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (!lat.isFinite || !lng.isFinite) return false;
    if (lat == 0.0 && lng == 0.0) return false;
    if (lat == 0.0 || lng == 0.0) return false;
    return lat >= -90.0 && lat <= 90.0 && lng >= -180.0 && lng <= 180.0;
  }

  /// Calculates straight-line distance in kilometers, or `null` if any coordinate is null/0.0.
  static double? distanceKm(
    double? lat1,
    double? lng1,
    double? lat2,
    double? lng2,
  ) {
    if (!isValidCoord(lat1, lng1) || !isValidCoord(lat2, lng2)) {
      return null;
    }

    final dLat = _degToRad(lat2! - lat1!);
    final dLng = _degToRad(lng2! - lng1!);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  /// Formats the distance between two coordinate pairs (e.g. `'3.4 km'`),
  /// returning `null` for null or 0.0 coordinates.
  static String? formatDistanceKm(
    double? lat1,
    double? lng1,
    double? lat2,
    double? lng2,
  ) {
    final km = distanceKm(lat1, lng1, lat2, lng2);
    if (km == null) return null;
    if (km < 0.1) return '< 0.1 km';
    if (km < 10.0) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }

  static double _degToRad(double degrees) => degrees * (math.pi / 180.0);
}
