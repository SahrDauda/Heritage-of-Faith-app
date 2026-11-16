import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/centre.dart';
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

/// Pure-Flutter interactive street map using OpenStreetMap tiles (zero extra
/// dependencies), pan/zoom controls, location pins, and offline grid fallback.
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

  bool get _allowNetworkTiles =>
      kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    _applyInitialCamera();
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
    if (oldWidget.focusTick != widget.focusTick) {
      setState(_applyInitialCamera);
      return;
    }
    if (widget.recenterOnSelection &&
        oldWidget.selectedCentre?.id != widget.selectedCentre?.id &&
        widget.selectedCentre != null) {
      setState(() {
        _centerLat = widget.selectedCentre!.latitude;
        _centerLon = widget.selectedCentre!.longitude;
      });
    }
  }

  void _changeZoom(int delta) {
    final next = (_zoom + delta).clamp(
      HofLocationMap.minZoom,
      HofLocationMap.maxZoom,
    );
    if (next != _zoom) {
      setState(() => _zoom = next);
    }
  }

  void _recenter() {
    setState(_applyInitialCamera);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final cx = HofLocationMap.lonToWorldX(_centerLon, _zoom) - details.delta.dx;
    final cy = HofLocationMap.latToWorldY(_centerLat, _zoom) - details.delta.dy;
    setState(() {
      _centerLon = HofLocationMap.worldXToLon(cx, _zoom);
      _centerLat = HofLocationMap.worldYToLat(cy, _zoom);
    });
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

          final centerWorldX = HofLocationMap.lonToWorldX(_centerLon, _zoom);
          final centerWorldY = HofLocationMap.latToWorldY(_centerLat, _zoom);
          final topLeftWorldX = centerWorldX - width / 2.0;
          final topLeftWorldY = centerWorldY - height / 2.0;

          final maxTiles = 1 << _zoom;
          final minTx = (topLeftWorldX / HofLocationMap.tileSize).floor();
          final maxTx =
              ((topLeftWorldX + width) / HofLocationMap.tileSize).floor();
          final minTy = (topLeftWorldY / HofLocationMap.tileSize).floor();
          final maxTy =
              ((topLeftWorldY + height) / HofLocationMap.tileSize).floor();

          final tileWidgets = <Widget>[];
          if (_allowNetworkTiles) {
            for (int ty = minTy; ty <= maxTy; ty++) {
              if (ty < 0 || ty >= maxTiles) continue;
              for (int tx = minTx; tx <= maxTx; tx++) {
                final wrappedTx = ((tx % maxTiles) + maxTiles) % maxTiles;
                final left = tx * HofLocationMap.tileSize - topLeftWorldX;
                final top = ty * HofLocationMap.tileSize - topLeftWorldY;
                tileWidgets.add(
                  Positioned(
                    key: ValueKey('osm_tile_${_zoom}_${tx}_$ty'),
                    left: left,
                    top: top,
                    width: HofLocationMap.tileSize,
                    height: HofLocationMap.tileSize,
                    child: Image.network(
                      'https://tile.openstreetmap.org/$_zoom/$wrappedTx/$ty.png',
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

          final markerWidgets = <Widget>[];
          for (final centre in widget.centres) {
            if (centre.latitude == 0 && centre.longitude == 0) continue;
            final mx = HofLocationMap.lonToWorldX(centre.longitude, _zoom) -
                topLeftWorldX;
            final my = HofLocationMap.latToWorldY(centre.latitude, _zoom) -
                topLeftWorldY;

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
                          isNoteworthy
                              ? LucideIcons.landmark
                              : LucideIcons.mapPin,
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

          return Stack(
            children: [
              // Interactive pan/double-tap map canvas beneath pins & controls
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: _onPanUpdate,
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
                    ],
                  ),
                ),
              ),
              ...markerWidgets,

                // Top-left OpenStreetMap attribution pill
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
                      '© OpenStreetMap',
                      style: AppTypography.caption(color: colors.textMuted),
                    ),
                  ),
                ),

                // Top-left full-screen map button when embedded
                if (widget.onExpand != null)
                  Positioned(
                    left: AppSpacing.s8,
                    top: AppSpacing.s8,
                    child: _MapControlButton(
                      icon: LucideIcons.maximize2,
                      tooltip: 'Open full map',
                      colors: colors,
                      onPressed: widget.onExpand!,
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
