import 'package:flutter_dotenv/flutter_dotenv.dart';

enum MapProvider {
  osm,
  google,
}

MapProvider mapProviderFromEnv() {
  final raw =
      (dotenv.env['MAP_PROVIDER'] ?? const String.fromEnvironment('MAP_PROVIDER', defaultValue: 'osm'))
          .trim();
  switch (raw) {
    case 'google':
      return MapProvider.google;
    case 'osm':
    default:
      return MapProvider.osm;
  }
}
