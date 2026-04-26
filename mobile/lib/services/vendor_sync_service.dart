import 'package:flutter/foundation.dart';
import 'package:cloud_functions/cloud_functions.dart';

class VendorSyncService {
  VendorSyncService();

  Future<void> syncNearbyVendors({
    required double lat,
    required double lng,
    required int radiusMeters,
  }) async {
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('syncNearbyVendors');

      await callable.call(<String, Object?>{
        'lat': lat,
        'lng': lng,
        'radiusMeters': radiusMeters,
      });
    } catch (e) {
      if (kDebugMode) {
        rethrow;
      }
    }
  }
}
