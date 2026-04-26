import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../models/vendor.dart';
import '../services/directions_service.dart';

typedef DistanceKmFn = double Function({
  required double lat1,
  required double lon1,
  required double lat2,
  required double lon2,
});

class GoogleMapScreen extends StatefulWidget {
  const GoogleMapScreen({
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
  State<GoogleMapScreen> createState() => _GoogleMapScreenState();
}

class _GoogleMapScreenState extends State<GoogleMapScreen> {
  GoogleMapController? _controller;
  String? _selectedVendorId;
  List<LatLng>? _route;
  bool _routing = false;
  bool _sheetInteracting = false;
  Timer? _sheetResetTimer;

  Future<void> _openDirections(BuildContext context, Vendor v) async {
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

      if (points.length < 2) {
        throw StateError('Routing failed: empty route');
      }

      setState(() {
        _route = points.map((p) => LatLng(p[0], p[1])).toList();
      });

      if (!kIsWeb) {
        try {
          final bounds = LatLngBounds(
            southwest: LatLng(
              points.map((p) => p[0]).reduce((a, b) => a < b ? a : b),
              points.map((p) => p[1]).reduce((a, b) => a < b ? a : b),
            ),
            northeast: LatLng(
              points.map((p) => p[0]).reduce((a, b) => a > b ? a : b),
              points.map((p) => p[1]).reduce((a, b) => a > b ? a : b),
            ),
          );
          await _controller
              ?.animateCamera(CameraUpdate.newLatLngBounds(bounds, 60));
        } catch (_) {
          // Ignore camera update failures; route polyline is already shown.
        }
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not fetch in-app route. Opening Google Maps...'),
            duration: Duration(seconds: 2),
          ),
        );
      }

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
          const SnackBar(content: Text('Could not open directions (popup blocked?).')),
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

  @override
  void dispose() {
    _sheetResetTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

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
  Widget build(BuildContext context) {
    final user = LatLng(widget.userLat, widget.userLng);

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
            final all =
                docs.map((d) => Vendor.fromFirestore(d.id, d.data())).toList();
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

        final markers = <Marker>{
          Marker(
            markerId: const MarkerId('me'),
            position: user,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
            infoWindow: const InfoWindow(title: 'You'),
          ),
          ...filtered.map(
            (item) => Marker(
              markerId: MarkerId(item.vendor.id),
              position: LatLng(item.vendor.lat, item.vendor.lng),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                item.vendor.id == _selectedVendorId
                    ? BitmapDescriptor.hueViolet
                    : BitmapDescriptor.hueOrange,
              ),
              infoWindow: InfoWindow(
                title: item.vendor.name,
                snippet: '${item.vendor.category} · ${item.distanceKm.toStringAsFixed(2)} km',
              ),
              onTap: () {
                setState(() {
                  _selectedVendorId = item.vendor.id;
                });
              },
            ),
          ),
        };

            if (kIsWeb || defaultTargetPlatform == TargetPlatform.android) {
              return Column(
                children: [
                  Expanded(
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: user,
                        zoom: _zoomForRadius(widget.radiusKm),
                      ),
                      markers: markers,
                      polylines: _route == null
                          ? const <Polyline>{}
                          : {
                              Polyline(
                                polylineId: const PolylineId('route'),
                                points: _route!,
                                color: Colors.blue,
                                width: 5,
                              ),
                            },
                      myLocationEnabled: true,
                      myLocationButtonEnabled: false,
                      onMapCreated: (c) {
                        _controller = c;
                      },
                    ),
                  ),
                  Material(
                    elevation: 12,
                    child: SafeArea(
                      top: false,
                      child: SizedBox(
                        height: 320,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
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
                              child: ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (context, index) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, idx) {
                                  final item = filtered[idx];
                                  final v = item.vendor;
                                  final selectedRow = v.id == _selectedVendorId;
                                  return ListTile(
                                    selected: selectedRow,
                                    leading: v.photoUrl == null ||
                                            v.photoUrl!.isEmpty
                                        ? const CircleAvatar(
                                            child: Icon(Icons.storefront),
                                          )
                                        : CircleAvatar(
                                            backgroundImage: NetworkImage(v.photoUrl!),
                                          ),
                                    title: Text(v.name),
                                    subtitle: Text(
                                      '${v.category} · ${item.distanceKm.toStringAsFixed(2)} km',
                                    ),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.directions),
                                      tooltip: 'Directions',
                                      onPressed: () => _openDirections(context, v),
                                    ),
                                    onTap: () {
                                      setState(() {
                                        _selectedVendorId = v.id;
                                      });
                                      _controller?.animateCamera(
                                        CameraUpdate.newLatLng(LatLng(v.lat, v.lng)),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            return Stack(
              children: [
                IgnorePointer(
                  ignoring: _sheetInteracting,
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: user,
                      zoom: _zoomForRadius(widget.radiusKm),
                    ),
                    markers: markers,
                    polylines: _route == null
                        ? const <Polyline>{}
                        : {
                            Polyline(
                              polylineId: const PolylineId('route'),
                              points: _route!,
                              color: Colors.blue,
                              width: 5,
                            ),
                          },
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomGesturesEnabled: !_sheetInteracting,
                    scrollGesturesEnabled: !_sheetInteracting,
                    rotateGesturesEnabled: !_sheetInteracting,
                    tiltGesturesEnabled: !_sheetInteracting,
                    onMapCreated: (c) {
                      _controller = c;
                    },
                  ),
                ),
                Listener(
                  onPointerDown: (_) => _setSheetInteracting(true),
                  onPointerUp: (_) => _setSheetInteracting(false),
                  onPointerCancel: (_) => _setSheetInteracting(false),
                  onPointerSignal: (_) => _bumpSheetInteracting(),
                  child: kIsWeb
                      ? PointerInterceptor(
                          child: DraggableScrollableSheet(
                            initialChildSize: 0.22,
                            minChildSize: 0.18,
                            maxChildSize: 0.65,
                            builder: (context, scrollController) {
                              return Material(
                                elevation: 12,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(16),
                                ),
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
                                          separatorBuilder: (context, index) =>
                                              const Divider(height: 1),
                                          itemBuilder: (context, idx) {
                                            final item = filtered[idx];
                                            final v = item.vendor;
                                            final selectedRow = v.id == _selectedVendorId;
                                            return ListTile(
                                              selected: selectedRow,
                                              leading: v.photoUrl == null ||
                                                      v.photoUrl!.isEmpty
                                                  ? const CircleAvatar(
                                                      child: Icon(Icons.storefront),
                                                    )
                                                  : CircleAvatar(
                                                      backgroundImage:
                                                          NetworkImage(v.photoUrl!),
                                                    ),
                                              title: Text(v.name),
                                              subtitle: Text(
                                                '${v.category} · ${item.distanceKm.toStringAsFixed(2)} km',
                                              ),
                                              trailing: IconButton(
                                                icon: const Icon(Icons.directions),
                                                tooltip: 'Directions',
                                                onPressed: () =>
                                                    _openDirections(context, v),
                                              ),
                                              onTap: () {
                                                setState(() {
                                                  _selectedVendorId = v.id;
                                                });
                                                _controller?.animateCamera(
                                                  CameraUpdate.newLatLng(
                                                    LatLng(v.lat, v.lng),
                                                  ),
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
                        )
                      : DraggableScrollableSheet(
                    initialChildSize: 0.22,
                    minChildSize: 0.18,
                    maxChildSize: 0.65,
                    builder: (context, scrollController) {
                      return Material(
                        elevation: 12,
                        borderRadius:
                            const BorderRadius.vertical(top: Radius.circular(16)),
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
                                separatorBuilder: (context, index) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, idx) {
                                  final item = filtered[idx];
                                  final v = item.vendor;
                                  final selectedRow = v.id == _selectedVendorId;
                                  return ListTile(
                                    selected: selectedRow,
                                    leading: v.photoUrl == null || v.photoUrl!.isEmpty
                                        ? const CircleAvatar(
                                            child: Icon(Icons.storefront),
                                          )
                                        : CircleAvatar(
                                            backgroundImage: NetworkImage(v.photoUrl!),
                                          ),
                                    title: Text(v.name),
                                    subtitle: Text(
                                      '${v.category} · ${item.distanceKm.toStringAsFixed(2)} km',
                                    ),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.directions),
                                      tooltip: 'Directions',
                                      onPressed: () => _openDirections(context, v),
                                    ),
                                    onTap: () {
                                      setState(() {
                                        _selectedVendorId = v.id;
                                      });
                                      _controller?.animateCamera(
                                        CameraUpdate.newLatLng(LatLng(v.lat, v.lng)),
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

    final mode = kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication;
    if (!await launchUrl(uri, mode: mode)) {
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
