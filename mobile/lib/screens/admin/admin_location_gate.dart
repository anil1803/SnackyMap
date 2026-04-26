import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'admin_shell.dart';

class AdminLocationGate extends StatefulWidget {
  const AdminLocationGate({super.key});

  @override
  State<AdminLocationGate> createState() => _AdminLocationGateState();
}

class _AdminLocationGateState extends State<AdminLocationGate> {
  bool _loading = true;
  Position? _position;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) throw StateError('Location services are disabled.');

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw StateError('Location permission denied.');
      }
      if (permission == LocationPermission.deniedForever) {
        throw StateError('Location permission permanently denied.');
      }

      final pos = await Geolocator.getCurrentPosition();
      setState(() {
        _position = pos;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final pos = _position;
    if (pos == null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? 'Unable to get location'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _initLocation,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(body: AdminShell(position: pos));
  }
}
