import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import '../../domain/house.dart';
import '../../data/house_repository.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../dashboard/presentation/screens/seller_application_screen.dart';
import '../../../../core/widgets/linka_back_button.dart';
import '../../../../core/widgets/linka_dropdown.dart';
import 'package:geolocator/geolocator.dart';

class AddHouseScreen extends ConsumerStatefulWidget {
  final House? house;
  const AddHouseScreen({super.key, this.house});

  @override
  ConsumerState<AddHouseScreen> createState() => _AddHouseScreenState();
}

class _AddHouseScreenState extends ConsumerState<AddHouseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _priceController = TextEditingController();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _bedroomsController = TextEditingController();
  final _bathroomsController = TextEditingController();
  final _areaController = TextEditingController();
  bool _isLoading = false;
  bool _isGettingLocation = false;
  bool _isNegotiable = false;
  int _currentStep = 0;
  String _selectedCategory = 'House';
  final List<String> _categories = [
    'House',
    'Land',
    'Commercial',
    'Apartments',
    'Office',
    'Warehouse',
    'Farm',
    'Guest House',
    'Rent',
    'Sale'
  ];
  final List<dynamic> _selectedImages = []; // Can be File or String (URL)
  final ImagePicker _picker = ImagePicker();
  final _phoneController = TextEditingController();
  final _paymentAccountController = TextEditingController();
  String _paymentMethod = 'Momo';
  String? _selectedBank;

  Position? _currentPosition;
  String? _selectedProvince;
  String? _selectedDistrict;
  String? _selectedSector;
  String? _selectedCell;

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
  void initState() {
    super.initState();
    if (widget.house != null) {
      final h = widget.house!;
      _titleController.text = h.title;
      _priceController.text = h.price.toString();
      _descriptionController.text = h.description;
      _bedroomsController.text = h.bedrooms?.toString() ?? '';
      _bathroomsController.text = h.bathrooms?.toString() ?? '';
      _areaController.text = h.area?.toString() ?? '';
      _isNegotiable = h.isNegotiable;
      _selectedCategory = h.category;
      _phoneController.text = h.sellerPhone ?? '';
      _paymentAccountController.text = h.paymentAccount ?? '';
      _selectedImages.addAll(h.images);

      if (h.location.isNotEmpty) {
        final parts = h.location.split(', ');
        if (parts.length >= 2) {
          _selectedProvince = parts[0];
          _selectedDistrict = parts[1];
          if (parts.length >= 3) _selectedSector = parts[2];
          if (parts.length >= 4) {
             final lastParts = parts[3].split(' - ');
             if (lastParts.isNotEmpty) _selectedCell = lastParts[0];
             if (lastParts.length > 1) _locationController.text = lastParts[1];
          }
        }
      }
    }
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isGettingLocation = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        // Use high accuracy and a timeout to prevent "locking" or hanging
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        ).catchError((e) async {
          // Fallback to last known if current fails or times out
          return await Geolocator.getLastKnownPosition() ?? 
                 await Geolocator.getCurrentPosition(
                   locationSettings: const LocationSettings(
                     accuracy: LocationAccuracy.low,
                   ),
                 );
        });
        setState(() => _currentPosition = position);
      }
    } catch (e) {
      debugPrint('Error getting location: $e');
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }
  }

  Future<void> _pickImages() async {
    if (_selectedImages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 5 images allowed')),
      );
      return;
    }

    final List<XFile> images = await _picker.pickMultiImage(imageQuality: 50);
    if (images.isNotEmpty) {
      setState(() {
        _selectedImages.addAll(
            images.map((x) => File(x.path)).take(5 - _selectedImages.length));
      });
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  void _nextStep() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one image')),
      );
      return;
    }
    setState(() {
      _currentStep = 1;
    });
  }

  void _previousStep() {
    setState(() {
      _currentStep = 0;
    });
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one image')),
      );
      return;
    }
    if (_selectedProvince == null || _selectedDistrict == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please select your Province and District')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id ?? 'guest';

      // Upload images
      final imageUrls =
          await ref.read(houseRepositoryProvider).uploadImages(_selectedImages);

      final fullLocation =
          '$_selectedProvince, $_selectedDistrict, ${_selectedSector ?? ''}, ${_selectedCell ?? ''} - ${_locationController.text.trim()}';

      final newHouse = House(
        id: widget.house?.id ?? const Uuid().v4(),
        ownerId: widget.house?.ownerId ?? userId,
        title: _titleController.text.trim(),
        price: double.parse(_priceController.text),
        location: fullLocation,
        latitude: _currentPosition?.latitude ?? widget.house?.latitude,
        longitude: _currentPosition?.longitude ?? widget.house?.longitude,
        images: imageUrls,
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        bedrooms: int.tryParse(_bedroomsController.text),
        bathrooms: int.tryParse(_bathroomsController.text),
        area: double.tryParse(_areaController.text),
        sellerPhone: _phoneController.text.trim(),
        paymentMethod: _paymentMethod,
        paymentAccount: _paymentAccountController.text.trim(),
        bankName: _selectedBank,
        isNegotiable: _isNegotiable,
        createdAt: widget.house?.createdAt ?? DateTime.now(),
      );

      if (widget.house != null) {
        await ref.read(houseRepositoryProvider).updateHouse(newHouse);
      } else {
        await ref.read(houseRepositoryProvider).addHouse(newHouse);
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.house != null ? 'Property updated successfully!' : 'Property listed successfully!')),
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
        scrolledUnderElevation: 0,
        leading: const LinkaBackButton(),
        title: Text('Add Listing',
            style: TextStyle(
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.onSurface,
                fontSize: 13,
                letterSpacing: -0.5)),
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(strokeWidth: 2),
                  const SizedBox(height: 16),
                  Text('Preparing your listing...', 
                    style: TextStyle(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    )
                  ),
                ],
              ),
            )
          : _buildBody(theme),
    );
  }

  Widget _buildBody(ThemeData theme) {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return const Center(child: Text('Please login'));

    final profileAsync = ref.watch(userProfileStreamProvider(user.id));

    return profileAsync.when(
      data: (profile) {
        final isVerifiedSeller = profile?['is_seller_verified'] ?? false;

        if (!isVerifiedSeller) {
          return _buildNotVerifiedState(theme);
        }

        return Column(
          children: [
            _buildProgressBar(theme),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _currentStep == 0
                        ? _buildStep1(theme)
                        : _buildStep2(theme),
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
    );
  }

  Widget _buildNotVerifiedState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.home_work_rounded,
                size: 64,
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'Not Authorized to Post',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.onSurface,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'You are not allowed to post houses or properties until you become a verified seller on Linka App.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SellerApplicationScreen(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Apply for Seller Status',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1(ThemeData theme) {
    return Column(
      key: const ValueKey(0),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Create New Property Listing',
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 8),
        Text(
          'Fill in the main details below to list your property on Linka Real Estate.',
          style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              fontSize: 12,
              fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 32),
        _buildLabel('Property Images (Max 5)', theme),
        _buildImagePicker(theme),
        const SizedBox(height: 24),
        _buildLabel('Listing Title', theme),
        _buildTextField(
          theme: theme,
          controller: _titleController,
          hintText: 'e.g., Modern 3BR House in Nyarutarama',
          icon: Icons.title_rounded,
          validator: (v) => v!.isEmpty ? 'Title required' : null,
        ),
        const SizedBox(height: 20),
        _buildLabel('Price (RWF)', theme),
        _buildTextField(
          theme: theme,
          controller: _priceController,
          hintText: 'e.g., 150,000,000',
          icon: Icons.payments_rounded,
          keyboardType: TextInputType.number,
          validator: (v) => v!.isEmpty ? 'Price required' : null,
        ),
        const SizedBox(height: 12),
        _buildSwitchField(
          label: 'Price is negotiable',
          value: _isNegotiable,
          onChanged: (val) => setState(() => _isNegotiable = val),
          theme: theme,
        ),
        const SizedBox(height: 20),
        _buildLabel('Location', theme),
        _buildLocationDropdowns(theme),
        const SizedBox(height: 12),
        _buildLabel('Detailed Address / Landmark', theme),
        _buildTextField(
          theme: theme,
          controller: _locationController,
          hintText: 'e.g., Near Gisozi Market',
          icon: Icons.location_on_rounded,
          validator: (v) => v!.isEmpty ? 'Address required' : null,
        ),
        const SizedBox(height: 12),
        _buildLocationStatus(),
        const SizedBox(height: 20),
        _buildLabel('Category', theme),
        LinkaDropdown<String>(
          value: _selectedCategory,
          items: _categories,
          itemLabel: (c) => c,
          onChanged: (val) => setState(() => _selectedCategory = val!),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Bedrooms', theme),
                  _buildTextField(
                    theme: theme,
                    controller: _bedroomsController,
                    hintText: '3',
                    icon: Icons.king_bed_rounded,
                    keyboardType: TextInputType.number,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Bathrooms', theme),
                  _buildTextField(
                    theme: theme,
                    controller: _bathroomsController,
                    hintText: '2',
                    icon: Icons.bathtub_rounded,
                    keyboardType: TextInputType.number,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _buildLabel('Area (sqm)', theme),
        _buildTextField(
          theme: theme,
          controller: _areaController,
          hintText: 'e.g., 2500',
          icon: Icons.square_foot_rounded,
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildStep2(ThemeData theme) {
    return Column(
      key: const ValueKey(1),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Property Description & Details',
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 8),
        Text(
          'Add a full description of features and amenities.',
          style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              fontSize: 12,
              fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 24),
        _buildLabel('Description', theme),
        _buildTextField(
          theme: theme,
          controller: _descriptionController,
          hintText: 'Describe the features, amenities, etc.',
          icon: Icons.description_rounded,
          maxLines: 5,
          validator: (v) => v!.isEmpty ? 'Description required' : null,
        ),
        const SizedBox(height: 24),
        _buildLabel('Phone Number', theme),
        _buildTextField(
          theme: theme,
          controller: _phoneController,
          hintText: 'e.g., 078XXXXXXX',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          validator: (v) => v!.isEmpty ? 'Phone number required' : null,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            _buildPaymentOption(
                'Momo', Icons.account_balance_wallet_outlined, theme),
          ],
        ),
        const SizedBox(height: 20),
        _buildLabel('Payment Number', theme),
        _buildTextField(
          theme: theme,
          controller: _paymentAccountController,
          hintText: 'Enter mobile number',
          icon: Icons.account_box_outlined,
          keyboardType: TextInputType.number,
          validator: (v) => v!.isEmpty ? 'Details required' : null,
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildImagePicker(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _selectedImages.length + 1,
        itemBuilder: (context, index) {
          if (index == _selectedImages.length) {
            return GestureDetector(
              onTap: _pickImages,
              child: Container(
                width: 100,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFF1F5F9),
                      width: 1.5),
                ),
                child: Icon(Icons.add_a_photo_rounded,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
              ),
            );
          }
          return Stack(
            children: [
              Container(
                width: 100,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  image: DecorationImage(
                    image: FileImage(_selectedImages[index]),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 16,
                child: GestureDetector(
                  onTap: () => _removeImage(index),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                        color: Colors.black54, shape: BoxShape.circle),
                    child:
                        const Icon(Icons.close, size: 16, color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildProgressBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Row(
        children: [
          _buildProgressSegment(theme, _currentStep >= 0, const Color(0xFF007AFF)),
          const SizedBox(width: 8),
          _buildProgressSegment(theme, _currentStep >= 1, const Color(0xFFFF7A00)),
        ],
      ),
    );
  }

  Widget _buildProgressSegment(ThemeData theme, bool active, Color color) {
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 6,
        decoration: BoxDecoration(
          color: active ? color : theme.colorScheme.onSurface.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(3),
          boxShadow: active ? [
            BoxShadow(
              color: color.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            )
          ] : null,
        ),
      ),
    );
  }

  Widget _buildBottomButtons(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(color: theme.colorScheme.onSurface.withValues(alpha: 0.05))
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_currentStep == 1) ...[
              Expanded(
                flex: 1,
                child: OutlinedButton(
                  onPressed: _previousStep,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    side: BorderSide(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.1)),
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
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: _currentStep == 0 
                      ? [const Color(0xFF007AFF), const Color(0xFF00C6FF)]
                      : [const Color(0xFFFF7A00), const Color(0xFFFFB347)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (_currentStep == 0 ? const Color(0xFF007AFF) : const Color(0xFFFF7A00))
                          .withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _currentStep == 0 ? _nextStep : _submit,
                  style: ElevatedButton.styleFrom(
                    
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                    _currentStep == 0 ? 'Next Step' : 'Post Listing',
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

  Widget _buildSwitchField({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
    required ThemeData theme,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: const Color(0xFFFF7A00),
            activeTrackColor: const Color(0xFFFF7A00).withValues(alpha: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String label, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        label,
        style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12,
            color: theme.colorScheme.onSurface),
      ),
    );
  }

  Widget _buildTextField({
    required ThemeData theme,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    int maxLines = 1,
    void Function(String)? onChanged,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      maxLines: maxLines,
      onChanged: onChanged,
      style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurface),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
            fontSize: 12,
            fontWeight: FontWeight.w500),
        prefixIcon: Icon(icon,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            size: 20),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.all(18),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
              width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.5),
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
    );
  }

  Widget _buildPaymentOption(String method, IconData icon, ThemeData theme) {
    final isSelected = _paymentMethod == method;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _paymentMethod = method),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.colorScheme.primary
                : (theme.brightness == Brightness.dark
                    ? const Color(0xFF1E293B)
                    : Colors.white),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? theme.colorScheme.primary
                  : (theme.brightness == Brightness.dark
                      ? const Color(0xFF334155)
                      : const Color(0xFFF1F5F9)),
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Icon(icon,
                  size: 20,
                  color: isSelected
                      ? Colors.white
                      : theme.colorScheme.onSurface.withValues(alpha: 0.5)),
              const SizedBox(height: 4),
              Text(
                method,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: isSelected
                      ? Colors.white
                      : theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationDropdowns(ThemeData theme) {
    return Column(
      children: [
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
          const SizedBox(height: 12),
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
          const SizedBox(height: 12),
          _buildTextField(
            controller: TextEditingController(text: _selectedSector),
            hintText: 'Enter Sector (Umurenge)',
            icon: Icons.holiday_village_rounded,
            theme: theme,
            validator: (v) => null, // Optional
            onChanged: (v) => _selectedSector = v,
          ),
        ],
      ],
    );
  }

  Widget _buildLocationStatus() {
    if (_isGettingLocation) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.blue.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Fetching precise location...',
                style: TextStyle(
                    color: Colors.blue,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }

    // Hide the "GPS Position Locked" message as requested
    if (_currentPosition != null) {
      return const SizedBox.shrink();
    }

    // Only show "Retry" or Capture button if not captured
    return TextButton.icon(
      onPressed: _getCurrentLocation,
      icon: const Icon(Icons.location_searching_rounded, size: 16),
      label: const Text('Capture Precise GPS Location',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      style: TextButton.styleFrom(
        foregroundColor: Colors.orange,
        backgroundColor: Colors.orange.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }
}

