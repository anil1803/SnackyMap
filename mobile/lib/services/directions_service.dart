import 'dart:convert';

import 'package:http/http.dart' as http;

class DirectionsService {
  Future<List<List<double>>> routeLatLng({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
  }) async {
    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/$originLng,$originLat;$destLng,$destLat?overview=full&geometries=geojson',
    );

    final resp = await http.get(uri);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StateError('Routing failed: HTTP ${resp.statusCode}');
    }

    final jsonBody = jsonDecode(resp.body) as Map<String, Object?>;
    final routes = (jsonBody['routes'] as List<Object?>?) ?? const [];
    if (routes.isEmpty) {
      throw StateError('Routing failed: no routes');
    }

    final route0 = routes.first as Map<String, Object?>;
    final geom = route0['geometry'] as Map<String, Object?>;
    final coords = (geom['coordinates'] as List<Object?>?) ?? const [];

    return coords
        .map((c) => c as List<Object?>)
        .map((c) => [
              (c[1] as num).toDouble(),
              (c[0] as num).toDouble(),
            ])
        .toList();
  }
}
