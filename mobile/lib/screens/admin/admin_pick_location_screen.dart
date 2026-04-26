import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class AdminPickLocationScreen extends StatefulWidget {
  const AdminPickLocationScreen({
    super.key,
    required this.initialLat,
    required this.initialLng,
  });

  final double initialLat;
  final double initialLng;

  @override
  State<AdminPickLocationScreen> createState() => _AdminPickLocationScreenState();
}

class _AdminPickLocationScreenState extends State<AdminPickLocationScreen> {
  late LatLng _selected;

  @override
  void initState() {
    super.initState();
    _selected = LatLng(widget.initialLat, widget.initialLng);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick location'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(_selected);
            },
            child: const Text('Done'),
          ),
        ],
      ),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(
          target: _selected,
          zoom: 16,
        ),
        markers: {
          Marker(
            markerId: const MarkerId('selected'),
            position: _selected,
            draggable: true,
            onDragEnd: (p) => setState(() => _selected = p),
          ),
        },
        onTap: (p) => setState(() => _selected = p),
        myLocationEnabled: true,
        myLocationButtonEnabled: true,
        zoomControlsEnabled: false,
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${_selected.latitude.toStringAsFixed(6)}, ${_selected.longitude.toStringAsFixed(6)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(_selected);
                },
                child: const Text('Use'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
