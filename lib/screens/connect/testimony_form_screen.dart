import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/services/repositories/testimony_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class TestimonyFormScreen extends StatefulWidget {
  final TestimonyRepository testimonyRepository;

  const TestimonyFormScreen({
    super.key,
    required this.testimonyRepository,
  });

  @override
  State<TestimonyFormScreen> createState() => _TestimonyFormScreenState();
}

class _TestimonyFormScreenState extends State<TestimonyFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _contactController = TextEditingController();
  final _centreController = TextEditingController();
  final _testimonyController = TextEditingController();

  bool _isAnonymous = false;
  bool _canShare = true;
  bool _isSubmitting = false;
  String _selectedCategory = 'Spiritual Growth';

  static const int _maxCharacters = 1500;

  final List<String> _categories = [
    'Spiritual Growth',
    'Healing',
    'Financial Provision',
    'Salvation',
    'Family & Relationships',
    'Other',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _centreController.dispose();
    _testimonyController.dispose();
    super.dispose();
  }

  Future<void> _submitTestimony() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final submission = TestimonySubmission(
        name: _isAnonymous ? 'Anonymous' : _nameController.text.trim(),
        contact: _contactController.text.trim(),
        centreAttended: _centreController.text.trim(),
        testimonyText: _testimonyController.text.trim(),
        canShare: _canShare,
      );

      final success = await widget.testimonyRepository.submitTestimony(submission);

      if (mounted) {
        setState(() => _isSubmitting = false);
        if (success) {
          _showSuccessSheet();
        } else {
          _showErrorSnackbar('Could not submit testimony. Please try again.');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        _showErrorSnackbar('An error occurred. Please check your connection.');
      }
    }
  }

  void _showErrorSnackbar(String message) {
    final colors = context.hofColors;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: colors.error,
      ),
    );
  }

  void _showSuccessSheet() {
    final colors = context.hofColors;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadii.sheetTop,
          border: Border(top: BorderSide(color: colors.border, width: 1)),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s20,
          AppSpacing.s16,
          AppSpacing.s20,
          AppSpacing.s32,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
              // Single Kaushan Script phrase for this screen
              Text(
                'To God Be the Glory',
                style: AppTypography.scriptMoment(color: colors.brand),
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Testimony Received with Joy',
                style: AppTypography.titleLarge(color: colors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.s12),
              Container(
                padding: const EdgeInsets.all(AppSpacing.s12),
                decoration: BoxDecoration(
                  color: colors.surfaceAlt,
                  borderRadius: AppRadii.borderMd,
                ),
                child: Text(
                  '“Let the redeemed of the LORD say so, whom He has redeemed from the hand of the enemy.” — Psalm 107:2 NKJV',
                  style: AppTypography.bodyScripture(color: colors.textPrimary),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                'Thank you for declaring God’s goodness in your life. Your testimony will build faith, give encouragement, and inspire others in the body of Christ.',
                style: AppTypography.bodyMedium(color: colors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.s20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.brand,
                  foregroundColor: AppColors.white,
                  minimumSize: const Size(double.infinity, 48),
                ),
                onPressed: () {
                  Navigator.of(context).pop(); // Dismiss sheet
                  Navigator.of(context).pop(); // Return from form screen
                },
                child: Text(
                  'Amen',
                  style: AppTypography.labelLarge(color: AppColors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'Share a Testimony',
          style: AppTypography.titleMedium(color: colors.textPrimary),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s40,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Pastoral Intro Card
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
                      'We Rejoice With You',
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Every testimony is a weapon that overcomes the enemy and strengthens your brothers and sisters in Christ. Share how God has moved in your life.',
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.s20),

              // Category Selector
              Text(
                'TESTIMONY CATEGORY',
                style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.s8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _categories.map((category) {
                  final isSelected = _selectedCategory == category;
                  return ChoiceChip(
                    label: Text(category),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedCategory = category);
                      }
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
                }).toList(),
              ),

              const SizedBox(height: AppSpacing.s20),

              // Testimony Story Input
              Text(
                'YOUR TESTIMONY',
                style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.s8),
              TextFormField(
                controller: _testimonyController,
                maxLines: 7,
                maxLength: _maxCharacters,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Share what the Lord has done...',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                    borderRadius: AppRadii.borderMd,
                    borderSide: BorderSide(color: colors.border),
                  ),
                  filled: true,
                  fillColor: colors.surface,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your testimony';
                  }
                  if (val.trim().length < 20) {
                    return 'Please provide a little more detail (at least 20 characters)';
                  }
                  return null;
                },
              ),

              const SizedBox(height: AppSpacing.s16),

              // Identity: Anonymous switch
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: colors.border),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Share Anonymously',
                            style: AppTypography.titleSmall(color: colors.textPrimary),
                          ),
                          Text(
                            'Your name will not be shown publicly',
                            style: AppTypography.caption(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _isAnonymous,
                      activeTrackColor: colors.brand,
                      onChanged: (val) => setState(() => _isAnonymous = val),
                    ),
                  ],
                ),
              ),

              if (!_isAnonymous) ...[
                const SizedBox(height: AppSpacing.s16),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    hintText: 'Brother / Sister...',
                    border: OutlineInputBorder(
                      borderRadius: AppRadii.borderMd,
                      borderSide: BorderSide(color: colors.border),
                    ),
                    filled: true,
                    fillColor: colors.surface,
                  ),
                ),
              ],

              const SizedBox(height: AppSpacing.s16),

              // Contact & Centre
              TextFormField(
                controller: _contactController,
                decoration: InputDecoration(
                  labelText: 'Phone or Email (Optional)',
                  hintText: 'For pastoral follow-up only',
                  border: OutlineInputBorder(
                    borderRadius: AppRadii.borderMd,
                    borderSide: BorderSide(color: colors.border),
                  ),
                  filled: true,
                  fillColor: colors.surface,
                ),
              ),

              const SizedBox(height: AppSpacing.s16),

              TextFormField(
                controller: _centreController,
                decoration: InputDecoration(
                  labelText: 'Your Faith Factory / Centre (Optional)',
                  hintText: 'e.g. Ikeja, Anthony, Abuja, Online',
                  border: OutlineInputBorder(
                    borderRadius: AppRadii.borderMd,
                    borderSide: BorderSide(color: colors.border),
                  ),
                  filled: true,
                  fillColor: colors.surface,
                ),
              ),

              const SizedBox(height: AppSpacing.s16),

              // Permission checkbox
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _canShare,
                activeColor: colors.brand,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  'The church may share this testimony during service or online to edify the body',
                  style: AppTypography.bodyMedium(color: colors.textPrimary),
                ),
                onChanged: (val) => setState(() => _canShare = val ?? true),
              ),

              const SizedBox(height: AppSpacing.s24),

              // Submit Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.brand,
                  foregroundColor: AppColors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                ),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : const Icon(LucideIcons.send, size: 18, color: AppColors.white),
                label: Text(
                  _isSubmitting ? 'Submitting...' : 'Submit Testimony',
                  style: AppTypography.labelLarge(color: AppColors.white),
                ),
                onPressed: _isSubmitting ? null : _submitTestimony,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
