import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../theme/app_theme.dart';

class PickedLocationResult {
  final double latitude;
  final double longitude;
  final String? address;

  const PickedLocationResult({
    required this.latitude,
    required this.longitude,
    this.address,
  });
}

class MapLocationPickerScreen extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? initialAddress;

  const MapLocationPickerScreen({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialAddress,
  });

  @override
  State<MapLocationPickerScreen> createState() => _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  late LatLng _pin;
  String? _detectedAddress;
  bool _searching = false;
  bool _locating = false;
  List<Map<String, dynamic>> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _pin = LatLng(
      widget.initialLat ?? 0.5071,
      widget.initialLng ?? 101.4478,
    );
    _detectedAddress = widget.initialAddress;
  }

  @override
  void dispose() {
    _mapController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchAddress() async {
    final q = _searchController.text.trim();
    if (q.length < 3) return;
    setState(() {
      _searching = true;
      _searchResults = [];
    });

    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?format=json&countrycodes=id&limit=5&accept-language=id&q=${Uri.encodeQueryComponent(q)}',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'FoodRescueMobile/1.0'},
      );
      if (res.statusCode == 200) {
        final list = (jsonDecode(res.body) as List).cast<Map<String, dynamic>>();
        if (mounted) setState(() => _searchResults = list);
      }
    } catch (_) {
      // Abaikan gangguan jaringan sementara
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _reverseGeocode(LatLng point) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=${point.latitude}&lon=${point.longitude}&accept-language=id',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'FoodRescueMobile/1.0'},
      );
      if (res.statusCode == 200) {
        final map = jsonDecode(res.body) as Map<String, dynamic>;
        final display = map['display_name']?.toString();
        if (display != null && mounted) {
          setState(() => _detectedAddress = display);
        }
      }
    } catch (_) {
      // Koordinat tetap tersimpan meski reverse geocode gagal
    }
  }

  Future<void> _detectGps() async {
    setState(() => _locating = true);
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Izin lokasi GPS ditolak.')),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      final next = LatLng(pos.latitude, pos.longitude);
      setState(() => _pin = next);
      _mapController.move(next, 16);
      await _reverseGeocode(next);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal deteksi GPS: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pilih Titik Lokasi Peta'),
        actions: [
          IconButton(
            onPressed: _locating ? null : _detectGps,
            tooltip: 'Deteksi GPS Saya',
            icon: _locating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded, color: AppColors.primary),
          ),
        ],
      ),
      body: Column(
        children: [
          // Cari alamat ala Shopee
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _searchAddress(),
                    decoration: const InputDecoration(
                      hintText: 'Cari jalan, pasar, kecamatan, kota...',
                      prefixIcon: Icon(Icons.search_rounded, size: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _searching ? null : _searchAddress,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(_searching ? '...' : 'Cari'),
                ),
              ],
            ),
          ),

          if (_searchResults.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 180),
              margin: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _searchResults.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = _searchResults[index];
                  final name = item['display_name']?.toString() ?? '';
                  return ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.primary,
                      size: 18,
                    ),
                    title: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onTap: () {
                      final lat = double.tryParse(item['lat'].toString());
                      final lon = double.tryParse(item['lon'].toString());
                      if (lat != null && lon != null) {
                        final target = LatLng(lat, lon);
                        setState(() {
                          _pin = target;
                          _detectedAddress = name;
                          _searchResults = [];
                        });
                        _mapController.move(target, 16);
                      }
                    },
                  );
                },
              ),
            ),

          // Peta Interaktif OpenStreetMap
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _pin,
                    initialZoom: 15,
                    onTap: (_, point) {
                      setState(() => _pin = point);
                      _reverseGeocode(point);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'id.foodrescue.foodrescue_mobile',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _pin,
                          width: 46,
                          height: 46,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_pin,
                            size: 46,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  top: 12,
                  left: 14,
                  right: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text(
                      'Ketuk lokasi mana saja di peta untuk memindahkan pin hijau.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Footer Koordinat & Konfirmasi
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Koordinat: ${_pin.latitude.toStringAsFixed(5)}, ${_pin.longitude.toStringAsFixed(5)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                if (_detectedAddress != null && _detectedAddress!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    _detectedAddress!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(
                      context,
                      PickedLocationResult(
                        latitude: double.parse(_pin.latitude.toStringAsFixed(6)),
                        longitude: double.parse(_pin.longitude.toStringAsFixed(6)),
                        address: _detectedAddress,
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                  label: const Text('Gunakan Titik Lokasi Ini'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
