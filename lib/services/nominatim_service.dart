import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class PlaceSuggestion {
  final String displayName;
  final String road;
  final String city;
  final String state;
  final String postcode;
  final double lat;
  final double lon;

  PlaceSuggestion({
    required this.displayName,
    required this.road,
    required this.city,
    required this.state,
    required this.postcode,
    required this.lat,
    required this.lon,
  });
}

class NominatimService {
  static final Dio _dio = Dio(BaseOptions(
    baseUrl: 'https://nominatim.openstreetmap.org',
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 15),
  ));

  static Future<List<PlaceSuggestion>> searchPlaces(String query) async {
    if (query.trim().length < 3) return [];

    try {
      final response = await _dio.get('/search', queryParameters: {
        'q': query,
        'format': 'json',
        'addressdetails': '1',
        'countrycodes': 'in',
        'limit': '6',
      });

      if (response.statusCode == 200 && response.data is List) {
        return (response.data as List).map((item) {
          final addr = item['address'] as Map<String, dynamic>? ?? {};

          final road = addr['road'] ??
              addr['suburb'] ??
              addr['neighbourhood'] ??
              addr['quarter'] ??
              '';

          final city = addr['city'] ??
              addr['town'] ??
              addr['village'] ??
              addr['county'] ??
              addr['district'] ??
              '';

          final state = addr['state'] ?? '';
          final postcode = addr['postcode'] ?? '';

          return PlaceSuggestion(
            displayName: item['display_name'] ?? '',
            road: road.toString(),
            city: city.toString(),
            state: state.toString(),
            postcode: postcode.toString(),
            lat: double.tryParse(item['lat']?.toString() ?? '0') ?? 0.0,
            lon: double.tryParse(item['lon']?.toString() ?? '0') ?? 0.0,
          );
        }).toList();
      }
    } catch (e) {
      debugPrint('Nominatim error: $e');
    }
    return [];
  }

  static Future<PlaceSuggestion?> reverseGeocode(double lat, double lon) async {
    try {
      final response = await _dio.get('/reverse', queryParameters: {
        'lat': lat,
        'lon': lon,
        'format': 'json',
        'addressdetails': '1',
      });

      if (response.statusCode == 200 && response.data != null) {
        final item = response.data;
        final addr = item['address'] as Map<String, dynamic>? ?? {};

        final road = addr['road'] ??
            addr['suburb'] ??
            addr['neighbourhood'] ??
            addr['quarter'] ??
            '';

        final city = addr['city'] ??
            addr['town'] ??
            addr['village'] ??
            addr['county'] ??
            addr['district'] ??
            '';

        final state = addr['state'] ?? '';
        final postcode = addr['postcode'] ?? '';

        return PlaceSuggestion(
          displayName: item['display_name'] ?? '',
          road: road.toString(),
          city: city.toString(),
          state: state.toString(),
          postcode: postcode.toString(),
          lat: lat,
          lon: lon,
        );
      }
    } catch (e) {
      debugPrint('Nominatim reverse error: $e');
    }
    return null;
  }
}
