import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../models/vendor.dart';
import '../screens/vendor_detail_screen.dart';
import '../services/vendor_sync_service.dart';

typedef DistanceKmFn = double Function({
  required double lat1,
  required double lon1,
  required double lat2,
  required double lon2,
});

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.position,
    required this.radiusKm,
    required this.openNowOnly,
    required this.selectedCategories,
    required this.onRadiusChanged,
    required this.onOpenNowChanged,
    required this.onToggleCategory,
    required this.distanceKm,
  });

  final Position position;
  final double radiusKm;
  final bool openNowOnly;
  final Set<String> selectedCategories;
  final void Function(double value) onRadiusChanged;
  final void Function(bool value) onOpenNowChanged;
  final void Function(String category) onToggleCategory;
  final DistanceKmFn distanceKm;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static bool _syncedThisLaunch = false;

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

  void _maybeSyncNearbyVendors() {
    final enabled = (dotenv.env['ENABLE_PLACES_SYNC'] ?? 'false').trim() == 'true';
    if (!enabled) {
      return;
    }
    if (_syncedThisLaunch) {
      return;
    }
    _syncedThisLaunch = true;

    VendorSyncService()
        .syncNearbyVendors(
          lat: widget.position.latitude,
          lng: widget.position.longitude,
          radiusMeters: (widget.radiusKm * 1000).round(),
        )
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    _maybeSyncNearbyVendors();

    final pos = widget.position;

    const headerTop = Color(0xFF0F0A1E);
    const headerBottom = Color(0xFF2B1B45);

    final uid = FirebaseAuth.instance.currentUser?.uid;

    return SafeArea(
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
          final activeVendors = allVendors.where((v) => v.isActive).toList();

          final items = activeVendors
              .where((v) => widget.selectedCategories.contains(v.category))
              .map((v) {
                final dist = widget.distanceKm(
                  lat1: pos.latitude,
                  lon1: pos.longitude,
                  lat2: v.lat,
                  lon2: v.lng,
                );
                return (vendor: v, distanceKm: dist);
              })
              .where((x) => x.distanceKm <= widget.radiusKm)
              .toList()
            ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

          final visible = widget.openNowOnly ? items : items;

          final trending = visible.take(10).toList();
          final hiddenGems =
              visible.length <= 10 ? <({Vendor vendor, double distanceKm})>[] : visible.skip(10).take(10).toList();
          final bestEats = visible.take(10).toList();

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                floating: false,
                snap: false,
                elevation: 0,
                backgroundColor: headerTop,
                foregroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                centerTitle: false,
                titleSpacing: 12,
                leading: IconButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Menu')),
                    );
                  },
                  icon: const Icon(Icons.menu),
                ),
                title: LayoutBuilder(
                  builder: (context, constraints) {
                    final available = constraints.maxWidth;
                    final maxWidth = available.isFinite ? available - 96 : 420;
                    return ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: maxWidth.clamp(220.0, 520.0).toDouble(),
                      ),
                      child: _headerLogo(height: 44),
                    );
                  },
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: uid == null
                        ? _BellWithBadge(
                            count: 0,
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Notifications')),
                              );
                            },
                          )
                        : StreamBuilder<QuerySnapshot<Map<String, Object?>>>(
                            stream: FirebaseFirestore.instance
                                .collection('users')
                                .doc(uid)
                                .collection('notifications')
                                .where('read', isEqualTo: false)
                                .snapshots(),
                            builder: (context, snap) {
                              final count = snap.data?.docs.length ?? 0;
                              return _BellWithBadge(
                                count: count,
                                onTap: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Notifications'),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ],
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(72),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [headerTop, headerBottom],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            readOnly: true,
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Search coming soon')),
                              );
                            },
                            decoration: InputDecoration(
                              hintText: 'What are you craving today?',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.filter_list),
                                onPressed: () {
                                  showModalBottomSheet<void>(
                                    context: context,
                                    isScrollControlled: true,
                                    builder: (ctx) {
                                      return SafeArea(
                                        child: Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            0,
                                            12,
                                            0,
                                            16,
                                          ),
                                          child: _FiltersBar(
                                            radiusKm: widget.radiusKm,
                                            openNowOnly: widget.openNowOnly,
                                            selectedCategories:
                                                widget.selectedCategories,
                                            onRadiusChanged: widget.onRadiusChanged,
                                            onOpenNowChanged:
                                                widget.onOpenNowChanged,
                                            onToggleCategory:
                                                widget.onToggleCategory,
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                              filled: true,
                              fillColor:
                                  const Color(0xFFFDF7EE).withValues(alpha: 0.96),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _FiltersBar._allCategories.take(8).length,
                      separatorBuilder: (context, index) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final c = _FiltersBar._allCategories.take(8).elementAt(index);
                        final selected = widget.selectedCategories.contains(c);
                        final chip = _chipStyleForCategory(c);
                        return ChoiceChip(
                          avatar: Icon(
                            _categoryIcon(c),
                            size: 18,
                          ),
                          label: Text(_prettyCategory(c)),
                          selected: selected,
                          onSelected: (_) => widget.onToggleCategory(c),
                          labelStyle: const TextStyle(fontWeight: FontWeight.w800),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          selectedColor: chip.selected,
                          backgroundColor: chip.unselected,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        );
                      },
                    ),
                  ),
                ),
              ),
              if (visible.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No vendors found in this radius.'),
                    ),
                  ),
                )
              else ...[
                _Section(
                  leadingIcon: Icons.local_fire_department,
                  title: 'Trending Near You',
                  items: trending,
                  onSeeAll: () => _showAll(context, title: 'Trending Near You', items: trending),
                ),
                _Section(
                  leadingIcon: Icons.diamond,
                  title: 'Hidden Gems',
                  items: hiddenGems,
                  onSeeAll: () => _showAll(context, title: 'Hidden Gems', items: hiddenGems),
                ),
                _Section(
                  leadingIcon: Icons.paid,
                  title: 'Best Eats Under ₹50',
                  items: bestEats,
                  onSeeAll: () => _showAll(context, title: 'Best Eats Under ₹50', items: bestEats),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _prettyCategory(String raw) {
    switch (raw) {
      case 'street_food':
        return 'Street Food';
      default:
        return raw.replaceAll('_', ' ').trim();
    }
  }

  static IconData _categoryIcon(String raw) {
    switch (raw) {
      case 'tea':
        return Icons.local_cafe;
      case 'snacks':
        return Icons.fastfood;
      case 'fruits':
        return Icons.apple;
      case 'meals':
        return Icons.restaurant;
      case 'street_food':
        return Icons.storefront;
      case 'dessert':
        return Icons.icecream;
      default:
        return Icons.more_horiz;
    }
  }

  static ({Color selected, Color unselected}) _chipStyleForCategory(String raw) {
    switch (raw) {
      case 'street_food':
        return (
          selected: const Color(0xFFFFE0B2),
          unselected: const Color(0xFFFFF3E0),
        );
      case 'tea':
        return (
          selected: const Color(0xFFE0F2FE),
          unselected: const Color(0xFFF0F9FF),
        );
      case 'snacks':
        return (
          selected: const Color(0xFFE9D5FF),
          unselected: const Color(0xFFF3E8FF),
        );
      case 'fruits':
        return (
          selected: const Color(0xFFDCFCE7),
          unselected: const Color(0xFFF0FDF4),
        );
      case 'meals':
        return (
          selected: const Color(0xFFFFEDD5),
          unselected: const Color(0xFFFFF7ED),
        );
      case 'dessert':
        return (
          selected: const Color(0xFFFFE4E6),
          unselected: const Color(0xFFFFF1F2),
        );
      default:
        return (
          selected: const Color(0xFFE5E7EB),
          unselected: const Color(0xFFF3F4F6),
        );
    }
  }

  void _showAll(
    BuildContext context, {
    required String title,
    required List<({Vendor vendor, double distanceKm})> items,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, idx) {
                    final v = items[idx].vendor;
                    final d = items[idx].distanceKm;
                    return ListTile(
                      leading: v.photoUrl == null || v.photoUrl!.isEmpty
                          ? const CircleAvatar(child: Icon(Icons.storefront))
                          : CircleAvatar(backgroundImage: NetworkImage(v.photoUrl!)),
                      title: Text(v.name),
                      subtitle: Text('${_prettyCategory(v.category)} · ${d.toStringAsFixed(2)} km'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => VendorDetailScreen(
                              vendor: v,
                              userLat: widget.position.latitude,
                              userLng: widget.position.longitude,
                              distanceKm: d,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.leadingIcon,
    required this.title,
    required this.items,
    required this.onSeeAll,
  });

  final IconData leadingIcon;
  final String title;
  final List<({Vendor vendor, double distanceKm})> items;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());

    final theme = Theme.of(context);

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    leadingIcon,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onSeeAll,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.primary,
                    textStyle: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  child: const Text('See all'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 220,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (context, index) => const SizedBox(width: 12),
                itemBuilder: (context, idx) {
                  final item = items[idx];
                  return _VendorCard(vendor: item.vendor, distanceKm: item.distanceKm);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.vendor, required this.distanceKm});

  final Vendor vendor;
  final double distanceKm;

  double get _rating {
    final h = vendor.id.hashCode.abs() % 30;
    return 4.0 + (h / 100);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPhoto = vendor.photoUrl != null && vendor.photoUrl!.isNotEmpty;
    return InkWell(
      onTap: () {
        final home = context.findAncestorWidgetOfExactType<HomeScreen>();
        if (home == null) {
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VendorDetailScreen(
              vendor: vendor,
              userLat: home.position.latitude,
              userLng: home.position.longitude,
              distanceKm: distanceKm,
            ),
          ),
        );
      },
      child: SizedBox(
        width: 160,
        child: Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!hasPhoto)
                      Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: const Center(
                          child: Icon(Icons.storefront, size: 34),
                        ),
                      )
                    else
                      Image.network(
                        vendor.photoUrl!,
                        fit: BoxFit.cover,
                      ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.0),
                            Colors.black.withValues(alpha: 0.25),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${distanceKm.toStringAsFixed(1)} km',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star, size: 14, color: Color(0xFFF59E0B)),
                            const SizedBox(width: 4),
                            Text(
                              _rating.toStringAsFixed(1),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!vendor.verified)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Unverified',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF111827),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vendor.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _HomeScreenState._prettyCategory(vendor.category),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Spacer(),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                          icon: const Icon(Icons.call, size: 18),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Call: ${vendor.phone}')),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BellWithBadge extends StatelessWidget {
  const _BellWithBadge({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(Icons.notifications_none),
            if (count > 0)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.error,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.9),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onError,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

typedef _OnToggleCategory = void Function(String category);

typedef _OnRadiusChanged = void Function(double value);

typedef _OnOpenNowChanged = void Function(bool value);

class _FiltersBar extends StatelessWidget {
  const _FiltersBar({
    required this.radiusKm,
    required this.openNowOnly,
    required this.selectedCategories,
    required this.onRadiusChanged,
    required this.onOpenNowChanged,
    required this.onToggleCategory,
  });

  final double radiusKm;
  final bool openNowOnly;
  final Set<String> selectedCategories;
  final _OnRadiusChanged onRadiusChanged;
  final _OnOpenNowChanged onOpenNowChanged;
  final _OnToggleCategory onToggleCategory;

  static const _allCategories = <String>[
    'tea',
    'snacks',
    'fruits',
    'meals',
    'street_food',
    'dessert',
    'other',
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Radius: ${radiusKm.toStringAsFixed(1)} km'),
                ),
                Switch(
                  value: openNowOnly,
                  onChanged: onOpenNowChanged,
                ),
                const Text('Open now'),
              ],
            ),
            Slider(
              value: radiusKm,
              min: 0.5,
              max: 10,
              divisions: 19,
              label: '${radiusKm.toStringAsFixed(1)} km',
              onChanged: onRadiusChanged,
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _allCategories.map((c) {
                  final selected = selectedCategories.contains(c);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(c),
                      selected: selected,
                      onSelected: (_) => onToggleCategory(c),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
