import 'package:flutter/material.dart';
import '../../core/models/series.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class MessageFilterData {
  final String? seriesId;
  final int? year;
  final String? speaker;
  final String? category;

  const MessageFilterData({
    this.seriesId,
    this.year,
    this.speaker,
    this.category,
  });

  bool get isEmpty => seriesId == null && year == null && speaker == null && category == null;
}

class MessageFilterSheet extends StatefulWidget {
  final List<Series> availableSeries;
  final MessageFilterData currentFilter;

  const MessageFilterSheet({
    super.key,
    required this.availableSeries,
    required this.currentFilter,
  });

  static Future<MessageFilterData?> show(
    BuildContext context, {
    required List<Series> availableSeries,
    required MessageFilterData currentFilter,
  }) {
    return showModalBottomSheet<MessageFilterData>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => MessageFilterSheet(
        availableSeries: availableSeries,
        currentFilter: currentFilter,
      ),
    );
  }

  @override
  State<MessageFilterSheet> createState() => _MessageFilterSheetState();
}

class _MessageFilterSheetState extends State<MessageFilterSheet> {
  String? _selectedSeriesId;
  int? _selectedYear;
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedSeriesId = widget.currentFilter.seriesId;
    _selectedYear = widget.currentFilter.year;
    _selectedCategory = widget.currentFilter.category;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.sheetTop,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: AppRadii.borderFull,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Filter Messages',
                  style: AppTypography.titleMedium(color: colors.textPrimary),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _selectedSeriesId = null;
                      _selectedYear = null;
                      _selectedCategory = null;
                    });
                  },
                  child: Text(
                    'Clear All',
                    style: AppTypography.labelMedium(color: colors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            // Category Filter Chips
            Text('Service Type', style: AppTypography.labelLarge(color: colors.textPrimary)),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: 8,
              children: [
                _buildChoiceChip('All', _selectedCategory == null, () {
                  setState(() => _selectedCategory = null);
                }, colors),
                _buildChoiceChip('Sunday Celebration', _selectedCategory == 'sunday', () {
                  setState(() => _selectedCategory = 'sunday');
                }, colors),
                _buildChoiceChip('Wednesday Midweek', _selectedCategory == 'wednesday', () {
                  setState(() => _selectedCategory = 'wednesday');
                }, colors),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            // Year Filter Chips
            Text('Year', style: AppTypography.labelLarge(color: colors.textPrimary)),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: 8,
              children: [
                _buildChoiceChip('All Years', _selectedYear == null, () {
                  setState(() => _selectedYear = null);
                }, colors),
                _buildChoiceChip('2025', _selectedYear == 2025, () {
                  setState(() => _selectedYear = 2025);
                }, colors),
                _buildChoiceChip('2024', _selectedYear == 2024, () {
                  setState(() => _selectedYear = 2024);
                }, colors),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            // Series Filter Chips
            Text('Series', style: AppTypography.labelLarge(color: colors.textPrimary)),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildChoiceChip('All Series', _selectedSeriesId == null, () {
                  setState(() => _selectedSeriesId = null);
                }, colors),
                ...widget.availableSeries.map((s) {
                  return _buildChoiceChip(s.title, _selectedSeriesId == s.id, () {
                    setState(() => _selectedSeriesId = s.id);
                  }, colors);
                }),
              ],
            ),
            const SizedBox(height: AppSpacing.s24),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(
                  MessageFilterData(
                    seriesId: _selectedSeriesId,
                    year: _selectedYear,
                    category: _selectedCategory,
                  ),
                );
              },
              child: Text('Apply Filters', style: AppTypography.labelLarge(color: AppColors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoiceChip(
    String label,
    bool isSelected,
    VoidCallback onSelected,
    HOFColors colors,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelected(),
      selectedColor: colors.brand,
      backgroundColor: colors.surfaceAlt,
      labelStyle: AppTypography.caption(
        color: isSelected ? AppColors.white : colors.textPrimary,
        weight: isSelected ? FontWeight.w600 : FontWeight.w400,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderSm,
        side: BorderSide(color: isSelected ? colors.brand : colors.border),
      ),
    );
  }
}

