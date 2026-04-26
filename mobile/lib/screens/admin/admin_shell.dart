import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'admin_add_vendor_screen.dart';
import 'admin_vendor_list_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.position});

  final Position position;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tabIndex = 0;

  double _radiusKm = 10.0;
  bool _filterByDistance = false;
  final Set<String> _selectedCategories = {
    'tea',
    'snacks',
    'fruits',
    'meals',
    'street_food',
    'dessert',
    'other',
  };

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
  Widget build(BuildContext context) {
    const headerTop = Color(0xFF0F0A1E);
    const headerBottom = Color(0xFF2B1B45);

    final screens = <Widget>[
      AdminVendorListScreen(
        userLat: widget.position.latitude,
        userLng: widget.position.longitude,
        filterByDistance: _filterByDistance,
        radiusKm: _radiusKm,
        selectedCategories: _selectedCategories,
        onFilterByDistanceChanged: (v) => setState(() => _filterByDistance = v),
        onRadiusChanged: (v) => setState(() => _radiusKm = v),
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
      AdminAddVendorScreen(
        initialLat: widget.position.latitude,
        initialLng: widget.position.longitude,
      ),
    ];

    return Scaffold(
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
          IconButton(
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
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
      body: screens[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Vendors',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_business_outlined),
            selectedIcon: Icon(Icons.add_business),
            label: 'Add',
          ),
        ],
      ),
    );
  }
}
