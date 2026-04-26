import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/vendor.dart';

class VendorDetailScreen extends StatefulWidget {
  const VendorDetailScreen({
    super.key,
    required this.vendor,
    required this.userLat,
    required this.userLng,
    required this.distanceKm,
  });

  final Vendor vendor;
  final double userLat;
  final double userLng;
  final double distanceKm;

  @override
  State<VendorDetailScreen> createState() => _VendorDetailScreenState();
}

class _VendorDetailScreenState extends State<VendorDetailScreen> {
  final _reviewController = TextEditingController();
  int _rating = 5;
  bool _submitting = false;

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  CollectionReference<Map<String, Object?>> get _reviewsRef => FirebaseFirestore
      .instance
      .collection('vendors')
      .doc(widget.vendor.id)
      .collection('reviews');

  DocumentReference<Map<String, Object?>> get _vendorRef => FirebaseFirestore
      .instance
      .collection('vendors')
      .doc(widget.vendor.id);

  DocumentReference<Map<String, Object?>> get _quickReviewRef {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anon';
    return _vendorRef.collection('quick_reviews').doc(uid);
  }

  Future<void> _openDirections(BuildContext context) async {
    final origin = '${widget.userLat},${widget.userLng}';
    final destination = '${widget.vendor.lat},${widget.vendor.lng}';
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&origin=$origin&destination=$destination&travelmode=driving',
    );

    final mode = kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication;
    final ok = await launchUrl(uri, mode: mode);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open directions.')),
      );
    }
  }

  Future<void> _showAddReviewSheet(BuildContext context) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to add a review.')),
      );
      return;
    }

    _reviewController.clear();
    setState(() {
      _rating = 5;
    });

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final viewInsets = MediaQuery.viewInsetsOf(ctx);
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add Review',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
              ),
              const SizedBox(height: 12),
              Row(
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    onPressed: () => setState(() => _rating = star),
                    icon: Icon(
                      star <= _rating ? Icons.star : Icons.star_border,
                      color: const Color(0xFFF59E0B),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _reviewController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Share your experience...',
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submitting
                      ? null
                      : () async {
                          final text = _reviewController.text.trim();
                          if (text.isEmpty) {
                            return;
                          }
                          setState(() {
                            _submitting = true;
                          });
                          try {
                            await _reviewsRef.add({
                              'uid': uid,
                              'rating': _rating,
                              'text': text,
                              'createdAt': FieldValue.serverTimestamp(),
                            });
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                            }
                          } catch (_) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(content: Text('Failed to add review.')),
                              );
                            }
                          } finally {
                            if (mounted) {
                              setState(() {
                                _submitting = false;
                              });
                            }
                          }
                        },
                  icon: const Icon(Icons.add_comment_outlined),
                  label: const Text('Add Review'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = widget.vendor;
    final hasPhoto = v.photoUrl != null && v.photoUrl!.isNotEmpty;

    return StreamBuilder<DocumentSnapshot<Map<String, Object?>>>(
      stream: _vendorRef.snapshots(),
      builder: (context, vendorSnap) {
        final vendorData = vendorSnap.data?.data() ?? const <String, Object?>{};
        final galleryUrls = ((vendorData['galleryUrls'] as List<Object?>?) ?? const [])
            .whereType<String>()
            .where((x) => x.trim().isNotEmpty)
            .toList();
        final mustTry = ((vendorData['mustTry'] as List<Object?>?) ?? const [])
            .whereType<Map>()
            .map((m) => Map<String, Object?>.from(m))
            .toList();

        final priceLabel = (vendorData['priceLabel'] as String?) ?? 'Price';
        final priceValue = (vendorData['priceValue'] as String?) ?? '₹₹';
        final hygieneValue = (vendorData['hygiene'] as String?) ?? 'Very Good';
        final crowdValue = (vendorData['crowd'] as String?) ?? 'Always Busy';
        final waitTimeValue = (vendorData['waitTime'] as String?) ?? '5–10 mins';
        final openNow = (vendorData['openNow'] as bool?) ?? true;

        final heroImages = {
          if (hasPhoto) v.photoUrl!,
          ...galleryUrls,
        }.toList();

        const footerHeight = 92.0;

        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              height: footerHeight,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.10),
                    blurRadius: 18,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _openDirections(context),
                      icon: const Icon(Icons.directions),
                      label: const Text('Directions'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showAddReviewSheet(context),
                      icon: const Icon(Icons.rate_review_outlined),
                      label: const Text('Add Review'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 300,
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (heroImages.isNotEmpty)
                        Image.network(heroImages.first, fit: BoxFit.cover)
                      else
                        Container(
                          color: const Color(0xFF111827),
                          child: const Center(
                            child: Icon(
                              Icons.storefront,
                              size: 72,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.20),
                              Colors.black.withValues(alpha: 0.75),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  IconButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Saved')),
                      );
                    },
                    icon: const Icon(Icons.favorite_border),
                  ),
                  IconButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Share')),
                      );
                    },
                    icon: const Icon(Icons.share_outlined),
                  ),
                ],
              ),
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(26)),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (v.verified)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified,
                                    size: 16,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Snacky Verified',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.error
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Unverified',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                          const Spacer(),
                          Text(
                            '${widget.distanceKm.toStringAsFixed(1)} km',
                            style: theme.textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              v.name,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            openNow ? 'Open Now' : 'Closed',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: openNow
                                  ? const Color(0xFF16A34A)
                                  : theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              v.addressText?.trim().isNotEmpty == true
                                  ? v.addressText!.trim()
                                  : 'Address not available',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.hintColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _Pill(
                            icon: Icons.storefront,
                            label: _prettyCategory(v.category),
                          ),
                          if (v.openingHours != null &&
                              v.openingHours!.trim().isNotEmpty)
                            _Pill(
                              icon: Icons.schedule,
                              label: v.openingHours!.trim(),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      const SizedBox(height: 14),
                      StreamBuilder<QuerySnapshot<Map<String, Object?>>>(
                        stream: _reviewsRef
                            .orderBy('createdAt', descending: true)
                            .snapshots(),
                        builder: (context, snap) {
                          final docs = snap.data?.docs ?? const [];
                          final ratings = docs
                              .map((d) =>
                                  (d.data()['rating'] as num?)?.toDouble())
                              .whereType<double>()
                              .toList();
                          final avg = ratings.isEmpty
                              ? 0.0
                              : ratings.reduce((a, b) => a + b) / ratings.length;
                          final label = avg >= 4.5
                              ? 'Excellent'
                              : avg >= 4.0
                                  ? 'Great'
                                  : avg >= 3.0
                                      ? 'Good'
                                      : avg > 0
                                          ? 'Okay'
                                          : 'New';

                          return Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF16A34A),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      avg <= 0 ? '--' : avg.toStringAsFixed(1),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      label,
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      ratings.isEmpty
                                          ? 'No reviews yet'
                                          : '(${ratings.length} reviews)',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.hintColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      _MetricGrid(
                        items: [
                          (
                            icon: Icons.currency_rupee,
                            title: priceLabel,
                            value: priceValue,
                            subtitle: (vendorData['priceSubtitle'] as String?) ??
                                'Affordable',
                          ),
                          (
                            icon: Icons.spa_outlined,
                            title: 'Hygiene',
                            value: hygieneValue,
                            subtitle: (vendorData['hygieneSubtitle'] as String?) ??
                                'Clean',
                          ),
                          (
                            icon: Icons.groups_outlined,
                            title: 'Crowd',
                            value: crowdValue,
                            subtitle: (vendorData['crowdSubtitle'] as String?) ??
                                'Popular',
                          ),
                          (
                            icon: Icons.schedule,
                            title: 'Wait Time',
                            value: waitTimeValue,
                            subtitle: (vendorData['waitSubtitle'] as String?) ??
                                'Typical',
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (mustTry.isNotEmpty) ...[
                        Text(
                          'Must Try',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 10),
                        Column(
                          children: mustTry.map((m) {
                            final name = (m['name'] as String?) ?? 'Must Try';
                            final desc = (m['description'] as String?) ?? '';
                            final photo = (m['photoUrl'] as String?) ?? '';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Card(
                                elevation: 0,
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          width: 58,
                                          height: 58,
                                          color: theme.colorScheme
                                              .surfaceContainerHighest,
                                          child: photo.trim().isNotEmpty
                                              ? Image.network(
                                                  photo,
                                                  fit: BoxFit.cover,
                                                )
                                              : const Icon(Icons.fastfood),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            if (desc.trim().isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                desc,
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: theme.hintColor,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (heroImages.length > 1) ...[
                        SizedBox(
                          height: 88,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: heroImages.length,
                            separatorBuilder: (context, i) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, i) {
                              final url = heroImages[i];
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: Image.network(url, fit: BoxFit.cover),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                      _QuickReviewsSection(
                        quickRef: _quickReviewRef,
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Reviews',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _showAddReviewSheet(context),
                            child: const Text('See All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      StreamBuilder<QuerySnapshot<Map<String, Object?>>>(
                        stream: _reviewsRef
                            .orderBy('createdAt', descending: true)
                            .limit(5)
                            .snapshots(),
                        builder: (context, snap) {
                          final docs = snap.data?.docs ?? const [];
                          if (docs.isEmpty) {
                            return Text(
                              'Be the first to review this vendor.',
                              style: theme.textTheme.bodyMedium
                                  ?.copyWith(color: theme.hintColor),
                            );
                          }

                          return Column(
                            children: docs.map((d) {
                              final data = d.data();
                              final rating =
                                  (data['rating'] as num?)?.toDouble() ?? 0.0;
                              final text = (data['text'] as String?) ?? '';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Card(
                                  elevation: 0,
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: theme.colorScheme
                                              .surfaceContainerHighest,
                                          child:
                                              const Icon(Icons.person_outline),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.star,
                                                    size: 16,
                                                    color: theme
                                                        .colorScheme.primary,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    rating.toStringAsFixed(1),
                                                    style: theme
                                                        .textTheme.labelLarge
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Text(text),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                      const SizedBox(height: footerHeight),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

typedef _MetricItem = ({IconData icon, String title, String value, String subtitle});

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.items});

  final List<_MetricItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: List.generate(items.length, (i) {
            final item = items[i];
            return Expanded(
              child: Row(
                children: [
                  if (i != 0)
                    Container(
                      width: 1,
                      height: 54,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: theme.dividerColor.withValues(alpha: 0.8),
                    ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(item.icon, size: 20, color: theme.colorScheme.primary),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: theme.hintColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.value,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.hintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _QuickReviewsSection extends StatelessWidget {
  const _QuickReviewsSection({required this.quickRef});

  final DocumentReference<Map<String, Object?>> quickRef;

  static const _questions = <({String key, String label})>[
    (key: 'tasty', label: 'Was it tasty?'),
    (key: 'clean', label: 'Was it clean?'),
    (key: 'value', label: 'Worth the price?'),
    (key: 'revisit', label: 'Would you revisit?'),
  ];

  static const _emojis = <String>['😡', '😕', '😐', '🙂', '😍'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Quick Reviews',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            TextButton(
              onPressed: uid == null
                  ? null
                  : () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Thanks for your feedback!')),
                      );
                    },
              child: const Text('See All'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: StreamBuilder<DocumentSnapshot<Map<String, Object?>>>(
              stream: quickRef.snapshots(),
              builder: (context, snap) {
                final data = snap.data?.data() ?? const <String, Object?>{};
                return Column(
                  children: _questions.map((q) {
                    final selected = (data[q.key] as num?)?.toInt();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              q.label,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Row(
                            children: List.generate(_emojis.length, (i) {
                              final active = selected == i;
                              return InkWell(
                                onTap: uid == null
                                    ? null
                                    : () async {
                                        await quickRef.set(
                                          {
                                            q.key: i,
                                            'uid': uid,
                                            'updatedAt': FieldValue.serverTimestamp(),
                                          },
                                          SetOptions(merge: true),
                                        );
                                      },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? theme.colorScheme.primary
                                            .withValues(alpha: 0.14)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _emojis[i],
                                    style: TextStyle(
                                      fontSize: 18,
                                      height: 1.0,
                                      color: uid == null
                                          ? theme.disabledColor
                                          : null,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
