import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'admin_pick_location_screen.dart';
import '../../models/vendor.dart';

class AdminAddVendorScreen extends StatefulWidget {
  const AdminAddVendorScreen({
    super.key,
    required this.initialLat,
    required this.initialLng,
    this.vendor,
    this.standalone = false,
  });

  final double initialLat;
  final double initialLng;
  final Vendor? vendor;
  final bool standalone;

  @override
  State<AdminAddVendorScreen> createState() => _AdminAddVendorScreenState();
}

class _AdminAddVendorScreenState extends State<AdminAddVendorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _openingHoursController = TextEditingController();

  static const String _cloudinaryCloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
  );
  static const String _cloudinaryUploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
  );

  bool _isActive = true;
  bool _verified = true;
  String _category = 'street_food';

  XFile? _pickedPhoto;

  late final TextEditingController _latController;
  late final TextEditingController _lngController;

  bool _submitting = false;

  bool get _isEditing => widget.vendor != null;

  @override
  void initState() {
    super.initState();
    final v = widget.vendor;
    _latController = TextEditingController(
      text: (v?.lat ?? widget.initialLat).toStringAsFixed(6),
    );
    _lngController = TextEditingController(
      text: (v?.lng ?? widget.initialLng).toStringAsFixed(6),
    );

    if (v != null) {
      _nameController.text = v.name;
      _phoneController.text = v.phone;
      _addressController.text = v.addressText ?? '';
      _openingHoursController.text = v.openingHours ?? '';
      _category = v.category;
      _isActive = v.isActive;
      _verified = v.verified;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _openingHoursController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  static const _categories = <String>[
    'street_food',
    'snacks',
    'tea',
    'meals',
    'dessert',
    'fruits',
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

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final x = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (x == null) return;
    if (!mounted) return;
    setState(() {
      _pickedPhoto = x;
    });
  }

  Future<void> _pickLocationOnMap() async {
    final lat = double.tryParse(_latController.text.trim()) ?? widget.initialLat;
    final lng = double.tryParse(_lngController.text.trim()) ?? widget.initialLng;

    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => AdminPickLocationScreen(
          initialLat: lat,
          initialLng: lng,
        ),
      ),
    );

    if (picked == null) return;
    if (!mounted) return;
    setState(() {
      _latController.text = picked.latitude.toStringAsFixed(6);
      _lngController.text = picked.longitude.toStringAsFixed(6);
    });
  }

  Future<String?> _uploadPhoto({
    required String vendorId,
    required XFile photo,
  }) async {
    if (_cloudinaryCloudName.isEmpty || _cloudinaryUploadPreset.isEmpty) {
      throw Exception(
        'Missing Cloudinary config. Build with --dart-define=CLOUDINARY_CLOUD_NAME=... --dart-define=CLOUDINARY_UPLOAD_PRESET=...'
        ' (admin flavor).',
      );
    }

    final bytes = await photo.readAsBytes();

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudinaryCloudName/image/upload',
    );

    final req = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _cloudinaryUploadPreset
      ..fields['folder'] = 'vendor_photos/$vendorId'
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: photo.name,
        ),
      );

    final resp = await req.send();
    final body = await resp.stream.bytesToString();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
        'Cloudinary upload failed (${resp.statusCode}): $body',
      );
    }

    final urlMatch = RegExp(r'"secure_url"\s*:\s*"([^"]+)"').firstMatch(body);
    final url = urlMatch?.group(1);
    if (url == null || url.isEmpty) {
      throw Exception('Cloudinary upload succeeded but URL not found.');
    }
    return url;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final ok = _formKey.currentState?.validate() ?? false;
    if (!ok) return;

    final lat = double.tryParse(_latController.text.trim());
    final lng = double.tryParse(_lngController.text.trim());
    if (lat == null || lng == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid latitude/longitude')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final vendors = FirebaseFirestore.instance.collection('vendors');
      final doc = _isEditing
          ? vendors.doc(widget.vendor!.id)
          : vendors.doc();

      String? photoUrl = widget.vendor?.photoUrl;
      final picked = _pickedPhoto;
      if (picked != null) {
        photoUrl = await _uploadPhoto(vendorId: doc.id, photo: picked);
      }

      final payload = <String, Object?>{
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'category': _category,
        'lat': lat,
        'lng': lng,
        'location': GeoPoint(lat, lng),
        'geohash': '',
        'addressText': _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        'openingHours': _openingHoursController.text.trim().isEmpty
            ? null
            : _openingHoursController.text.trim(),
        'isActive': _isActive,
        'verified': _verified,
        'photoUrl': photoUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (_isEditing) {
        await doc.set(payload, SetOptions(merge: true));
      } else {
        payload['createdAt'] = FieldValue.serverTimestamp();
        await doc.set(payload);
      }

      if (!_isEditing) {
        _nameController.clear();
        _phoneController.clear();
        _addressController.clear();
        _openingHoursController.clear();
        setState(() {
          _pickedPhoto = null;
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing ? 'Vendor updated successfully' : 'Vendor added successfully',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add vendor: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Vendor Details',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 14),
              Text(
                'Photo',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).dividerColor,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _pickedPhoto == null
                            ? 'No photo selected'
                            : _pickedPhoto!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.tonalIcon(
                    onPressed: _submitting ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Pick'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  prefixIcon: Icon(Icons.storefront),
                ),
                validator: (v) {
                  final s = v?.trim() ?? '';
                  if (s.isEmpty) return 'Enter vendor name';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: _categories
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(_prettyCategory(c)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _category = v);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                minLines: 1,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _openingHoursController,
                decoration: const InputDecoration(
                  labelText: 'Opening Hours',
                  prefixIcon: Icon(Icons.schedule_outlined),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Location',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _submitting ? null : _pickLocationOnMap,
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Pick on map'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _latController,
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Latitude',
                      ),
                      validator: (v) {
                        final x = double.tryParse(v?.trim() ?? '');
                        if (x == null) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _lngController,
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Longitude',
                      ),
                      validator: (v) {
                        final x = double.tryParse(v?.trim() ?? '');
                        if (x == null) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SwitchListTile(
                      value: _isActive,
                      onChanged: (v) => setState(() => _isActive = v),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SwitchListTile(
                      value: _verified,
                      onChanged: (v) => setState(() => _verified = v),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Verified'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_isEditing ? 'Update Vendor' : 'Save Vendor'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!widget.standalone) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Vendor' : 'Add Vendor'),
      ),
      body: content,
    );
  }
}
