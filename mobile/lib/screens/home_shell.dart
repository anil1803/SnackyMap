import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../config/map_provider.dart';
import 'home_screen.dart';
import 'google_map_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.position});

  final Position position;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

  double _radiusKm = 2.0;
  bool _openNowOnly = false;
  final Set<String> _selectedCategories = {
    'tea',
    'snacks',
    'fruits',
    'meals',
    'street_food',
    'dessert',
    'other',
  };

  Widget _headerLogo({required double height}) {
    return SizedBox(
      height: height,
      child: ClipRect(
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 0.62,
          child: Image.asset(
            'assets/header_logo.png',
            fit: BoxFit.fitHeight,
            alignment: Alignment.centerLeft,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage('assets/header_logo.png'), context);
  }

  double _distanceKm({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degToRad(double deg) => deg * (math.pi / 180.0);

  @override
  Widget build(BuildContext context) {
    final pos = widget.position;
    final provider = mapProviderFromEnv();

    const headerTop = Color(0xFF0F0A1E);
    const headerBottom = Color(0xFF2B1B45);

    final mapBody = provider == MapProvider.google
        ? GoogleMapScreen(
            userLat: pos.latitude,
            userLng: pos.longitude,
            radiusKm: _radiusKm,
            selectedCategories: _selectedCategories,
            distanceKm: _distanceKm,
          )
        : MapScreen(
            userLat: pos.latitude,
            userLng: pos.longitude,
            radiusKm: _radiusKm,
            selectedCategories: _selectedCategories,
            distanceKm: _distanceKm,
          );

    final screens = <Widget>[
      HomeScreen(
        position: pos,
        radiusKm: _radiusKm,
        openNowOnly: _openNowOnly,
        selectedCategories: _selectedCategories,
        onRadiusChanged: (v) => setState(() => _radiusKm = v),
        onOpenNowChanged: (v) => setState(() => _openNowOnly = v),
        onToggleCategory: (c) {
          setState(() {
            if (_selectedCategories.contains(c)) {
              _selectedCategories.remove(c);
            } else {
              _selectedCategories.add(c);
            }
          });
        },
        distanceKm: _distanceKm,
      ),
      Scaffold(
        appBar: AppBar(
          elevation: 0,
          backgroundColor: headerTop,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleSpacing: 12,
          title: LayoutBuilder(
            builder: (context, constraints) {
              final available = constraints.maxWidth;
              final maxWidth = available.isFinite ? available - 120 : 220;
              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxWidth.clamp(160.0, 360.0).toDouble(),
                ),
                child: _headerLogo(height: 44),
              );
            },
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                  ),
                  child: Text(
                    provider == MapProvider.google ? 'Google Maps' : 'OpenStreetMap',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
          flexibleSpace: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [headerTop, headerBottom],
              ),
            ),
          ),
        ),
        body: mapBody,
      ),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.list),
            label: 'List',
          ),
          NavigationDestination(
            icon: Icon(Icons.map),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'User',
          ),
        ],
      ),
    );
  }
}
