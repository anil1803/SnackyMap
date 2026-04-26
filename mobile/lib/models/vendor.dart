import 'package:cloud_firestore/cloud_firestore.dart';

class Vendor {
  final String id;
  final String name;
  final String category;
  final String phone;
  final double lat;
  final double lng;
  final String geohash;
  final String? addressText;
  final String? openingHours;
  final bool isActive;
  final String? photoUrl;
  final bool verified;

  const Vendor({
    required this.id,
    required this.name,
    required this.category,
    required this.phone,
    required this.lat,
    required this.lng,
    required this.geohash,
    required this.addressText,
    required this.openingHours,
    required this.isActive,
    required this.photoUrl,
    required this.verified,
  });

  factory Vendor.fromFirestore(String id, Map<String, Object?> data) {
    final geo = data['location'];
    final geoPoint = geo is GeoPoint ? geo : null;
    final lat = (data['lat'] as num?)?.toDouble() ?? geoPoint?.latitude ?? 0;
    final lng = (data['lng'] as num?)?.toDouble() ?? geoPoint?.longitude ?? 0;

    return Vendor(
      id: id,
      name: (data['name'] as String?) ?? '',
      category: (data['category'] as String?) ?? 'other',
      phone: (data['phone'] as String?) ?? '',
      lat: lat,
      lng: lng,
      geohash: (data['geohash'] as String?) ?? '',
      addressText: data['addressText'] as String?,
      openingHours: data['openingHours'] as String?,
      isActive: (data['isActive'] as bool?) ?? true,
      photoUrl: data['photoUrl'] as String?,
      verified: (data['verified'] as bool?) ?? true,
    );
  }
}
