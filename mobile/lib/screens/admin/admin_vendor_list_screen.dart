import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'admin_add_vendor_screen.dart';
import '../../models/vendor.dart';

typedef DistanceKmFn = double Function({
  required double lat1,
  required double lon1,
  required double lat2,
  required double lon2,
});

class AdminVendorListScreen extends StatelessWidget {
  const AdminVendorListScreen({
    super.key,
    required this.userLat,
    required this.userLng,
    required this.filterByDistance,
    required this.radiusKm,
    required this.selectedCategories,
    required this.onFilterByDistanceChanged,
    required this.onRadiusChanged,
    required this.onToggleCategory,
    required this.distanceKm,
  });

  final double userLat;
  final double userLng;
  final bool filterByDistance;
  final double radiusKm;
  final Set<String> selectedCategories;
  final void Function(bool value) onFilterByDistanceChanged;
  final void Function(double value) onRadiusChanged;
  final void Function(String category) onToggleCategory;
  final DistanceKmFn distanceKm;

  static const _allCategories = <String>[
    'tea',
    'snacks',
    'fruits',
    'meals',
    'street_food',
    'dessert',
    'other',
  ];

  String _prettyCategory(String c) {
    switch (c) {
      case 'street_food':
        return 'Street Food';
      default:
        return c.replaceAll('_', ' ').trim().toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Filters',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _allCategories.length,
                  separatorBuilder: (context, index) => const SizedBox(width: 10),
                  itemBuilder: (context, i) {
                    final c = _allCategories[i];
                    final selected = selectedCategories.contains(c);
                    return ChoiceChip(
                      label: Text(_prettyCategory(c)),
                      selected: selected,
                      onSelected: (_) => onToggleCategory(c),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                value: filterByDistance,
                onChanged: onFilterByDistanceChanged,
                contentPadding: EdgeInsets.zero,
                title: const Text('Filter by distance'),
                subtitle: const Text('Turn off to show all vendors'),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: radiusKm.clamp(1.0, 50.0),
                      min: 1,
                      max: 50,
                      divisions: 49,
                      label: '${radiusKm.toStringAsFixed(0)} km',
                      onChanged: filterByDistance ? onRadiusChanged : null,
                    ),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      '${radiusKm.toStringAsFixed(0)} km',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, Object?>>>(
            stream: FirebaseFirestore.instance.collection('vendors').snapshots(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(child: Text('Error: ${snap.error}'));
              }

              final docs = snap.data?.docs ?? [];
              final allVendors =
                  docs.map((d) => Vendor.fromFirestore(d.id, d.data())).toList();

              final withDistance = allVendors
                  .where((v) => selectedCategories.contains(v.category))
                  .map((v) {
                    final dist = distanceKm(
                      lat1: userLat,
                      lon1: userLng,
                      lat2: v.lat,
                      lon2: v.lng,
                    );
                    return (vendor: v, distanceKm: dist);
                  })
                  .toList();

              final filtered = (filterByDistance
                      ? withDistance.where((x) => x.distanceKm <= radiusKm)
                      : withDistance)
                  .toList()
                ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

              if (filtered.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No vendors match the current filters.\n\nTotal: ${docs.length} · Category match: ${withDistance.length}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              return ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final v = filtered[i].vendor;
                  final d = filtered[i].distanceKm;

                  return ListTile(
                    leading: v.photoUrl == null || v.photoUrl!.isEmpty
                        ? const CircleAvatar(child: Icon(Icons.storefront))
                        : CircleAvatar(backgroundImage: NetworkImage(v.photoUrl!)),
                    title: Text(v.name),
                    subtitle: Text(
                      '${_prettyCategory(v.category)} · ${d.toStringAsFixed(2)} km',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AdminAddVendorScreen(
                                  initialLat: userLat,
                                  initialLng: userLng,
                                  vendor: v,
                                  standalone: true,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: 'Edit vendor',
                        ),
                        Icon(
                          v.isActive ? Icons.visibility : Icons.visibility_off,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Switch(
                          value: v.isActive,
                          onChanged: (val) async {
                            await FirebaseFirestore.instance
                                .collection('vendors')
                                .doc(v.id)
                                .update({'isActive': val});
                          },
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
