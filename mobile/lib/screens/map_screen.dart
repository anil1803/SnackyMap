import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';

import '../models/vendor.dart';
import '../services/directions_service.dart';

typedef OnVendorTap = void Function(Vendor vendor);

typedef DistanceKmFn = double Function({
  required double lat1,
  required double lon1,
  required double lat2,
  required double lon2,
});

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.userLat,
    required this.userLng,
    required this.radiusKm,
    required this.selectedCategories,
    required this.distanceKm,
  });

  final double userLat;
  final double userLng;
  final double radiusKm;
  final Set<String> selectedCategories;
  final DistanceKmFn distanceKm;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  String? _selectedVendorId;
  List<LatLng>? _route;
  bool _routing = false;
  bool _sheetInteracting = false;
  Timer? _sheetResetTimer;

  void _setSheetInteracting(bool value) {
    if (!mounted) return;
    if (_sheetInteracting == value) return;
    setState(() => _sheetInteracting = value);
  }

  void _bumpSheetInteracting() {
    _setSheetInteracting(true);
    _sheetResetTimer?.cancel();
    _sheetResetTimer = Timer(const Duration(milliseconds: 250), () {
      _setSheetInteracting(false);
    });
  }

  @override
  void dispose() {
    _sheetResetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = LatLng(widget.userLat, widget.userLng);

    Future<void> openDirections(Vendor v) async {
      setState(() {
        _routing = true;
        _route = null;
      });
      try {
        final points = await DirectionsService().routeLatLng(
          originLat: widget.userLat,
          originLng: widget.userLng,
          destLat: v.lat,
          destLng: v.lng,
        );
        setState(() {
          _route = points.map((p) => LatLng(p[0], p[1])).toList();
        });
      } catch (_) {
        final origin = '${widget.userLat},${widget.userLng}';
        final destination = '${v.lat},${v.lng}';
        final uri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&origin=$origin&destination=$destination&travelmode=driving',
        );
        final mode = kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication;
        final ok = await launchUrl(uri, mode: mode);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open directions.')),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _routing = false;
          });
        }
      }
    }

    return StreamBuilder<QuerySnapshot<Map<String, Object?>>>(
      stream: FirebaseFirestore.instance.collection('vendors').snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text('Error: ${snap.error}'));
        }

        final docs = snap.data?.docs ?? [];
        final all = docs.map((d) => Vendor.fromFirestore(d.id, d.data())).toList();
        final active = all.where((v) => v.isActive).toList();

        final filtered = active
            .where((v) => widget.selectedCategories.contains(v.category))
            .map((v) {
              final dist = widget.distanceKm(
                lat1: widget.userLat,
                lon1: widget.userLng,
                lat2: v.lat,
                lon2: v.lng,
              );
              return (vendor: v, distanceKm: dist);
            })
            .where((x) => x.distanceKm <= widget.radiusKm)
            .toList();

        filtered.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

        final selected = _selectedVendorId == null
            ? null
            : filtered
                .map((x) => x.vendor)
                .where((v) => v.id == _selectedVendorId)
                .cast<Vendor?>()
                .firstOrNull;

        final markers = <Marker>[
          Marker(
            point: user,
            width: 44,
            height: 44,
            child: const _Pin(color: Colors.blue, icon: Icons.my_location),
          ),
          ...filtered.map(
            (item) => Marker(
              point: LatLng(item.vendor.lat, item.vendor.lng),
              width: 44,
              height: 44,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedVendorId = item.vendor.id;
                  });
                  _mapController.move(
                    LatLng(item.vendor.lat, item.vendor.lng),
                    _mapController.camera.zoom,
                  );
                },
                child: _Pin(
                  color: item.vendor.id == _selectedVendorId
                      ? Colors.deepPurple
                      : Colors.deepOrange,
                  icon: Icons.storefront,
                ),
              ),
            ),
          ),
        ];

        return Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: user,
                initialZoom: _zoomForRadius(widget.radiusKm),
                interactionOptions: InteractionOptions(
                  flags: _sheetInteracting ? InteractiveFlag.none : InteractiveFlag.all,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.snackymap.mobile',
                ),
                if (_route != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _route!,
                        color: Colors.blue,
                        strokeWidth: 5,
                      ),
                    ],
                  ),
                MarkerLayer(markers: markers),
                RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution(
                      'OpenStreetMap contributors',
                      onTap: () {},
                    ),
                  ],
                ),
              ],
            ),
            Listener(
              onPointerDown: (_) => _setSheetInteracting(true),
              onPointerUp: (_) => _setSheetInteracting(false),
              onPointerCancel: (_) => _setSheetInteracting(false),
              onPointerSignal: (_) => _bumpSheetInteracting(),
              child: DraggableScrollableSheet(
                initialChildSize: 0.22,
                minChildSize: 0.18,
                maxChildSize: 0.65,
                builder: (context, scrollController) {
                  return Material(
                    elevation: 12,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      const SizedBox(height: 8),
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Theme.of(context).dividerColor,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Text(
                          'Vendors nearby (${filtered.length}) · ${widget.radiusKm.toStringAsFixed(1)} km',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (_routing)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: LinearProgressIndicator(minHeight: 3),
                        ),
                      if (selected != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: _SelectedVendorCard(
                            vendor: selected,
                            userLat: widget.userLat,
                            userLng: widget.userLng,
                          ),
                        ),
                      const Divider(height: 1),
                      Expanded(
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (n) {
                            if (n is ScrollStartNotification ||
                                n is ScrollUpdateNotification ||
                                n is OverscrollNotification) {
                              _setSheetInteracting(true);
                            }
                            if (n is ScrollEndNotification) {
                              _setSheetInteracting(false);
                            }
                            return false;
                          },
                          child: ListView.separated(
                            controller: scrollController,
                            itemCount: filtered.length,
                            separatorBuilder: (context, index) => const Divider(height: 1),
                            itemBuilder: (context, idx) {
                              final item = filtered[idx];
                              final v = item.vendor;
                              final selectedRow = v.id == _selectedVendorId;
                              return ListTile(
                                selected: selectedRow,
                                leading: v.photoUrl == null || v.photoUrl!.isEmpty
                                    ? const CircleAvatar(child: Icon(Icons.storefront))
                                    : CircleAvatar(backgroundImage: NetworkImage(v.photoUrl!)),
                                title: Text(v.name),
                                subtitle: Text(
                                  '${v.category} · ${item.distanceKm.toStringAsFixed(2)} km',
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.directions),
                                  tooltip: 'Directions',
                                  onPressed: () => openDirections(v),
                                ),
                                onTap: () {
                                  setState(() {
                                    _selectedVendorId = v.id;
                                  });
                                  _mapController.move(
                                    LatLng(v.lat, v.lng),
                                    _mapController.camera.zoom,
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  double _zoomForRadius(double radiusKm) {
    // Very rough heuristic.
    // 0.5km ~ 15, 1km ~ 14, 3km ~ 13, 5km ~ 12, 10km ~ 11
    if (radiusKm <= 0.75) return 15;
    if (radiusKm <= 1.5) return 14;
    if (radiusKm <= 3.5) return 13;
    if (radiusKm <= 6.5) return 12;
    return 11;
  }
}

class _SelectedVendorCard extends StatelessWidget {
  const _SelectedVendorCard({required this.vendor, required this.userLat, required this.userLng});

  final Vendor vendor;
  final double userLat;
  final double userLng;

  Future<void> _openDirections(BuildContext context) async {
    final origin = '$userLat,$userLng';
    final destination = '${vendor.lat},${vendor.lng}';
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&origin=$origin&destination=$destination&travelmode=driving',
    );

    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open directions.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (vendor.photoUrl != null && vendor.photoUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                vendor.photoUrl!,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
              ),
            )
          else
            const CircleAvatar(
              radius: 26,
              child: Icon(Icons.storefront),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vendor.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(vendor.category),
                if ((vendor.addressText ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(vendor.addressText!),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.call, size: 16),
                    const SizedBox(width: 6),
                    Text(vendor.phone),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () => _openDirections(context),
                    icon: const Icon(Icons.directions),
                    label: const Text('Directions'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension on Iterable<Vendor?> {
  Vendor? get firstOrNull {
    for (final v in this) {
      return v;
    }
    return null;
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.color, required this.icon});

  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 22),
    );
  }
}
