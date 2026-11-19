import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/centre.dart';
import '../../core/services/maps/hof_directions_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class MapRegionPreset {
  final String label;
  final double latitude;
  final double longitude;
  final int zoom;

  const MapRegionPreset({
    required this.label,
    required this.latitude,
    required this.longitude,
    required this.zoom,
  });
}

/// Checks whether native Google Maps SDK credentials are configured for the
/// current platform so we never initialize `GMSMapView` without a valid key.
class HofMapsConfig {
  HofMapsConfig._();

  static const MethodChannel _channel = MethodChannel('com.hofchurch.app/maps');
  static const String compileTimeApiKey =
      String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  @visibleForTesting
  static bool? testUseGoogleMapsOverride;

  static bool? _cachedAvailable;

  static bool? get cachedAvailability =>
      testUseGoogleMapsOverride ?? _cachedAvailable;

  static Future<bool> isGoogleMapsAvailable() async {
    if (testUseGoogleMapsOverride != null) return testUseGoogleMapsOverride!;
    if (_cachedAvailable != null) return _cachedAvailable!;
    if (kIsWeb) {
      _cachedAvailable = _isValidKey(compileTimeApiKey);
      return _cachedAvailable!;
    }
    if (Platform.environment.containsKey('FLUTTER_TEST') ||
        (!Platform.isIOS && !Platform.isAndroid)) {
      _cachedAvailable = false;
      return false;
    }
    try {
      final configured =
          await _channel.invokeMethod<bool>('isGoogleMapsConfigured');
      _cachedAvailable = configured ?? false;
    } catch (_) {
      _cachedAvailable = false;
    }
    return _cachedAvailable!;
  }

  static bool _isValidKey(String raw) {
    final trimmed = raw.trim();
    return trimmed.isNotEmpty &&
        !trimmed.startsWith('YOUR_') &&
        !trimmed.contains('\$(') &&
        !trimmed.contains('\${') &&
        trimmed != 'null';
  }

  @visibleForTesting
  static void resetCache() {
    _cachedAvailable = null;
  }
}

/// Interactive HOF church map backed by native Google Maps (`google_maps_flutter`)
/// when configured, with pinch-to-zoom street/satellite tile fallback when offline
/// or running without a Google Maps API key.
class HofLocationMap extends StatefulWidget {
  static const List<MapRegionPreset> regionPresets = [
    MapRegionPreset(label: 'Lagos', latitude: 6.555, longitude: 3.36, zoom: 11),
    MapRegionPreset(label: 'SW Nigeria', latitude: 7.20, longitude: 3.95, zoom: 7),
    MapRegionPreset(label: 'UK', latitude: 53.8, longitude: -2.7, zoom: 5),
    MapRegionPreset(label: 'Canada', latitude: 43.5885, longitude: -79.6437, zoom: 10),
    MapRegionPreset(label: 'Netherlands', latitude: 51.4763, longitude: 4.3051, zoom: 12),
    MapRegionPreset(label: 'World', latitude: 28.0, longitude: -10.0, zoom: 2),
  ];
  final List<Centre> centres;
  final Centre? selectedCentre;
  final ValueChanged<Centre>? onSelectCentre;
  final VoidCallback? onExpand;
  final double? initialLatitude;
  final double? initialLongitude;
  final int initialZoom;
  final bool showLabels;
  final bool recenterOnSelection;
  final int focusTick;
  final List<LatLng> routePoints;
  final RouteOrigin? originPoint;

  const HofLocationMap({
    super.key,
    required this.centres,
    this.selectedCentre,
    this.onSelectCentre,
    this.onExpand,
    this.initialLatitude,
    this.initialLongitude,
    this.initialZoom = 14,
    this.showLabels = true,
    this.recenterOnSelection = true,
    this.focusTick = 0,
    this.routePoints = const [],
    this.originPoint,
  });

  static const double tileSize = 256.0;
  static const int minZoom = 2;
  static const int maxZoom = 17;

  static double lonToWorldX(double lon, int zoom) {
    final total = (1 << zoom) * tileSize;
    return (lon + 180.0) / 360.0 * total;
  }

  static double latToWorldY(double lat, int zoom) {
    final clamped = lat.clamp(-85.05112878, 85.05112878);
    final latRad = clamped * math.pi / 180.0;
    final mercN = math.log(math.tan(latRad) + 1.0 / math.cos(latRad));
    final total = (1 << zoom) * tileSize;
    return (1.0 - mercN / math.pi) / 2.0 * total;
  }

  static double worldXToLon(double worldX, int zoom) {
    final total = (1 << zoom) * tileSize;
    return ((worldX / total * 360.0 - 180.0) + 540.0) % 360.0 - 180.0;
  }

  static double worldYToLat(double worldY, int zoom) {
    final total = (1 << zoom) * tileSize;
    final clampedY = worldY.clamp(0.0, total);
    final n = math.pi - 2.0 * math.pi * (clampedY / total);
    return 180.0 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
  }

  @override
  State<HofLocationMap> createState() => _HofLocationMapState();
}

class _HofLocationMapState extends State<HofLocationMap> {
  late double _centerLat;
  late double _centerLon;
  late int _zoom;
  bool _isSatellite = true;
  bool _useGoogleMaps = HofMapsConfig.cachedAvailability ?? false;
  GoogleMapController? _googleController;

  // Fallback pinch-zoom & pan tracking
  Offset? _lastFocalPoint;
  int? _scaleStartZoom;

  bool get _allowNetworkTiles =>
      kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    _applyInitialCamera();
    unawaited(_resolveMapEngine());
  }

  Future<void> _resolveMapEngine() async {
    final available = await HofMapsConfig.isGoogleMapsAvailable();
    if (!mounted || available == _useGoogleMaps) return;
    setState(() => _useGoogleMaps = available);
  }

  @override
  void dispose() {
    _googleController?.dispose();
    super.dispose();
  }

  void _applyInitialCamera() {
    _zoom = widget.initialZoom.clamp(
      HofLocationMap.minZoom,
      HofLocationMap.maxZoom,
    );
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _centerLat = widget.initialLatitude!;
      _centerLon = widget.initialLongitude!;
      return;
    }
    if (widget.routePoints.length >= 2) {
      double minLat = widget.routePoints.first.latitude;
      double maxLat = minLat;
      double minLon = widget.routePoints.first.longitude;
      double maxLon = minLon;
      for (final p in widget.routePoints) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLon) minLon = p.longitude;
        if (p.longitude > maxLon) maxLon = p.longitude;
      }
      _centerLat = (minLat + maxLat) / 2.0;
      _centerLon = (minLon + maxLon) / 2.0;
      final span = math.max((maxLat - minLat).abs(), (maxLon - minLon).abs());
      if (span > 0.35) {
        _zoom = 10;
      } else if (span > 0.14) {
        _zoom = 11;
      } else if (span > 0.05) {
        _zoom = 12;
      } else if (span > 0.015) {
        _zoom = 13;
      } else {
        _zoom = 14;
      }
      return;
    }
    final target = widget.selectedCentre ?? widget.centres.firstOrNull;
    if (target != null && (target.latitude != 0 || target.longitude != 0)) {
      _centerLat = target.latitude;
      _centerLon = target.longitude;
    } else {
      // Default to Faith Factory 2 (Lagos HQ)
      _centerLat = 6.6257;
      _centerLon = 3.3537;
    }
  }

  @override
  void didUpdateWidget(covariant HofLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusTick != widget.focusTick ||
        oldWidget.routePoints.length != widget.routePoints.length ||
        oldWidget.originPoint?.latitude != widget.originPoint?.latitude ||
        oldWidget.originPoint?.longitude != widget.originPoint?.longitude) {
      setState(_applyInitialCamera);
      _animateGoogleCamera();
      return;
    }
    if (widget.recenterOnSelection &&
        oldWidget.selectedCentre?.id != widget.selectedCentre?.id &&
        widget.selectedCentre != null) {
      setState(() {
        _centerLat = widget.selectedCentre!.latitude;
        _centerLon = widget.selectedCentre!.longitude;
      });
      _animateGoogleCamera();
    }
  }

  void _animateGoogleCamera() {
    final controller = _googleController;
    if (!_useGoogleMaps || controller == null) return;
    if (widget.routePoints.length >= 2) {
      double minLat = widget.routePoints.first.latitude;
      double maxLat = minLat;
      double minLon = widget.routePoints.first.longitude;
      double maxLon = minLon;
      for (final p in widget.routePoints) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLon) minLon = p.longitude;
        if (p.longitude > maxLon) maxLon = p.longitude;
      }
      if ((maxLat - minLat).abs() < 0.0005) {
        minLat -= 0.0003;
        maxLat += 0.0003;
      }
      if ((maxLon - minLon).abs() < 0.0005) {
        minLon -= 0.0003;
        maxLon += 0.0003;
      }
      unawaited(
        controller.animateCamera(
          CameraUpdate.newLatLngBounds(
            LatLngBounds(
              southwest: LatLng(minLat, minLon),
              northeast: LatLng(maxLat, maxLon),
            ),
            48,
          ),
        ),
      );
      return;
    }
    unawaited(
      controller.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_centerLat, _centerLon),
          _zoom.toDouble(),
        ),
      ),
    );
  }

  void _changeZoom(int delta) {
    final next = (_zoom + delta).clamp(
      HofLocationMap.minZoom,
      HofLocationMap.maxZoom,
    );
    if (next != _zoom) {
      setState(() => _zoom = next);
      if (_useGoogleMaps && _googleController != null) {
        unawaited(
          _googleController!.animateCamera(
            delta > 0 ? CameraUpdate.zoomIn() : CameraUpdate.zoomOut(),
          ),
        );
      }
    }
  }

  void _recenter() {
    setState(_applyInitialCamera);
    _animateGoogleCamera();
  }

  void _onScaleStart(ScaleStartDetails details) {
    _lastFocalPoint = details.focalPoint;
    _scaleStartZoom = _zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final delta = details.focalPoint - (_lastFocalPoint ?? details.focalPoint);
    _lastFocalPoint = details.focalPoint;

    int nextZoom = _zoom;
    if ((details.scale - 1.0).abs() > 0.04 && _scaleStartZoom != null) {
      final scaleSteps = (math.log(details.scale) / math.ln2).round();
      nextZoom = (_scaleStartZoom! + scaleSteps).clamp(
        HofLocationMap.minZoom,
        HofLocationMap.maxZoom,
      );
    }

    final cx = HofLocationMap.lonToWorldX(_centerLon, nextZoom) - delta.dx;
    final cy = HofLocationMap.latToWorldY(_centerLat, nextZoom) - delta.dy;
    setState(() {
      _zoom = nextZoom;
      _centerLon = HofLocationMap.worldXToLon(cx, nextZoom);
      _centerLat = HofLocationMap.worldYToLat(cy, nextZoom);
    });
  }

  Set<Marker> _buildGoogleMarkers() {
    final markers = <Marker>{};
    if (widget.originPoint != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('route_origin'),
          position: LatLng(
            widget.originPoint!.latitude,
            widget.originPoint!.longitude,
          ),
          zIndexInt: 3,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
          infoWindow: InfoWindow(
            title: 'Start: ${widget.originPoint!.label}',
          ),
        ),
      );
    }
    for (final centre in widget.centres) {
      if (centre.latitude == 0 && centre.longitude == 0) continue;
      final isSelected = widget.selectedCentre?.id == centre.id;
      final isNoteworthy = centre.type == CentreType.noteworthyPlace;
      final hue = isSelected
          ? BitmapDescriptor.hueAzure
          : (isNoteworthy
              ? BitmapDescriptor.hueOrange
              : BitmapDescriptor.hueBlue);

      markers.add(
        Marker(
          markerId: MarkerId(centre.id),
          position: LatLng(centre.latitude, centre.longitude),
          zIndexInt: isSelected ? 2 : 1,
          icon: BitmapDescriptor.defaultMarkerWithHue(hue),
          infoWindow: InfoWindow(
            title: centre.name,
            snippet: centre.locationSubtitle,
            onTap: () => widget.onSelectCentre?.call(centre),
          ),
          onTap: () => widget.onSelectCentre?.call(centre),
        ),
      );
    }
    return markers;
  }

  Set<Polyline> _buildGooglePolylines(HOFColors colors) {
    if (widget.routePoints.length < 2) return const <Polyline>{};
    return {
      Polyline(
        polylineId: const PolylineId('hof_route'),
        points: widget.routePoints,
        color: colors.brand,
        width: 5,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
      ),
    };
  }

  Widget _buildGoogleMapLayer(BuildContext context, HOFColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: LatLng(_centerLat, _centerLon),
        zoom: _zoom.toDouble(),
      ),
      mapType: _isSatellite ? MapType.hybrid : MapType.normal,
      colorScheme: isDark ? MapColorScheme.dark : MapColorScheme.light,
      compassEnabled: true,
      buildingsEnabled: true,
      rotateGesturesEnabled: true,
      scrollGesturesEnabled: true,
      zoomGesturesEnabled: true,
      tiltGesturesEnabled: true,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      myLocationButtonEnabled: false,
      markers: _buildGoogleMarkers(),
      polylines: _buildGooglePolylines(colors),
      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
      onMapCreated: (controller) {
        _googleController = controller;
        if (widget.routePoints.length >= 2) {
          Future<void>.delayed(const Duration(milliseconds: 120), () {
            if (mounted) _animateGoogleCamera();
          });
        }
      },
      onCameraMove: (pos) {
        _centerLat = pos.target.latitude;
        _centerLon = pos.target.longitude;
        _zoom = pos.zoom.round().clamp(
          HofLocationMap.minZoom,
          HofLocationMap.maxZoom,
        );
      },
    );
  }

  Widget _buildFallbackTileLayer(
    HOFColors colors,
    double width,
    double height,
  ) {
    final centerWorldX = HofLocationMap.lonToWorldX(_centerLon, _zoom);
    final centerWorldY = HofLocationMap.latToWorldY(_centerLat, _zoom);
    final topLeftWorldX = centerWorldX - width / 2.0;
    final topLeftWorldY = centerWorldY - height / 2.0;

    final maxTiles = 1 << _zoom;
    final minTx = (topLeftWorldX / HofLocationMap.tileSize).floor();
    final maxTx = ((topLeftWorldX + width) / HofLocationMap.tileSize).floor();
    final minTy = (topLeftWorldY / HofLocationMap.tileSize).floor();
    final maxTy = ((topLeftWorldY + height) / HofLocationMap.tileSize).floor();

    final tileWidgets = <Widget>[];
    if (_allowNetworkTiles) {
      final layerTemplates = _isSatellite
          ? const [
              (
                prefix: 'sat',
                url:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile',
              ),
              (
                prefix: 'sat_roads',
                url:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile',
              ),
              (
                prefix: 'sat_places',
                url:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile',
              ),
            ]
          : const [
              (
                prefix: 'esri_streets',
                url:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile',
              ),
            ];

      for (final layer in layerTemplates) {
        for (int ty = minTy; ty <= maxTy; ty++) {
          if (ty < 0 || ty >= maxTiles) continue;
          for (int tx = minTx; tx <= maxTx; tx++) {
            final wrappedTx = ((tx % maxTiles) + maxTiles) % maxTiles;
            final left = tx * HofLocationMap.tileSize - topLeftWorldX;
            final top = ty * HofLocationMap.tileSize - topLeftWorldY;
            final tileUrl = '${layer.url}/$_zoom/$ty/$wrappedTx';
            tileWidgets.add(
              Positioned(
                key: ValueKey('map_tile_${layer.prefix}_${_zoom}_${tx}_$ty'),
                left: left,
                top: top,
                width: HofLocationMap.tileSize,
                height: HofLocationMap.tileSize,
                child: Image.network(
                  tileUrl,
                  headers: const {
                    'User-Agent': 'HOFChurchApp/1.0 (https://hofng.org)',
                  },
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            );
          }
        }
      }
    }

    final markerWidgets = <Widget>[];
    for (final centre in widget.centres) {
      if (centre.latitude == 0 && centre.longitude == 0) continue;
      final mx =
          HofLocationMap.lonToWorldX(centre.longitude, _zoom) - topLeftWorldX;
      final my =
          HofLocationMap.latToWorldY(centre.latitude, _zoom) - topLeftWorldY;

      if (mx < -48 || mx > width + 48 || my < -48 || my > height + 48) {
        continue;
      }

      final isSelected = widget.selectedCentre?.id == centre.id;
      final isNoteworthy = centre.type == CentreType.noteworthyPlace;
      final pinBg = isSelected
          ? colors.brand
          : (isNoteworthy ? colors.accentFill : colors.surface);
      final pinFg = isSelected
          ? AppColors.white
          : (isNoteworthy ? colors.accentDarkText : colors.brand);

      markerWidgets.add(
        Positioned(
          left: mx - 24,
          top: my - 24,
          width: 48,
          height: 48,
          child: Tooltip(
            message: centre.name,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onSelectCentre?.call(centre),
              child: Center(
                child: Container(
                  width: isSelected ? 34 : 28,
                  height: isSelected ? 34 : 28,
                  decoration: BoxDecoration(
                    color: pinBg,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? AppColors.white : colors.brand,
                      width: isSelected ? 2 : 1.5,
                    ),
                  ),
                  child: Icon(
                    isNoteworthy ? LucideIcons.landmark : LucideIcons.mapPin,
                    size: isSelected ? 16 : 14,
                    color: pinFg,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      if (widget.showLabels && (isSelected || widget.centres.length == 1)) {
        markerWidgets.add(
          Positioned(
            left: (mx - 90).clamp(8.0, math.max(8.0, width - 188.0)),
            top: math.max(8.0, my + 20),
            width: math.min(180.0, width - 16.0),
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: AppRadii.borderSm,
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    centre.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption(
                      color: colors.textPrimary,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    if (widget.originPoint != null) {
      final ox = HofLocationMap.lonToWorldX(widget.originPoint!.longitude, _zoom) -
          topLeftWorldX;
      final oy = HofLocationMap.latToWorldY(widget.originPoint!.latitude, _zoom) -
          topLeftWorldY;
      if (ox >= -48 && ox <= width + 48 && oy >= -48 && oy <= height + 48) {
        markerWidgets.add(
          Positioned(
            left: ox - 20,
            top: oy - 20,
            width: 40,
            height: 40,
            child: Tooltip(
              message: 'Start: ${widget.originPoint!.label}',
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: colors.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.white, width: 2),
                  ),
                  child: const Icon(
                    LucideIcons.navigation,
                    size: 12,
                    color: AppColors.white,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onDoubleTap: () => _changeZoom(1),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MapGridPainter(
                      lineColor: colors.border.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                ...tileWidgets,
                if (widget.routePoints.length >= 2)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _RoutePolylinePainter(
                          points: widget.routePoints,
                          zoom: _zoom,
                          topLeftWorldX: topLeftWorldX,
                          topLeftWorldY: topLeftWorldY,
                          routeColor: colors.brand,
                          outlineColor: colors.surface,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        ...markerWidgets,
        Positioned(
          left: AppSpacing.s8,
          bottom: AppSpacing.s8,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: 0.92),
              borderRadius: AppRadii.borderSm,
              border: Border.all(color: colors.border),
            ),
            child: Text(
              _isSatellite ? '© Esri Satellite' : '© Esri Maps',
              style: AppTypography.caption(color: colors.textMuted),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 320.0;
          final height = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : 220.0;

          return Stack(
            children: [
              Positioned.fill(
                child: _useGoogleMaps
                    ? _buildGoogleMapLayer(context, colors)
                    : _buildFallbackTileLayer(colors, width, height),
              ),

              // Top-left full-screen button & Satellite/Map view switcher
              // Bounded right: 62 so it wraps cleanly on 320px/1.3x screens
              // instead of overlapping the right zoom controls.
              Positioned(
                left: AppSpacing.s8,
                right: 62,
                top: AppSpacing.s8,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (widget.onExpand != null)
                      _MapControlButton(
                        icon: LucideIcons.maximize2,
                        tooltip: 'Open full map',
                        colors: colors,
                        onPressed: widget.onExpand!,
                      ),
                    _MapTypeToggle(
                      isSatellite: _isSatellite,
                      colors: colors,
                      onChanged: (sat) => setState(() => _isSatellite = sat),
                    ),
                  ],
                ),
              ),

              // Right vertical map control stack (min 48x48dp hit targets)
              Positioned(
                right: AppSpacing.s8,
                top: AppSpacing.s8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MapControlButton(
                      icon: LucideIcons.plus,
                      tooltip: 'Zoom in',
                      colors: colors,
                      onPressed: () => _changeZoom(1),
                    ),
                    const SizedBox(height: 6),
                    _MapControlButton(
                      icon: LucideIcons.minus,
                      tooltip: 'Zoom out',
                      colors: colors,
                      onPressed: () => _changeZoom(-1),
                    ),
                    const SizedBox(height: 6),
                    _MapControlButton(
                      icon: LucideIcons.locateFixed,
                      tooltip: 'Recenter map',
                      colors: colors,
                      onPressed: _recenter,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MapTypeToggle extends StatelessWidget {
  final bool isSatellite;
  final HOFColors colors;
  final ValueChanged<bool> onChanged;

  const _MapTypeToggle({
    required this.isSatellite,
    required this.colors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Container(
        height: AppSpacing.minTouchTarget,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadii.borderSm,
          border: Border.all(color: colors.border),
        ),
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSegment(
              label: 'Satellite',
              selected: isSatellite,
              onTap: () => onChanged(true),
            ),
            _buildSegment(
              label: 'Map',
              selected: !isSatellite,
              onTap: () => onChanged(false),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegment({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? colors.brandDark : Colors.transparent,
      borderRadius: AppRadii.borderSm,
      child: InkWell(
        borderRadius: AppRadii.borderSm,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minWidth: 44,
            minHeight: AppSpacing.minTouchTarget - 8,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelSmall(
              color: selected ? AppColors.white : colors.textSecondary,
              weight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final HOFColors colors;
  final VoidCallback onPressed;

  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.colors,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderSm,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: AppSpacing.minTouchTarget,
            height: AppSpacing.minTouchTarget,
            child: Icon(icon, size: 18, color: colors.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  final Color lineColor;
  const _MapGridPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.7;
    const step = 36.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MapGridPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}

class _RoutePolylinePainter extends CustomPainter {
  final List<LatLng> points;
  final int zoom;
  final double topLeftWorldX;
  final double topLeftWorldY;
  final Color routeColor;
  final Color outlineColor;

  const _RoutePolylinePainter({
    required this.points,
    required this.zoom,
    required this.topLeftWorldX,
    required this.topLeftWorldY,
    required this.routeColor,
    required this.outlineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path();
    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      final dx = HofLocationMap.lonToWorldX(p.longitude, zoom) - topLeftWorldX;
      final dy = HofLocationMap.latToWorldY(p.latitude, zoom) - topLeftWorldY;
      if (i == 0) {
        path.moveTo(dx, dy);
      } else {
        path.lineTo(dx, dy);
      }
    }

    final borderPaint = Paint()
      ..color = outlineColor.withValues(alpha: 0.9)
      ..strokeWidth = 7.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final routePaint = Paint()
      ..color = routeColor
      ..strokeWidth = 4.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, borderPaint);
    canvas.drawPath(path, routePaint);
  }

  @override
  bool shouldRepaint(covariant _RoutePolylinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.zoom != zoom ||
      oldDelegate.topLeftWorldX != topLeftWorldX ||
      oldDelegate.topLeftWorldY != topLeftWorldY ||
      oldDelegate.routeColor != routeColor;
}
