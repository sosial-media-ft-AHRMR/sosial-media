import 'dart:async';
import 'dart:math' show Point;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../mode_gelap_terang/theme_controller.dart';
import '../theme/qcumber_colors.dart';

/// User-Agent resmi aplikasi Qcumber untuk permintaan tile OpenStreetMap.
const String qcumberOsmUserAgent = 'Qcumber/1.0 (com.example.sosial_media)';
const String qcumberPackageName = 'com.example.sosial_media';
const String osmTileUrlTemplate =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Widget peta OpenStreetMap reusable untuk picker maupun penampil lokasi.
class QcumberOsmMap extends StatefulWidget {
  final MapController mapController;
  final LatLng initialCenter;
  final double initialZoom;
  final LatLng selectedPoint;
  final LatLng? currentUserPoint;
  final bool interactive;
  final bool allowMarkerDrag;
  final bool isDraggingMarker;
  final ValueChanged<LatLng>? onMapTap;
  final ValueChanged<LatLng>? onMarkerDragUpdate;
  final ValueChanged<LatLng>? onMarkerDragEnd;
  final VoidCallback? onMarkerDragStart;
  final VoidCallback? onMapReady;

  const QcumberOsmMap({
    super.key,
    required this.mapController,
    required this.initialCenter,
    this.initialZoom = 14.5,
    required this.selectedPoint,
    this.currentUserPoint,
    this.interactive = true,
    this.allowMarkerDrag = false,
    this.isDraggingMarker = false,
    this.onMapTap,
    this.onMarkerDragStart,
    this.onMarkerDragUpdate,
    this.onMarkerDragEnd,
    this.onMapReady,
  });

  @override
  State<QcumberOsmMap> createState() => _QcumberOsmMapState();
}

class _QcumberOsmMapState extends State<QcumberOsmMap> {
  final StreamController<void> _tileResetController =
      StreamController<void>.broadcast();
  late final NetworkTileProvider _tileProvider = NetworkTileProvider(
    headers: Map<String, String>.from(const {'User-Agent': qcumberOsmUserAgent}),
  );
  bool _isMapReady = false;
  int _tileErrorCount = 0;

  @override
  void dispose() {
    _tileResetController.close();
    super.dispose();
  }

  void _retryTiles() {
    setState(() {
      _tileErrorCount = 0;
    });
    _tileResetController.add(null);
  }

  @override
  Widget build(BuildContext context) {
    final markers = <Marker>[
      if (widget.currentUserPoint != null)
        Marker(
          point: widget.currentUserPoint!,
          width: 22,
          height: 22,
          alignment: Alignment.center,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
        ),
      Marker(
        point: widget.selectedPoint,
        width: 52,
        height: 56,
        alignment: Alignment.topCenter,
        child: _buildSelectedPin(),
      ),
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: widget.mapController,
          options: MapOptions(
            initialCenter: widget.initialCenter,
            initialZoom: widget.initialZoom,
            minZoom: 3,
            maxZoom: 19,
            interactionOptions: InteractionOptions(
              flags: widget.interactive
                  ? InteractiveFlag.all & ~InteractiveFlag.rotate
                  : InteractiveFlag.none,
            ),
            onMapReady: () {
              if (!mounted) return;
              setState(() {
                _isMapReady = true;
              });
              widget.onMapReady?.call();
            },
            onTap: widget.interactive
                ? (_, point) => widget.onMapTap?.call(point)
                : null,
          ),
          children: [
            TileLayer(
              urlTemplate: osmTileUrlTemplate,
              userAgentPackageName: qcumberPackageName,
              tileProvider: _tileProvider,
              reset: _tileResetController.stream,
              evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
              errorTileCallback: (tile, error, stackTrace) {
                if (!mounted) return;
                // Tampilkan banner fallback jika beberapa tile gagal dimuat.
                if (_tileErrorCount < 5) {
                  setState(() {
                    _tileErrorCount++;
                  });
                }
              },
            ),
            MarkerLayer(markers: markers),
            RichAttributionWidget(
              alignment: AttributionAlignment.bottomLeft,
              attributions: [
                TextSourceAttribution(
                  'OpenStreetMap contributors',
                  onTap: () => launchUrl(
                    Uri.parse('https://www.openstreetmap.org/copyright'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
          ],
        ),

        // Loading state awal sebelum map controller siap
        if (!_isMapReady)
          Positioned.fill(
            child: Container(
              color: const Color(0xFFE9F1E4).withValues(alpha: 0.92),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(
                      color: QcumberColors.primaryGreen,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Memuat peta OpenStreetMap...',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: QcumberColors.primaryGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Fallback banner jika tile gagal dimuat (mis. offline / jaringan lambat)
        if (_tileErrorCount >= 2)
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(14),
              color: Colors.white.withValues(alpha: 0.95),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      color: QcumberColors.primaryGreen,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Peta gagal memuat sebagian tile. Periksa koneksi internet.',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: QcumberColors.darkGreen,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _retryTiles,
                      style: TextButton.styleFrom(
                        foregroundColor: QcumberColors.primaryGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text(
                        'Muat Ulang',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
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

  Widget _buildSelectedPin() {
    final pinWidget = AnimatedScale(
      duration: const Duration(milliseconds: 120),
      scale: widget.isDraggingMarker ? 1.18 : 1.0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: QcumberColors.primaryGreen,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.location_on_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          Container(
            width: 3,
            height: 8,
            decoration: BoxDecoration(
              color: QcumberColors.primaryGreen,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );

    if (!widget.allowMarkerDrag) {
      return pinWidget;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => widget.onMarkerDragStart?.call(),
      onPanUpdate: (details) {
        final camera = widget.mapController.camera;
        final currentScreen = camera.latLngToScreenPoint(widget.selectedPoint);
        final nextScreen = Point<double>(
          currentScreen.x + details.delta.dx,
          currentScreen.y + details.delta.dy,
        );
        final nextLatLng = camera.pointToLatLng(nextScreen);
        widget.onMarkerDragUpdate?.call(nextLatLng);
      },
      onPanEnd: (_) => widget.onMarkerDragEnd?.call(widget.selectedPoint),
      child: pinWidget,
    );
  }
}

/// Halaman reusable untuk memilih lokasi melalui OpenStreetMap interaktif.
/// Mengembalikan `Map<String, dynamic>` berisi:
/// `{ 'latitude': double, 'longitude': double, 'location_name': String }`.
class LocationPickerPage extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? initialLocationName;

  const LocationPickerPage({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialLocationName,
  });

  /// Helper statis untuk membuka LocationPickerPage dan menerima hasil pilihan lokasi.
  static Future<Map<String, dynamic>?> pick(
    BuildContext context, {
    double? initialLatitude,
    double? initialLongitude,
    String? initialLocationName,
  }) {
    return Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (context) => LocationPickerPage(
          initialLatitude: initialLatitude,
          initialLongitude: initialLongitude,
          initialLocationName: initialLocationName,
        ),
      ),
    );
  }

  /// Membuka halaman penampil lokasi OpenStreetMap di dalam aplikasi.
  static Future<void> openViewer(
    BuildContext context, {
    double? latitude,
    double? longitude,
    String? locationName,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => LocationViewerPage(
          latitude: latitude,
          longitude: longitude,
          locationName: locationName,
        ),
      ),
    );
  }

  /// Membuka koordinat atau nama lokasi di OpenStreetMap eksternal / browser.
  static Future<bool> openInMaps({
    double? latitude,
    double? longitude,
    String? locationName,
  }) async {
    final Uri uri;
    if (latitude != null && longitude != null) {
      uri = Uri.parse(
        'https://www.openstreetmap.org/?mlat=$latitude&mlon=$longitude#map=16/$latitude/$longitude',
      );
    } else if (locationName != null && locationName.trim().isNotEmpty) {
      uri = Uri.https('www.openstreetmap.org', '/search', {
        'query': locationName.trim(),
      });
    } else {
      return false;
    }

    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return true;
    }
    return launchUrl(uri, mode: LaunchMode.platformDefault);
  }

  /// Membuka aplikasi peta/navigasi perangkat via skema `geo:`,
  /// lalu fallback ke OpenStreetMap di browser jika tidak tersedia.
  static Future<bool> openNavigation({
    required double latitude,
    required double longitude,
    String? locationName,
  }) async {
    final label = (locationName ?? '').trim();
    final geoUri = Uri(
      scheme: 'geo',
      path: '$latitude,$longitude',
      queryParameters: <String, String>{
        'q': label.isNotEmpty
            ? '$latitude,$longitude($label)'
            : '$latitude,$longitude',
      },
    );

    if (await launchUrl(geoUri, mode: LaunchMode.externalApplication)) {
      return true;
    }

    return openInMaps(
      latitude: latitude,
      longitude: longitude,
      locationName: locationName,
    );
  }

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  static const LatLng _defaultLatLng = LatLng(-6.2088, 106.8456);

  final MapController _mapController = MapController();
  late LatLng _selectedLatLng;
  LatLng? _currentUserLatLng;
  double _currentZoom = 14.5;
  String _locationName = '';
  bool _isResolvingAddress = false;
  bool _isGettingCurrentLocation = false;
  bool _isDraggingMarker = false;

  @override
  void initState() {
    super.initState();
    _selectedLatLng = (widget.initialLatitude != null &&
            widget.initialLongitude != null)
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : _defaultLatLng;
    _locationName = widget.initialLocationName ?? '';

    if (_locationName.isEmpty) {
      _resolveAddress(_selectedLatLng);
    }
    _checkInitialPermissionAndPosition();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _checkInitialPermissionAndPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      final permission = await Geolocator.checkPermission();
      final granted = permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
      if (!granted) return;

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (!mounted || lastKnown == null) return;

      setState(() {
        _currentUserLatLng = LatLng(lastKnown.latitude, lastKnown.longitude);
      });
    } catch (_) {
      // Abaikan jika layanan lokasi tidak tersedia pada emulator/perangkat.
    }
  }

  Future<void> _selectPosition(LatLng position, {bool moveCamera = true}) async {
    setState(() {
      _selectedLatLng = position;
    });

    if (moveCamera) {
      _mapController.move(position, _currentZoom);
    }

    await _resolveAddress(position);
  }

  Future<void> _resolveAddress(LatLng position) async {
    setState(() {
      _isResolvingAddress = true;
    });

    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (!mounted) return;

      final resolvedName = placemarks.isNotEmpty
          ? _formatPlacemark(placemarks.first, position)
          : _formatCoordinates(position);

      setState(() {
        _locationName = resolvedName;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locationName = _formatCoordinates(position);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isResolvingAddress = false;
        });
      }
    }
  }

  String _formatPlacemark(Placemark place, LatLng fallbackPosition) {
    final parts = <String>[];
    final candidates = [
      place.locality,
      place.subAdministrativeArea,
      place.administrativeArea,
      place.country,
    ];

    for (final raw in candidates) {
      final value = raw?.trim() ?? '';
      if (value.isNotEmpty && !parts.contains(value)) {
        parts.add(value);
      }
    }

    if (parts.isEmpty) {
      final fallbackParts = [place.name?.trim(), place.street?.trim()];
      for (final value in fallbackParts) {
        if (value != null && value.isNotEmpty && !parts.contains(value)) {
          parts.add(value);
        }
      }
    }

    if (parts.isEmpty) {
      return _formatCoordinates(fallbackPosition);
    }

    return parts.take(3).join(', ');
  }

  String _formatCoordinates(LatLng position) {
    return '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
  }

  Future<void> _useCurrentLocation() async {
    if (_isGettingCurrentLocation) return;

    setState(() {
      _isGettingCurrentLocation = true;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showMessage('Layanan GPS tidak aktif. Silakan aktifkan lokasi Anda.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        _showMessage('Izin lokasi ditolak.');
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        _showMessage(
          'Izin lokasi ditolak permanen. Aktifkan melalui pengaturan aplikasi.',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      final currentLatLng = LatLng(position.latitude, position.longitude);
      setState(() {
        _currentUserLatLng = currentLatLng;
        _selectedLatLng = currentLatLng;
        _currentZoom = 15.5;
      });

      _mapController.move(currentLatLng, _currentZoom);
      await _resolveAddress(currentLatLng);
    } catch (_) {
      _showMessage('Gagal mengambil lokasi saat ini.');
    } finally {
      if (mounted) {
        setState(() {
          _isGettingCurrentLocation = false;
        });
      }
    }
  }

  void _zoomBy(double delta) {
    final nextZoom = (_mapController.camera.zoom + delta).clamp(3.0, 19.0);
    setState(() {
      _currentZoom = nextZoom;
    });
    _mapController.move(_mapController.camera.center, nextZoom);
  }

  void _centerOnSelectedPin() {
    _mapController.move(_selectedLatLng, _currentZoom);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        backgroundColor: QcumberColors.primaryGreen,
      ),
    );
  }

  void _confirmSelection() {
    final finalName = _locationName.trim().isNotEmpty
        ? _locationName.trim()
        : _formatCoordinates(_selectedLatLng);

    Navigator.of(context).pop(<String, dynamic>{
      'latitude': _selectedLatLng.latitude,
      'longitude': _selectedLatLng.longitude,
      'location_name': finalName,
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color fgColor = theme.primaryTextColor;
    final Color subColor = theme.secondaryTextColor;
    final Color cardBg = theme.cardBackgroundColor;
    final Color softBtnBg = theme.softSurfaceColor;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF10140E) : Colors.white,
      body: Container(
        decoration: BoxDecoration(
          gradient: theme.pageGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 12.0,
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: softBtnBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: fgColor,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pilih Lokasi',
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: fgColor,
                            ),
                          ),
                          Text(
                            'Ketuk peta atau geser pin untuk memilih titik',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Peta OpenStreetMap Interaktif
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Stack(
                      children: [
                        QcumberOsmMap(
                          mapController: _mapController,
                          initialCenter: _selectedLatLng,
                          initialZoom: _currentZoom,
                          selectedPoint: _selectedLatLng,
                          currentUserPoint: _currentUserLatLng,
                          allowMarkerDrag: true,
                          isDraggingMarker: _isDraggingMarker,
                          onMapTap: (pos) => _selectPosition(pos),
                          onMarkerDragStart: () {
                            setState(() {
                              _isDraggingMarker = true;
                            });
                          },
                          onMarkerDragUpdate: (pos) {
                            setState(() {
                              _selectedLatLng = pos;
                            });
                          },
                          onMarkerDragEnd: (pos) {
                            setState(() {
                              _isDraggingMarker = false;
                            });
                            _resolveAddress(pos);
                          },
                        ),

                        // Kontrol Zoom & Center Pin di kanan atas
                        Positioned(
                          right: 12,
                          top: 12,
                          child: Column(
                            children: [
                              _MapControlButton(
                                icon: Icons.add_rounded,
                                tooltip: 'Perbesar peta',
                                onTap: () => _zoomBy(1.0),
                              ),
                              const SizedBox(height: 6),
                              _MapControlButton(
                                icon: Icons.remove_rounded,
                                tooltip: 'Perkecil peta',
                                onTap: () => _zoomBy(-1.0),
                              ),
                              const SizedBox(height: 6),
                              _MapControlButton(
                                icon: Icons.center_focus_strong_rounded,
                                tooltip: 'Pusatkan ke pin',
                                onTap: _centerOnSelectedPin,
                              ),
                            ],
                          ),
                        ),

                        // Tombol "Gunakan Lokasi Saat Ini"
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: ElevatedButton.icon(
                            onPressed: _isGettingCurrentLocation
                                ? null
                                : _useCurrentLocation,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: cardBg,
                              foregroundColor: fgColor,
                              elevation: 4,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: _isGettingCurrentLocation
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: fgColor,
                                    ),
                                  )
                                : const Icon(Icons.my_location_rounded, size: 18),
                            label: Text(
                              'Lokasi Saat Ini',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Panel Info Lokasi & Tombol Konfirmasi
              Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16.0),
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: isDark
                      ? Border.all(color: const Color(0xFF32402C))
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          color: fgColor,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _isResolvingAddress
                              ? Row(
                                  children: [
                                    SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: fgColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Mencari nama lokasi...',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13.5,
                                        color: subColor,
                                      ),
                                    ),
                                  ],
                                )
                              : Text(
                                  _locationName.isNotEmpty
                                      ? _locationName
                                      : 'Ketuk peta atau geser pin',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: fgColor,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Koordinat: ${_selectedLatLng.latitude.toStringAsFixed(5)}, '
                      '${_selectedLatLng.longitude.toStringAsFixed(5)}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: subColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed:
                            _isResolvingAddress ? null : _confirmSelection,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: QcumberColors.primaryGreen,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'Pilih Lokasi Ini',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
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

/// Halaman penampil lokasi berbasis OpenStreetMap untuk post feed, detail post,
/// pesan chat, dan riwayat login.
class LocationViewerPage extends StatefulWidget {
  final double? latitude;
  final double? longitude;
  final String? locationName;

  const LocationViewerPage({
    super.key,
    this.latitude,
    this.longitude,
    this.locationName,
  });

  @override
  State<LocationViewerPage> createState() => _LocationViewerPageState();
}

class _LocationViewerPageState extends State<LocationViewerPage> {
  static const LatLng _defaultLatLng = LatLng(-6.2088, 106.8456);

  final MapController _mapController = MapController();
  late LatLng _targetLatLng;
  bool _hasResolvedCoordinate = false;
  bool _isGeocoding = false;
  String? _geocodeError;

  @override
  void initState() {
    super.initState();
    if (widget.latitude != null && widget.longitude != null) {
      _targetLatLng = LatLng(widget.latitude!, widget.longitude!);
      _hasResolvedCoordinate = true;
    } else {
      _targetLatLng = _defaultLatLng;
      _resolveFromLocationName();
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _resolveFromLocationName() async {
    final name = widget.locationName?.trim() ?? '';
    if (name.isEmpty) return;

    setState(() {
      _isGeocoding = true;
      _geocodeError = null;
    });

    try {
      final results = await locationFromAddress(name);
      if (!mounted) return;

      if (results.isNotEmpty) {
        final first = results.first;
        final resolved = LatLng(first.latitude, first.longitude);
        setState(() {
          _targetLatLng = resolved;
          _hasResolvedCoordinate = true;
        });
        _mapController.move(resolved, 13.5);
      } else {
        setState(() {
          _geocodeError = 'Koordinat persis untuk "$name" tidak ditemukan.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _geocodeError =
            'Tidak dapat mencari koordinat "$name" secara offline.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isGeocoding = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final Color fgColor = theme.primaryTextColor;
    final Color subColor = theme.secondaryTextColor;
    final Color cardBg = theme.cardBackgroundColor;
    final Color softBtnBg = theme.softSurfaceColor;

    final displayTitle = (widget.locationName?.trim().isNotEmpty == true)
        ? widget.locationName!.trim()
        : '${_targetLatLng.latitude.toStringAsFixed(5)}, ${_targetLatLng.longitude.toStringAsFixed(5)}';

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF10140E) : Colors.white,
      body: Container(
        decoration: BoxDecoration(
          gradient: theme.pageGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 12.0,
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: softBtnBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: fgColor,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Lokasi Peta',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: fgColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Stack(
                      children: [
                        QcumberOsmMap(
                          mapController: _mapController,
                          initialCenter: _targetLatLng,
                          initialZoom: _hasResolvedCoordinate ? 14.5 : 11.0,
                          selectedPoint: _targetLatLng,
                        ),
                        Positioned(
                          right: 12,
                          top: 12,
                          child: _MapControlButton(
                            icon: Icons.center_focus_strong_rounded,
                            tooltip: 'Pusatkan ke lokasi',
                            onTap: () => _mapController.move(
                              _targetLatLng,
                              _hasResolvedCoordinate ? 14.5 : 11.0,
                            ),
                          ),
                        ),
                        if (_isGeocoding)
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: fgColor,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Mencari titik lokasi...',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: fgColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16.0),
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: isDark
                      ? Border.all(color: const Color(0xFF32402C))
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          color: fgColor,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            displayTitle,
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: fgColor,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _hasResolvedCoordinate
                          ? 'Koordinat: ${_targetLatLng.latitude.toStringAsFixed(5)}, ${_targetLatLng.longitude.toStringAsFixed(5)}'
                          : (_geocodeError ?? 'Menampilkan area perkiraan'),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: subColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final opened = await LocationPickerPage.openInMaps(
                            latitude: _hasResolvedCoordinate
                                ? _targetLatLng.latitude
                                : null,
                            longitude: _hasResolvedCoordinate
                                ? _targetLatLng.longitude
                                : null,
                            locationName: displayTitle,
                          );
                          if (!opened && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Tidak dapat membuka OpenStreetMap eksternal',
                                  style: GoogleFonts.poppins(fontSize: 13),
                                ),
                                backgroundColor: QcumberColors.primaryGreen,
                              ),
                            );
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: fgColor,
                          side: BorderSide(
                            color: isDark
                                ? const Color(0xFF82A86C)
                                : QcumberColors.primaryGreen,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: Text(
                          'Buka di Browser / Peta Eksternal',
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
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

/// Preview peta mini non-interaktif untuk bubble pesan lokasi di chat.
class QcumberMiniOsmPreview extends StatefulWidget {
  final double latitude;
  final double longitude;
  final double height;
  final double borderRadius;

  const QcumberMiniOsmPreview({
    super.key,
    required this.latitude,
    required this.longitude,
    this.height = 144,
    this.borderRadius = 14,
  });

  @override
  State<QcumberMiniOsmPreview> createState() => _QcumberMiniOsmPreviewState();
}

class _QcumberMiniOsmPreviewState extends State<QcumberMiniOsmPreview> {
  late final NetworkTileProvider _tileProvider = NetworkTileProvider(
    headers: Map<String, String>.from(const {'User-Agent': qcumberOsmUserAgent}),
  );
  bool _isMapReady = false;
  int _tileErrorCount = 0;

  @override
  Widget build(BuildContext context) {
    final target = LatLng(widget.latitude, widget.longitude);
    final hasTileFailure = _tileErrorCount >= 2;

    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: IgnorePointer(
          child: Stack(
            children: [
              FlutterMap(
                key: ValueKey('mini_osm_${widget.latitude}_${widget.longitude}'),
                options: MapOptions(
                  initialCenter: target,
                  initialZoom: 15.0,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                  onMapReady: () {
                    if (!mounted) return;
                    setState(() {
                      _isMapReady = true;
                    });
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: osmTileUrlTemplate,
                    userAgentPackageName: qcumberPackageName,
                    tileProvider: _tileProvider,
                    evictErrorTileStrategy:
                        EvictErrorTileStrategy.notVisibleRespectMargin,
                    errorTileCallback: (tile, error, stackTrace) {
                      if (!mounted) return;
                      if (_tileErrorCount < 4) {
                        setState(() {
                          _tileErrorCount++;
                        });
                      }
                    },
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: target,
                        width: 40,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: QcumberColors.primaryGreen,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.28),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.location_on_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            Container(
                              width: 2.5,
                              height: 6,
                              decoration: BoxDecoration(
                                color: QcumberColors.primaryGreen,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              // Badge kecil atribusi OSM agar jelas & ringkas di preview mini
              Positioned(
                left: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.86),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '© OpenStreetMap',
                    style: GoogleFonts.poppins(
                      fontSize: 9,
                      fontWeight: FontWeight.w500,
                      color: QcumberColors.darkGreen,
                    ),
                  ),
                ),
              ),

              // Loading state awal sebelum map siap
              if (!_isMapReady && !hasTileFailure)
                Positioned.fill(
                  child: Container(
                    color: const Color(0xFFE9F1E4).withValues(alpha: 0.9),
                    child: const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: QcumberColors.primaryGreen,
                        ),
                      ),
                    ),
                  ),
                ),

              // Fallback UI jika tile gagal dimuat
              if (hasTileFailure)
                Positioned.fill(
                  child: Container(
                    color: const Color(0xFFE9F1E4),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: QcumberColors.primaryGreen
                                .withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: QcumberColors.primaryGreen,
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Preview peta tidak tersedia',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: QcumberColors.primaryGreen,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          'Ketuk untuk membuka peta',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            color: QcumberColors.sageText,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: theme.cardBackgroundColor,
        elevation: 3,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              color: theme.primaryTextColor,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}
