import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/centre.dart';
import '../../core/services/maps/hof_directions_service.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/hof_location_map.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import 'locations_map_screen.dart';

/// Dedicated in-app directions screen allowing users to preview routes from their
/// live GPS location or any starting landmark, read step-by-step turns, or launch
/// turn-by-turn navigation in Google Maps / Apple Maps.
class CentreDirectionsScreen extends StatefulWidget {
  final Centre centre;
  final HofDirectionsService? directionsService;

  const CentreDirectionsScreen({
    super.key,
    required this.centre,
    this.directionsService,
  });

  @override
  State<CentreDirectionsScreen> createState() => _CentreDirectionsScreenState();
}

class _CentreDirectionsScreenState extends State<CentreDirectionsScreen> {
  late final HofDirectionsService _directionsService;
  final TextEditingController _originController = TextEditingController();

  RouteTravelMode _mode = RouteTravelMode.driving;
  RouteOrigin? _origin;
  List<RouteOrigin> _originMatches = const [];
  HofRouteResult? _route;
  String? _statusMessage;
  bool _isLocating = false;
  bool _isGeocoding = false;
  bool _isRouting = false;
  int _mapFocusTick = 0;

  @override
  void initState() {
    super.initState();
    _directionsService = widget.directionsService ?? HofDirectionsService();
  }

  @override
  void dispose() {
    _originController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _isLocating = true;
      _statusMessage = null;
      _originMatches = const [];
    });
    try {
      final origin = await _directionsService.getCurrentDeviceOrigin();
      if (!mounted) return;
      _originController.text = origin.label;
      setState(() {
        _origin = origin;
        _isLocating = false;
      });
      await _calculateRouteFor(origin);
    } on DirectionsException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        _statusMessage = e.message;
      });
      if (e.needsSettings) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.message,
              style: AppTypography.bodyMedium(color: AppColors.white),
            ),
            action: SnackBarAction(
              label: 'Settings',
              textColor: AppColors.white,
              onPressed: _directionsService.openLocationSettings,
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        _statusMessage =
            'Could not read your GPS position. Enter a nearby area below.';
      });
    }
  }

  Future<void> _searchOrigin([String? overrideQuery]) async {
    final query = (overrideQuery ?? _originController.text).trim();
    if (query.isEmpty) return;
    if (overrideQuery != null) {
      _originController.text = query;
    }
    FocusScope.of(context).unfocus();

    setState(() {
      _isGeocoding = true;
      _statusMessage = null;
    });

    try {
      final matches = await _directionsService.geocodeOriginQuery(
        query,
        nearCentre: widget.centre,
      );
      if (!mounted) return;
      if (matches.isEmpty) {
        setState(() {
          _isGeocoding = false;
          _originMatches = const [];
          _statusMessage =
              'Could not find "$query". Try adding a city name (for example "Oshodi, Lagos") or open Google Maps below.';
        });
        return;
      }
      setState(() {
        _isGeocoding = false;
        _originMatches = matches;
        _origin = matches.first;
      });
      await _calculateRouteFor(matches.first);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isGeocoding = false;
        _statusMessage =
            'Starting area search is unavailable offline. You can still launch navigation below.';
      });
    }
  }

  Future<void> _selectOriginCandidate(RouteOrigin candidate) async {
    setState(() {
      _origin = candidate;
      _originController.text = candidate.label;
    });
    await _calculateRouteFor(candidate);
  }

  Future<void> _calculateRouteFor(RouteOrigin origin) async {
    setState(() {
      _isRouting = true;
      _statusMessage = null;
    });
    try {
      final route = await _directionsService.fetchRoute(
        origin: origin,
        destination: widget.centre,
        mode: _mode,
      );
      if (!mounted) return;
      setState(() {
        _route = route;
        _isRouting = false;
        _mapFocusTick++;
      });
    } catch (e) {
      if (!mounted) return;
      final straightLineMeters = HofDirectionsService.haversineDistanceMeters(
        origin.latitude,
        origin.longitude,
        widget.centre.latitude,
        widget.centre.longitude,
      );
      setState(() {
        _route = null;
        _isRouting = false;
        _mapFocusTick++;
        _statusMessage =
            'Straight-line distance from ${origin.label}: '
            '${HofDirectionsService.formatDistance(straightLineMeters)}. '
            'Street-by-street route needs an active internet connection.';
      });
    }
  }

  void _setTravelMode(RouteTravelMode nextMode) {
    if (_mode == nextMode) return;
    setState(() => _mode = nextMode);
    if (_origin != null) {
      _calculateRouteFor(_origin!);
    }
  }

  void _launchExternalGoogleMaps() {
    final url = widget.centre.googleMapsDirectionsFrom(
      originLat: _origin?.latitude,
      originLon: _origin?.longitude,
      travelMode: _mode.name,
    );
    ExternalLinkSheet.show(
      context,
      url: url,
      destinationName: 'Google Maps Directions',
    );
  }

  void _launchExternalAppleMaps() {
    final url = widget.centre.appleMapsDirectionsUrl(
      originLat: _origin?.latitude,
      originLon: _origin?.longitude,
      travelMode: _mode.name,
    );
    ExternalLinkSheet.show(
      context,
      url: url,
      destinationName: 'Apple Maps Directions',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final showAppleMaps = !kIsWeb && Platform.isIOS;
    final suggestions = HofDirectionsService.suggestedOriginQueries(
      widget.centre,
    );

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'Directions',
          style: AppTypography.titleMedium(color: colors.textPrimary),
        ),
        actions: [
          Builder(
            builder: (btnCtx) => IconButton(
              icon: const Icon(LucideIcons.share2),
              tooltip: 'Share Centre',
              onPressed: () => AppShare.shareCentre(btnCtx, widget.centre),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Destination Summary Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DESTINATION',
                    style: AppTypography.labelSmall(
                      color: colors.brand,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.centre.name,
                    style: AppTypography.titleMedium(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${widget.centre.address} • ${widget.centre.locationSubtitle}',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s12),

            // Starting Point & Travel Mode Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'STARTING POINT',
                    style: AppTypography.labelSmall(
                      color: colors.brand,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _originController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _searchOrigin(),
                          decoration: InputDecoration(
                            hintText: 'Area, bus stop, or address...',
                            prefixIcon: Icon(
                              LucideIcons.search,
                              size: 18,
                              color: colors.textMuted,
                            ),
                            filled: true,
                            fillColor: colors.surfaceAlt,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s12,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: AppRadii.borderMd,
                              borderSide: BorderSide(color: colors.border),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.brand,
                          foregroundColor: AppColors.white,
                          minimumSize: const Size(
                            56,
                            AppSpacing.minTouchTarget,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s12,
                          ),
                        ),
                        onPressed: _isGeocoding ? null : () => _searchOrigin(),
                        child: _isGeocoding
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : Text(
                                'Route',
                                style: AppTypography.labelLarge(
                                  color: AppColors.white,
                                ),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: colors.border),
                        minimumSize: const Size(
                          double.infinity,
                          AppSpacing.minTouchTarget,
                        ),
                      ),
                      icon: _isLocating
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.brand,
                              ),
                            )
                          : Icon(
                              LucideIcons.locateFixed,
                              size: 16,
                              color: colors.brand,
                            ),
                      label: Text(
                        _isLocating
                            ? 'Getting Your Location...'
                            : 'Use My Current Location',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge(color: colors.brand),
                      ),
                      onPressed: _isLocating ? null : _useCurrentLocation,
                    ),
                  ),
                  if (_originMatches.length > 1) ...[
                    const SizedBox(height: AppSpacing.s8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final match in _originMatches)
                            Padding(
                              padding: const EdgeInsets.only(right: AppSpacing.s8),
                              child: ChoiceChip(
                                label: Text(
                                  match.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                selected: _origin?.label == match.label,
                                selectedColor: colors.brandTint,
                                onSelected: (_) => _selectOriginCandidate(match),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    'POPULAR STARTING AREAS',
                    style: AppTypography.caption(
                      color: colors.textMuted,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final label in suggestions)
                          Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.s8),
                            child: ActionChip(
                              backgroundColor: colors.surfaceAlt,
                              side: BorderSide(color: colors.border),
                              label: Text(
                                label,
                                style: AppTypography.labelSmall(
                                  color: colors.brand,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              onPressed: () => _searchOrigin(label),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildModeChip(
                          mode: RouteTravelMode.driving,
                          label: 'Drive',
                          icon: LucideIcons.car,
                          colors: colors,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: _buildModeChip(
                          mode: RouteTravelMode.walking,
                          label: 'Walk',
                          icon: LucideIcons.footprints,
                          colors: colors,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s16),

            // Interactive Route Map
            if (widget.centre.latitude != 0 || widget.centre.longitude != 0)
              SizedBox(
                height: 240,
                width: double.infinity,
                child: HofLocationMap(
                  centres: [widget.centre],
                  selectedCentre: widget.centre,
                  originPoint: _origin,
                  routePoints: _route?.polylinePoints ?? const [],
                  focusTick: _mapFocusTick,
                  initialZoom: 14,
                  onExpand: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => LocationsMapScreen(
                          centres: [widget.centre],
                          initialCentre: widget.centre,
                          routePoints: _route?.polylinePoints ?? const [],
                          originPoint: _origin,
                        ),
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: AppSpacing.s16),

            // Route Summary & Step-by-Step Instructions
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ROUTE & TURN-BY-TURN GUIDE',
                    style: AppTypography.labelSmall(
                      color: colors.brand,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  if (_isRouting)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.brand,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s12),
                          Expanded(
                            child: Text(
                              'Calculating route...',
                              style: AppTypography.bodyMedium(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_route != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.s12),
                      decoration: BoxDecoration(
                        color: colors.brandTint,
                        borderRadius: AppRadii.borderSm,
                      ),
                      child: Wrap(
                        spacing: AppSpacing.s12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _route!.formattedDuration,
                            style: AppTypography.titleMedium(
                              color: colors.brand,
                            ),
                          ),
                          Text(
                            '(${_route!.formattedDistance})',
                            style: AppTypography.bodyMedium(
                              color: colors.textPrimary,
                              weight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'from ${_route!.origin.label}',
                            style: AppTypography.caption(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    for (int i = 0; i < _route!.steps.length; i++) ...[
                      _buildStepRow(i + 1, _route!.steps[i], colors),
                      if (i < _route!.steps.length - 1)
                        Divider(color: colors.border, height: 14),
                    ],
                  ] else if (_statusMessage != null)
                    Text(
                      _statusMessage!,
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    )
                  else
                    Text(
                      'Tap "Use My Current Location" or pick a starting area above to see distance, travel time, and turn-by-turn street steps right here.',
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                ],
              ),
            ),

            if (widget.centre.directionsNote.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.s16),
                decoration: BoxDecoration(
                  color: colors.surfaceAlt,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LANDMARK DIRECTIONS',
                      style: AppTypography.labelSmall(
                        color: colors.brand,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.centre.directionsNote,
                      style: AppTypography.bodyMedium(color: colors.textPrimary),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.s16),

            // External Turn-by-Turn GPS Handoff
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.brand,
                  foregroundColor: AppColors.white,
                  minimumSize: const Size(
                    double.infinity,
                    AppSpacing.minTouchTarget,
                  ),
                ),
                icon: const Icon(
                  LucideIcons.navigation,
                  size: 18,
                  color: AppColors.white,
                ),
                label: Text(
                  'Start Navigation in Google Maps',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLarge(color: AppColors.white),
                ),
                onPressed: _launchExternalGoogleMaps,
              ),
            ),
            if (showAppleMaps) ...[
              const SizedBox(height: AppSpacing.s8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colors.border),
                    minimumSize: const Size(
                      double.infinity,
                      AppSpacing.minTouchTarget,
                    ),
                  ),
                  icon: Icon(LucideIcons.map, size: 18, color: colors.brand),
                  label: Text(
                    'Open in Apple Maps',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLarge(color: colors.brand),
                  ),
                  onPressed: _launchExternalAppleMaps,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildModeChip({
    required RouteTravelMode mode,
    required String label,
    required IconData icon,
    required HOFColors colors,
  }) {
    final selected = _mode == mode;
    return Material(
      color: selected ? colors.brandTint : colors.surfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderSm,
        side: BorderSide(color: selected ? colors.brand : colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _setTravelMode(mode),
        child: Container(
          height: AppSpacing.minTouchTarget,
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? colors.brand : colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.labelLarge(
                  color: selected ? colors.brand : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepRow(int index, RouteStep step, HOFColors colors) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            shape: BoxShape.circle,
            border: Border.all(color: colors.border),
          ),
          child: Text(
            '$index',
            style: AppTypography.caption(
              color: colors.brand,
              weight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                step.instruction,
                style: AppTypography.bodyMedium(color: colors.textPrimary),
              ),
              if (step.distanceMeters > 0) ...[
                const SizedBox(height: 2),
                Text(
                  step.formattedDistance,
                  style: AppTypography.caption(color: colors.textMuted),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
