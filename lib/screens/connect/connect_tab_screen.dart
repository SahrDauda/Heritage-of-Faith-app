import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/external_links.dart';
import '../../core/models/centre.dart';
import '../../core/models/event.dart';
import '../../core/services/repositories/centres_repository.dart';
import '../../core/services/repositories/events_repository.dart';
import '../../core/services/repositories/mock/mock_repositories.dart';
import '../../core/services/repositories/testimony_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/phone_dialer.dart';
import '../../widgets/common/hof_location_map.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import '../../widgets/dialogs/help_lines_sheet.dart';
import 'centre_detail_screen.dart';
import 'centre_directions_screen.dart';
import 'event_detail_screen.dart';
import 'locations_map_screen.dart';
import 'testimony_form_screen.dart';

enum ConnectSegment {
  centres,
  events,
  testimonies,
}

class ConnectTabScreen extends StatefulWidget {
  final CentresRepository centresRepository;
  final EventsRepository eventsRepository;
  final TestimonyRepository testimonyRepository;

  ConnectTabScreen({
    super.key,
    CentresRepository? centresRepository,
    EventsRepository? eventsRepository,
    TestimonyRepository? testimonyRepository,
  })  : centresRepository = centresRepository ?? MockCentresRepository(),
        eventsRepository = eventsRepository ?? MockEventsRepository(),
        testimonyRepository = testimonyRepository ?? MockTestimonyRepository();

  @override
  State<ConnectTabScreen> createState() => _ConnectTabScreenState();
}

class _ConnectTabScreenState extends State<ConnectTabScreen> {
  ConnectSegment _selectedSegment = ConnectSegment.centres;
  final TextEditingController _searchController = TextEditingController();

  List<Centre> _allCentres = [];
  List<Centre> _filteredCentres = [];
  List<Event> _events = [];
  Event? _campMeetingEvent;

  CentreType? _selectedTypeFilter;
  bool _isLoading = true;
  bool _showCentresMap = false;
  Centre? _selectedMapCentre;
  double _mapLat = 6.555;
  double _mapLon = 3.36;
  int _mapZoom = 11;
  int _mapFocusTick = 0;

  @override
  void initState() {
    super.initState();
    _loadConnectData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadConnectData() async {
    try {
      final centres = await widget.centresRepository.getCentres();
      final events = await widget.eventsRepository.getEvents();
      final hcm = await widget.eventsRepository.getCampMeetingEvent();

      if (mounted) {
        setState(() {
          _allCentres = centres;
          _filteredCentres = centres;
          _selectedMapCentre = centres.firstOrNull;
          _events = events;
          _campMeetingEvent = hcm;
          _isLoading = false;
        });
        _applyCentreFilters();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _applyCentreFilters() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      _filteredCentres = _allCentres.where((c) {
        final matchesQuery = c.matchesSearch(query);

        final matchesType =
            _selectedTypeFilter == null || c.type == _selectedTypeFilter;

        return matchesQuery && matchesType;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadConnectData,
          color: colors.brand,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Header title
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.s16,
                    AppSpacing.s16,
                    AppSpacing.s16,
                    AppSpacing.s8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Connect',
                        style: AppTypography.titleLarge(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Faith Factories, Events & Testimonies',
                        style: AppTypography.bodyMedium(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Segmented Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: AppSpacing.s8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.surfaceAlt,
                      borderRadius: AppRadii.borderMd,
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        _buildSegmentButton('Centres', ConnectSegment.centres, colors),
                        _buildSegmentButton('Events', ConnectSegment.events, colors),
                        _buildSegmentButton('Testimonies', ConnectSegment.testimonies, colors),
                      ],
                    ),
                  ),
                ),
              ),

              // Dynamic Segment Content: Shimmer if Loading
              if (_isLoading) ...[
                const SliverToBoxAdapter(
                  child: Shimmer(
                    child: Column(
                      children: [
                        ShimmerMessageTile(),
                        ShimmerMessageTile(),
                        ShimmerMessageTile(),
                        ShimmerMessageTile(),
                      ],
                    ),
                  ),
                ),
              ] else if (_selectedSegment == ConnectSegment.centres)
                ..._buildCentresSlivers(colors)
              else if (_selectedSegment == ConnectSegment.events)
                ..._buildEventsSlivers(colors)
              else
                ..._buildTestimoniesSlivers(colors),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentButton(String label, ConnectSegment segment, HOFColors colors) {
    final isSelected = _selectedSegment == segment;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedSegment = segment),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? colors.surface : Colors.transparent,
            borderRadius: AppRadii.borderSm,
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    )
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: AppTypography.labelMedium(
                color: isSelected ? colors.brand : colors.textSecondary,
                weight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. CENTRES / FAITH FACTORIES VIEW
  // ---------------------------------------------------------------------------
  List<Widget> _buildCentresSlivers(HOFColors colors) {
    return [
      // Search Bar & Filter Chips
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s8, AppSpacing.s16, AppSpacing.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => _applyCentreFilters(),
                      decoration: InputDecoration(
                        hintText: 'Search city, country, contact or HOF place...',
                        prefixIcon: Icon(LucideIcons.search, size: 18, color: colors.textMuted),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(LucideIcons.x, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  _applyCentreFilters();
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: colors.surface,
                        border: OutlineInputBorder(
                          borderRadius: AppRadii.borderMd,
                          borderSide: BorderSide(color: colors.border),
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: _showCentresMap
                          ? colors.brandTint
                          : colors.surface,
                      side: BorderSide(
                        color: _showCentresMap ? colors.brand : colors.border,
                      ),
                      minimumSize: const Size(82, AppSpacing.minTouchTarget),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s12,
                      ),
                    ),
                    icon: Icon(
                      _showCentresMap ? LucideIcons.list : LucideIcons.map,
                      size: 16,
                      color: colors.brand,
                    ),
                    label: Text(
                      _showCentresMap ? 'List' : 'Map',
                      style: AppTypography.labelLarge(color: colors.brand),
                    ),
                    onPressed: () {
                      setState(() {
                        _showCentresMap = !_showCentresMap;
                        if (_showCentresMap &&
                            _selectedMapCentre == null &&
                            _filteredCentres.isNotEmpty) {
                          _selectedMapCentre = _filteredCentres.first;
                        }
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('All Centres', null, colors),
                    const SizedBox(width: 8),
                    _buildFilterChip('Mega Factory', CentreType.megaFactory, colors),
                    const SizedBox(width: 8),
                    _buildFilterChip('Faith Factories', CentreType.faithFactory, colors),
                    const SizedBox(width: 8),
                    _buildFilterChip('House Churches', CentreType.houseChurch, colors),
                    const SizedBox(width: 8),
                    _buildFilterChip('HOF Places', CentreType.noteworthyPlace, colors),
                  ],
                ),
              ),
              if (_searchController.text.trim().isEmpty &&
                  (_selectedTypeFilter == null ||
                      _selectedTypeFilter == CentreType.megaFactory)) ...[
                const SizedBox(height: AppSpacing.s12),
                _buildHelpLinesStrip(colors),
              ],
            ],
          ),
        ),
      ),

      // Centres Map or List
      if (_filteredCentres.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s32),
            child: Center(
              child: Text(
                'No Faith Factories match your search.',
                style: AppTypography.bodyMedium(color: colors.textSecondary),
              ),
            ),
          ),
        )
      else if (_showCentresMap)
        SliverToBoxAdapter(
          child: _buildCentresMapSection(colors),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.s16, 0, AppSpacing.s16, AppSpacing.s40),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final centre = _filteredCentres[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                  child: _buildCentreCard(centre, colors),
                );
              },
              childCount: _filteredCentres.length,
            ),
          ),
        ),
    ];
  }

  Widget _buildCentresMapSection(HOFColors colors) {
    final activePin = (_selectedMapCentre != null &&
            _filteredCentres.any((c) => c.id == _selectedMapCentre!.id))
        ? _selectedMapCentre!
        : _filteredCentres.first;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        0,
        AppSpacing.s16,
        AppSpacing.s40,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final r in HofLocationMap.regionPresets)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.s8),
                    child: ActionChip(
                      backgroundColor: colors.surface,
                      side: BorderSide(color: colors.border),
                      label: Text(
                        r.label,
                        style: AppTypography.labelSmall(
                          color: colors.brand,
                          weight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _mapLat = r.latitude;
                          _mapLon = r.longitude;
                          _mapZoom = r.zoom;
                          _mapFocusTick++;
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          SizedBox(
            height: 280,
            width: double.infinity,
            child: HofLocationMap(
              centres: _filteredCentres,
              selectedCentre: activePin,
              initialLatitude: _mapLat,
              initialLongitude: _mapLon,
              initialZoom: _mapZoom,
              recenterOnSelection: false,
              focusTick: _mapFocusTick,
              onSelectCentre: (c) {
                setState(() {
                  _selectedMapCentre = c;
                  _mapLat = c.latitude;
                  _mapLon = c.longitude;
                  if (_mapZoom < 11) _mapZoom = 13;
                  _mapFocusTick++;
                });
              },
              onExpand: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => LocationsMapScreen(
                      centres: _filteredCentres,
                      initialCentre: activePin,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          _buildCentreCard(activePin, colors),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, CentreType? type, HOFColors colors) {
    final isSelected = _selectedTypeFilter == type;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() => _selectedTypeFilter = type);
        _applyCentreFilters();
      },
      selectedColor: colors.brandTint,
      backgroundColor: colors.surface,
      labelStyle: AppTypography.labelSmall(
        color: isSelected ? colors.brand : colors.textSecondary,
        weight: isSelected ? FontWeight.w700 : FontWeight.w500,
      ),
      side: BorderSide(
        color: isSelected ? colors.brand : colors.border,
      ),
      shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
    );
  }

  Widget _buildHelpLinesStrip(HOFColors colors) {
    return Material(
      color: colors.brandTint,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderMd,
        side: BorderSide(color: colors.brand.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => HelpLinesSheet.show(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s12,
          ),
          child: Row(
            children: [
              Icon(LucideIcons.phoneCall, size: 18, color: colors.brand),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HOF Pastoral Help-Lines & HQ Contacts',
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Rev. Peter & Pastor Funlola Alabi Office • +234 903 333 8714 & 4 help-lines',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Text(
                'Call',
                style: AppTypography.labelLarge(color: colors.brand),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCentreCard(Centre centre, HOFColors colors) {
    final schedulePreview = centre.serviceSchedules.isNotEmpty
        ? centre.serviceSchedules
            .map((s) => '${s.dayOfWeek} ${s.timeText}')
            .join(' • ')
        : (centre.type == CentreType.noteworthyPlace
            ? 'Special HOF venue & camp logistics'
            : 'Call local desk for service times');

    final extraPhoneCount = centre.additionalPhones.length;
    final contactSummary = centre.phone.isNotEmpty
        ? (extraPhoneCount > 0
            ? '${centre.phone} (+$extraPhoneCount help-lines)'
            : centre.phone)
        : (centre.email.isNotEmpty ? centre.email : centre.contactPerson);

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderMd,
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CentreDetailScreen(centre: centre),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          centre.name,
                          style: AppTypography.titleSmall(
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          centre.locationSubtitle,
                          style: AppTypography.caption(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: centre.type == CentreType.megaFactory
                          ? colors.brandTint
                          : colors.surfaceAlt,
                      borderRadius: AppRadii.borderSm,
                    ),
                    child: Text(
                      centre.shortTypeLabel,
                      style: AppTypography.caption(
                        color: centre.type == CentreType.megaFactory
                            ? colors.brand
                            : colors.textSecondary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.mapPin, size: 16, color: colors.brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      centre.address,
                      style: AppTypography.bodyMedium(color: colors.textPrimary),
                    ),
                  ),
                ],
              ),
              if (centre.directionsNote.isNotEmpty) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 24),
                  child: Text(
                    centre.directionsNote,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption(color: colors.textMuted),
                  ),
                ),
              ],
              if (contactSummary.isNotEmpty) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 24),
                  child: Text(
                    contactSummary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption(
                      color: colors.textPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.clock, size: 16, color: colors.brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      schedulePreview,
                      style: AppTypography.caption(color: colors.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: colors.border),
                            minimumSize: const Size(
                              88,
                              AppSpacing.minTouchTarget,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                            ),
                          ),
                          icon: const Icon(LucideIcons.navigation, size: 14),
                          label: Text(
                            'Directions',
                            style: AppTypography.labelSmall(
                              color: colors.brand,
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CentreDirectionsScreen(centre: centre),
                              ),
                            );
                          },
                        ),
                        if (centre.phone.isNotEmpty)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: colors.border),
                              minimumSize: const Size(
                                80,
                                AppSpacing.minTouchTarget,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            icon: const Icon(LucideIcons.phone, size: 14),
                            label: Text(
                              'Call',
                              style: AppTypography.labelSmall(
                                color: colors.brand,
                              ),
                            ),
                            onPressed: () {
                              if (centre.allPhones.length > 1) {
                                HelpLinesSheet.show(context);
                              } else {
                                PhoneDialer.call(context, centre.phone);
                              }
                            },
                          ),
                        Builder(
                          builder: (btnCtx) => OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: colors.border),
                              minimumSize: const Size(
                                80,
                                AppSpacing.minTouchTarget,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            icon: const Icon(LucideIcons.share2, size: 14),
                            label: Text(
                              'Share',
                              style: AppTypography.labelSmall(
                                color: colors.brand,
                              ),
                            ),
                            onPressed: () =>
                                AppShare.shareCentre(btnCtx, centre),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: colors.textMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. EVENTS VIEW
  // ---------------------------------------------------------------------------
  List<Widget> _buildEventsSlivers(HOFColors colors) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s8, AppSpacing.s16, AppSpacing.s40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Camp Meeting Featured Hero (if present)
              if (_campMeetingEvent != null) ...[
                _buildCampMeetingHeroCard(_campMeetingEvent!, colors),
                const SizedBox(height: AppSpacing.s24),
              ],

              Text(
                'UPCOMING CONVOCATIONS & GATHERINGS',
                style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.s12),

              if (_events.isEmpty)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.s24),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: AppRadii.borderMd,
                    border: Border.all(color: colors.border),
                  ),
                  child: Center(
                    child: Text(
                      'No upcoming events scheduled right now.',
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                  ),
                )
              else
                ..._events.map((event) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
                      child: _buildEventCard(event, colors),
                    )),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildCampMeetingHeroCard(Event event, HOFColors colors) {
    final startFormatted = DateFormat('MMM d').format(event.startDate);
    final endFormatted = DateFormat('d, yyyy').format(event.endDate);
    final dateRange = '$startFormatted – $endFormatted';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderLg,
        border: Border.all(color: colors.brand.withValues(alpha: 0.3), width: 1.5),
      ),
      padding: const EdgeInsets.all(AppSpacing.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.brandTint,
                  borderRadius: AppRadii.borderSm,
                ),
                child: Text(
                  'ANNUAL CONVOCATION',
                  style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
                ),
              ),
              Builder(
                builder: (btnCtx) => IconButton(
                  tooltip: 'Share Event',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  icon: Icon(LucideIcons.share2, size: 18, color: colors.brand),
                  onPressed: () => AppShare.shareEvent(btnCtx, event),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            event.title,
            style: AppTypography.titleLarge(color: colors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            event.subtitle,
            style: AppTypography.bodyMedium(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.s16),
          Row(
            children: [
              Icon(LucideIcons.calendar, size: 16, color: colors.brand),
              const SizedBox(width: 8),
              Text(
                dateRange,
                style: AppTypography.labelMedium(color: colors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(LucideIcons.mapPin, size: 16, color: colors.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  event.venue,
                  style: AppTypography.caption(color: colors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s20),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.brand,
                    foregroundColor: AppColors.white,
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  icon: const Icon(LucideIcons.ticket, size: 18, color: AppColors.white),
                  label: Text('Register Free', style: AppTypography.labelLarge(color: AppColors.white)),
                  onPressed: () {
                    ExternalLinkSheet.show(context, url: event.registrationUrl);
                  },
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colors.border),
                  minimumSize: const Size(80, 44),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => EventDetailScreen(event: event),
                    ),
                  );
                },
                child: Text('Details', style: AppTypography.labelMedium(color: colors.brand)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Event event, HOFColors colors) {
    final dayMonth = DateFormat('MMM d').format(event.startDate);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EventDetailScreen(event: event),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Row(
              children: [
                // Date badge
                Container(
                  width: 52,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.surfaceAlt,
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: Column(
                    children: [
                      Text(
                        dayMonth.split(' ').first.toUpperCase(),
                        style: AppTypography.caption(color: colors.brand, weight: FontWeight.w700),
                      ),
                      Text(
                        dayMonth.split(' ').last,
                        style: AppTypography.titleMedium(color: colors.textPrimary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: AppTypography.titleSmall(color: colors.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        event.venue,
                        style: AppTypography.caption(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronRight, size: 18, color: colors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. TESTIMONIES VIEW
  // ---------------------------------------------------------------------------
  List<Widget> _buildTestimoniesSlivers(HOFColors colors) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s8, AppSpacing.s16, AppSpacing.s40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Share Testimony Call-To-Action Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.s20),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: AppRadii.borderLg,
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.brandTint,
                        borderRadius: AppRadii.borderSm,
                      ),
                      child: Icon(LucideIcons.messageSquareQuote, color: colors.brand, size: 24),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Text(
                      'Declare What God Has Done',
                      style: AppTypography.titleLarge(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Has the Lord ministered to you through the Word, answered a prayer, or granted healing and breakthrough? Let your testimony inspire and strengthen the faith of others.',
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.s20),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.brand,
                        foregroundColor: AppColors.white,
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                      ),
                      icon: const Icon(LucideIcons.penTool, size: 18, color: AppColors.white),
                      label: Text(
                        'Share Your Testimony',
                        style: AppTypography.labelLarge(color: AppColors.white),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TestimonyFormScreen(
                              testimonyRepository: widget.testimonyRepository,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.s20),

              // Scripture Encouragement Card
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
                      '“And they overcame him by the blood of the Lamb and by the word of their testimony...”',
                      style: AppTypography.bodyScripture(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '— Revelation 12:11 NKJV',
                      style: AppTypography.caption(color: colors.textSecondary, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.s24),

              // Pastoral Care & Prayer Line Section
              Text(
                'PASTORAL CARE & PRAYER',
                style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.s12),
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
                      'Need Pastoral Counsel or Prayer?',
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Our pastoral team is available to pray with you and stand in agreement for your breakthrough.',
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: colors.border),
                              minimumSize: const Size(0, 44),
                            ),
                            icon: const Icon(LucideIcons.phoneCall, size: 16),
                            label: Text('Call Prayer Line', style: AppTypography.labelSmall(color: colors.brand)),
                            onPressed: () {
                              PhoneDialer.call(
                                context,
                                ExternalLinks.supportPhone,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: colors.border),
                              minimumSize: const Size(0, 44),
                            ),
                            icon: const Icon(LucideIcons.mail, size: 16),
                            label: Text('Email Pastoral Care', style: AppTypography.labelSmall(color: colors.brand)),
                            onPressed: () {
                              ExternalLinkSheet.show(context, url: 'mailto:pastoralcare@hofng.org');
                            },
                          ),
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
    ];
  }
}
