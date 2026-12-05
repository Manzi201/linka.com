import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/dashboard_repository.dart';
import '../../../../core/widgets/linka_dropdown.dart';

class SellerApplicationScreen extends ConsumerStatefulWidget {
  const SellerApplicationScreen({super.key});

  @override
  ConsumerState<SellerApplicationScreen> createState() =>
      _SellerApplicationScreenState();
}

class _SellerApplicationScreenState
    extends ConsumerState<SellerApplicationScreen> {
  final _formKey = GlobalKey<FormState>();

  // Step 1: Owner info
  final _ownerNameController = TextEditingController();
  final _nationalIdController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  // Step 2: Business info
  final _businessNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _tinController = TextEditingController();
  String _selectedSpecialization = 'Market';
  String? _selectedBusinessType;
  int _yearsExperience = 0;

  // Step 3: Location
  String? _selectedProvince;
  String? _selectedDistrict;
  String? _selectedSector;

  bool _isLoading = false;
  bool _acceptedTerms = false;
  int _currentStep = 0;

  final List<String> _businessTypes = [
    'Retail',
    'Wholesale',
    'Manufacturing',
    'Services',
    'Agriculture',
    'Import/Export',
    'Handcraft',
    'Technology',
    'Food & Beverages',
    'Other',
  ];

  final Map<String, List<String>> _districts = {
    'Kigali City': ['Nyarugenge', 'Gasabo', 'Kicukiro'],
    'Northern Province': ['Musanze', 'Burera', 'Gicumbi', 'Rulindo', 'Gakenke'],
    'Southern Province': [
      'Huye',
      'Gisagara',
      'Nyaruguru',
      'Nyamagabe',
      'Nyanza',
      'Ruhango',
      'Muhanga',
      'Kamonyi'
    ],
    'Eastern Province': [
      'Rwamagana',
      'Nyagatare',
      'Gatsibo',
      'Kayonza',
      'Kirehe',
      'Ngoma',
      'Bugesera'
    ],
    'Western Province': [
      'Rubavu',
      'Nyabihu',
      'Ngororero',
      'Karongi',
      'Rutsiro',
      'Nyamasheke',
      'Rusizi'
    ],
  };

  @override
  void dispose() {
    _ownerNameController.dispose();
    _nationalIdController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _businessNameController.dispose();
    _descriptionController.dispose();
    _tinController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (!_formKey.currentState!.validate()) return;
    if (_currentStep < 2) {
      setState(() => _currentStep++);
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  Future<void> _submitApplication() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Please accept the terms and conditions to proceed.')),
      );
      return;
    }
    if (_selectedProvince == null || _selectedDistrict == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select your business location.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final location =
          '$_selectedProvince, $_selectedDistrict${_selectedSector != null ? ', $_selectedSector' : ''}';

      await ref.read(dashboardRepositoryProvider).applyForSeller(
            businessName: _businessNameController.text.trim(),
            description: _descriptionController.text.trim(),
            phone: _phoneController.text.trim(),
            specialization: _selectedSpecialization,
            ownerName: _ownerNameController.text.trim(),
            nationalId: _nationalIdController.text.trim(),
            tinNumber: _tinController.text.trim().isEmpty
                ? null
                : _tinController.text.trim(),
            businessEmail: _emailController.text.trim().isEmpty
                ? null
                : _emailController.text.trim(),
            businessLocation: location,
            businessType: _selectedBusinessType,
            yearsExperience: _yearsExperience,
          );

      if (mounted) {
        ref.invalidate(sellerStatsProvider);
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle_rounded,
                      color: Color(0xFF10B981), size: 56),
                ),
                const SizedBox(height: 20),
                const Text('Application Submitted!',
                    style:
                        TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
                const SizedBox(height: 12),
                const Text(
                  'Your seller application has been successfully submitted. Our team will review your details and notify you once processed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.grey,
                      fontSize: 13,
                      fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Done',
                        style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: theme.colorScheme.onSurface, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Apply for Seller',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        centerTitle: true,
      ),
      body: ref.watch(sellerStatsProvider).when(
            data: (stats) {
              if (stats.isVerified) {
                return _buildStatusScreen(
                  icon: Icons.verified_rounded,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Already Verified!',
                  subtitle:
                      'You are already an approved seller on Linka. You can start posting products and ads from your dashboard.',
                  buttonLabel: 'Back to Dashboard',
                  buttonColor: const Color(0xFF007AFF),
                );
              }

              if (stats.hasPendingApplication) {
                return _buildStatusScreen(
                  icon: Icons.hourglass_bottom_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  title: 'Application Pending',
                  subtitle:
                      'Your application is currently being reviewed by our team. We will notify you once it has been processed.',
                  buttonLabel: 'Got it',
                  buttonColor: const Color(0xFFF59E0B),
                );
              }

              final isReapplying = stats.hasRejectedApplication;

              return _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      children: [
                        _buildProgressIndicator(theme),
                        Expanded(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.all(24),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (isReapplying) ...[
                                    _buildRejectedBanner(),
                                    const SizedBox(height: 24),
                                  ],
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    child: _currentStep == 0
                                        ? _buildStep1(theme)
                                        : _currentStep == 1
                                            ? _buildStep2(theme)
                                            : _buildStep3(theme),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _buildBottomButtons(theme),
                      ],
                    );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
          ),
    );
  }

  Widget _buildStatusScreen({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required Color buttonColor,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 80, color: iconColor),
            const SizedBox(height: 24),
            Text(title,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 14)),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              ),
              child: Text(buttonLabel,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRejectedBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withAlpha(50)),
      ),
      child: const Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.red),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Your previous application was not approved. Please review your information and try again.',
              style: TextStyle(
                  color: Colors.red, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressIndicator(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Column(
        children: [
          Row(
            children: [
              _buildStepDot(0, theme),
              Expanded(child: _buildStepLine(0, theme)),
              _buildStepDot(1, theme),
              Expanded(child: _buildStepLine(1, theme)),
              _buildStepDot(2, theme),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Personal',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _currentStep >= 0
                          ? theme.colorScheme.primary
                          : Colors.grey)),
              Text('Business',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _currentStep >= 1
                          ? theme.colorScheme.primary
                          : Colors.grey)),
              Text('Location',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _currentStep >= 2
                          ? theme.colorScheme.primary
                          : Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepDot(int step, ThemeData theme) {
    final isActive = _currentStep >= step;
    final isCurrent = _currentStep == step;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: isCurrent ? 32 : 24,
      height: isCurrent ? 32 : 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isActive ? theme.colorScheme.primary : Colors.grey[300],
        boxShadow: isCurrent
            ? [
                BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.4),
                    blurRadius: 12)
              ]
            : null,
      ),
      child: Center(
        child: isActive && !isCurrent
            ? const Icon(Icons.check, color: Colors.white, size: 14)
            : Text('${step + 1}',
                style: TextStyle(
                    color: isActive ? Colors.white : Colors.grey[600],
                    fontSize: 12,
                    fontWeight: FontWeight.w900)),
      ),
    );
  }

  Widget _buildStepLine(int afterStep, ThemeData theme) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: 3,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: _currentStep > afterStep
            ? theme.colorScheme.primary
            : Colors.grey[300],
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  // ─── STEP 1: Personal Information ───
  Widget _buildStep1(ThemeData theme) {
    return Column(
      key: const ValueKey(0),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Personal Information',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: theme.colorScheme.onSurface)),
        const SizedBox(height: 8),
        Text('Tell us about yourself so we can verify your identity.',
            style: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                fontSize: 13,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 28),
        _buildTextField(
          label: 'Full Name (Owner)',
          controller: _ownerNameController,
          hint: 'e.g., Jean Baptiste Mugisha',
          icon: Icons.person_rounded,
          validator: (v) =>
              v == null || v.isEmpty ? 'Full name is required' : null,
          theme: theme,
        ),
        const SizedBox(height: 20),
        _buildTextField(
          label: 'National ID Number',
          controller: _nationalIdController,
          hint: 'e.g., 1199880012345678',
          icon: Icons.badge_rounded,
          keyboardType: TextInputType.number,
          validator: (v) {
            if (v == null || v.isEmpty) return 'National ID is required';
            if (v.length < 16) return 'ID must be 16 digits';
            return null;
          },
          theme: theme,
        ),
        const SizedBox(height: 20),
        _buildTextField(
          label: 'Phone Number',
          controller: _phoneController,
          hint: 'e.g., 0788123456',
          icon: Icons.phone_rounded,
          keyboardType: TextInputType.phone,
          validator: (v) =>
              v == null || v.isEmpty ? 'Phone number is required' : null,
          theme: theme,
        ),
        const SizedBox(height: 20),
        _buildTextField(
          label: 'Email Address (Optional)',
          controller: _emailController,
          hint: 'e.g., seller@email.com',
          icon: Icons.email_rounded,
          keyboardType: TextInputType.emailAddress,
          theme: theme,
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  // ─── STEP 2: Business Information ───
  Widget _buildStep2(ThemeData theme) {
    return Column(
      key: const ValueKey(1),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Business Information',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: theme.colorScheme.onSurface)),
        const SizedBox(height: 8),
        Text('Tell us about your business and what you want to sell.',
            style: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                fontSize: 13,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 28),
        _buildSpecializationSelector(theme),
        const SizedBox(height: 24),
        _buildTextField(
          label: 'Business / Shop Name',
          controller: _businessNameController,
          hint: 'e.g., KGL Electronics',
          icon: Icons.storefront_rounded,
          validator: (v) =>
              v == null || v.isEmpty ? 'Business name required' : null,
          theme: theme,
        ),
        const SizedBox(height: 20),
        _buildLabel('Business Type', theme),
        LinkaDropdown<String>(
          value: _selectedBusinessType,
          hint: 'Select business type',
          items: _businessTypes,
          itemLabel: (b) => b,
          onChanged: (v) => setState(() => _selectedBusinessType = v),
        ),
        const SizedBox(height: 20),
        _buildTextField(
          label: 'TIN Number (Optional)',
          controller: _tinController,
          hint: 'Tax Identification Number',
          icon: Icons.receipt_long_rounded,
          keyboardType: TextInputType.number,
          theme: theme,
        ),
        const SizedBox(height: 20),
        _buildTextField(
          label: 'Describe Your Business',
          controller: _descriptionController,
          hint:
              'What do you sell? How long have you been in business? Describe your products/services...',
          icon: Icons.description_rounded,
          maxLines: 4,
          validator: (v) =>
              v == null || v.isEmpty ? 'Description required' : null,
          theme: theme,
        ),
        const SizedBox(height: 20),
        _buildLabel('Years of Experience', theme),
        _buildExperienceSelector(theme),
        const SizedBox(height: 32),
      ],
    );
  }

  // ─── STEP 3: Business Location & Terms ───
  Widget _buildStep3(ThemeData theme) {
    return Column(
      key: const ValueKey(2),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Business Location',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: theme.colorScheme.onSurface)),
        const SizedBox(height: 8),
        Text('Where is your business or shop located?',
            style: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                fontSize: 13,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 28),
        _buildLabel('Province', theme),
        LinkaDropdown<String>(
          value: _selectedProvince,
          hint: 'Select Province',
          items: _districts.keys.toList(),
          itemLabel: (p) => p,
          onChanged: (v) => setState(() {
            _selectedProvince = v;
            _selectedDistrict = null;
            _selectedSector = null;
          }),
        ),
        if (_selectedProvince != null) ...[
          const SizedBox(height: 16),
          _buildLabel('District', theme),
          LinkaDropdown<String>(
            value: _selectedDistrict,
            hint: 'Select District',
            items: _districts[_selectedProvince]!,
            itemLabel: (d) => d,
            onChanged: (v) => setState(() {
              _selectedDistrict = v;
              _selectedSector = null;
            }),
          ),
        ],
        if (_selectedDistrict != null) ...[
          const SizedBox(height: 16),
          _buildTextField(
            label: 'Sector (Umurenge)',
            controller: TextEditingController(text: _selectedSector),
            hint: 'Enter sector name',
            icon: Icons.holiday_village_rounded,
            theme: theme,
            onChanged: (v) => _selectedSector = v,
          ),
        ],
        const SizedBox(height: 32),
        // Terms and conditions
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Terms & Conditions',
                  style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      color: theme.colorScheme.onSurface)),
              const SizedBox(height: 8),
              Text(
                '• You agree to provide accurate and truthful information.\n'
                '• All products/services listed must comply with Rwandan law.\n'
                '• Linka reserves the right to suspend accounts that violate policies.\n'
                '• Seller fees and commissions may apply as outlined in seller agreement.\n'
                '• You are responsible for fulfilling orders on time.',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    height: 1.6),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: _acceptedTerms,
                      onChanged: (v) =>
                          setState(() => _acceptedTerms = v ?? false),
                      activeColor: theme.colorScheme.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () =>
                          setState(() => _acceptedTerms = !_acceptedTerms),
                      child: Text('I accept the terms and conditions',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildExperienceSelector(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.work_history_rounded,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
              size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _yearsExperience == 0
                  ? 'Less than 1 year'
                  : '$_yearsExperience ${_yearsExperience == 1 ? 'year' : 'years'}',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCounterButton(Icons.remove, () {
                if (_yearsExperience > 0) {
                  setState(() => _yearsExperience--);
                }
              }, theme),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('$_yearsExperience',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary)),
              ),
              _buildCounterButton(Icons.add, () {
                setState(() => _yearsExperience++);
              }, theme),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCounterButton(
      IconData icon, VoidCallback onTap, ThemeData theme) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: theme.colorScheme.primary),
      ),
    );
  }

  Widget _buildSpecializationSelector(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('Selling Category', theme),
        const SizedBox(height: 4),
        Text('Choose one — this determines what you can post.',
            style: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                fontSize: 11,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildSpecOption(
                label: 'Marketplace',
                subtitle: 'Sell items/products',
                icon: Icons.shopping_bag_rounded,
                isSelected: _selectedSpecialization == 'Market',
                onTap: () => setState(() => _selectedSpecialization = 'Market'),
                theme: theme,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildSpecOption(
                label: 'Real Estate',
                subtitle: 'Post houses/lands',
                icon: Icons.home_work_rounded,
                isSelected: _selectedSpecialization == 'Houses',
                onTap: () => setState(() => _selectedSpecialization = 'Houses'),
                theme: theme,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSpecOption({
    required String label,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required ThemeData theme,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.1)
              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface.withValues(alpha: 0.05),
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Icon(icon,
                size: 32,
                color: isSelected ? theme.colorScheme.primary : Colors.grey),
            const SizedBox(height: 12),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: isSelected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface)),
            const SizedBox(height: 4),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[500])),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomButtons(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_currentStep > 0) ...[
              Expanded(
                flex: 1,
                child: OutlinedButton(
                  onPressed: _previousStep,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    side: BorderSide(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.2)),
                  ),
                  child: Text('Back',
                      style: TextStyle(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              flex: 2,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                      colors: [Color(0xFF007AFF), Color(0xFF6366F1)]),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _currentStep < 2 ? _nextStep : _submitApplication,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  ),
                  child: Text(
                    _currentStep < 2 ? 'Continue' : 'Submit Application',
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String label, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(label,
          style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: theme.colorScheme.onSurface)),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
    required ThemeData theme,
    void Function(String)? onChanged,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label, theme),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                fontSize: 12,
                fontWeight: FontWeight.w500),
            prefixIcon: Icon(icon,
                color: theme.colorScheme.primary.withValues(alpha: 0.5)),
            filled: true,
            fillColor:
                isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.all(18),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0),
                  width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide:
                  BorderSide(color: theme.colorScheme.primary, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

