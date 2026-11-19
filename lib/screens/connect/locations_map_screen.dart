import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/centre.dart';
import '../../core/services/maps/hof_directions_service.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/hof_location_map.dart';
import 'centre_detail_screen.dart';
import 'centre_directions_screen.dart';

/// Full-screen interactive in-app map of HOF Faith Factories, House Churches,
/// and Noteworthy Venues with region jump chips and selected venue actions.
class LocationsMapScreen extends StatefulWidget {
  final List<Centre> centres;
  final Centre? initialCentre;
  final List<LatLng> routePoints;
  final RouteOrigin? originPoint;

  const LocationsMapScreen({
    super.key,
    required this.centres,
    this.initialCentre,
    this.routePoints = const [],
    this.originPoint,
  });

  @override
  State<LocationsMapScreen> createState() => _LocationsMapScreenState();
}

class _LocationsMapScreenState extends State<LocationsMapScreen> {
  Centre? _selected;
  late double _cameraLat;
  late double _cameraLon;
  late int _cameraZoom;
  int _focusTick = 0;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialCentre ?? widget.centres.firstOrNull;
    if (_selected != null) {
      _cameraLat = _selected!.latitude;
      _cameraLon = _selected!.longitude;
      _cameraZoom = widget.initialCentre != null ? 15 : 11;
    } else {
      _cameraLat = 6.6257;
      _cameraLon = 3.3537;
      _cameraZoom = 11;
    }
  }

  void _jumpToRegion(MapRegionPreset preset) {
    setState(() {
      _cameraLat = preset.latitude;
      _cameraLon = preset.longitude;
      _cameraZoom = preset.zoom;
      _focusTick++;
    });
  }

  void _selectCentre(Centre centre) {
    setState(() {
      _selected = centre;
      _cameraLat = centre.latitude;
      _cameraLon = centre.longitude;
      _cameraZoom = _cameraZoom < 12 ? 14 : _cameraZoom;
      _focusTick++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final selected = _selected;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'HOF Locations Map',
          style: AppTypography.titleMedium(color: colors.textPrimary),
        ),
        actions: [
          if (selected != null)
            Builder(
              builder: (btnCtx) => IconButton(
                icon: const Icon(LucideIcons.share2),
                tooltip: 'Share Location',
                onPressed: () => AppShare.shareCentre(btnCtx, selected),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxCardHeight =
                (constraints.maxHeight * 0.42).clamp(110.0, 240.0);
            return Column(
              children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s16,
                vertical: AppSpacing.s8,
              ),
              child: Row(
                children: [
                  for (final preset in HofLocationMap.regionPresets) ...[
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.s8),
                      child: ActionChip(
                        backgroundColor: colors.surface,
                        side: BorderSide(color: colors.border),
                        label: Text(
                          preset.label,
                          style: AppTypography.labelSmall(
                            color: colors.brand,
                            weight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => _jumpToRegion(preset),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
                child: HofLocationMap(
                  centres: widget.centres,
                  selectedCentre: selected,
                  initialLatitude: (widget.routePoints.length >= 2 && _focusTick == 0)
                      ? null
                      : _cameraLat,
                  initialLongitude: (widget.routePoints.length >= 2 && _focusTick == 0)
                      ? null
                      : _cameraLon,
                  initialZoom: _cameraZoom,
                  recenterOnSelection: false,
                  focusTick: _focusTick,
                  routePoints: widget.routePoints,
                  originPoint: widget.originPoint,
                  onSelectCentre: _selectCentre,
                ),
              ),
            ),
            if (selected != null)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxCardHeight),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.s16),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: AppRadii.borderMd,
                      border: Border.all(color: colors.border),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  selected.name,
                                  style: AppTypography.titleSmall(
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.s8),
                              Text(
                                selected.shortTypeLabel,
                                style: AppTypography.labelSmall(
                                  color: colors.brand,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${selected.address} • ${selected.locationSubtitle}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyMedium(
                              color: colors.textSecondary,
                            ),
                          ),
                          if (selected.phone.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              selected.phone,
                              style: AppTypography.caption(
                                color: colors.textPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.s12),
                          Wrap(
                            spacing: AppSpacing.s8,
                            runSpacing: AppSpacing.s8,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.brand,
                                  foregroundColor: AppColors.white,
                                  minimumSize: const Size(
                                    120,
                                    AppSpacing.minTouchTarget,
                                  ),
                                ),
                                icon: const Icon(
                                  LucideIcons.navigation,
                                  size: 16,
                                  color: AppColors.white,
                                ),
                                label: Text(
                                  'Directions',
                                  style: AppTypography.labelLarge(
                                    color: AppColors.white,
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          CentreDirectionsScreen(centre: selected),
                                    ),
                                  );
                                },
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: colors.border),
                                  minimumSize: const Size(
                                    100,
                                    AppSpacing.minTouchTarget,
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          CentreDetailScreen(centre: selected),
                                    ),
                                  );
                                },
                                child: Text(
                                  'View Details',
                                  style: AppTypography.labelLarge(
                                    color: colors.brand,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
          },
        ),
      ),
    );
  }
}
