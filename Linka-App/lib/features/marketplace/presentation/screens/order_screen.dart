import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import '../../domain/product.dart';
import '../../domain/order.dart';
import '../../../dashboard/data/dashboard_repository.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../chat/data/chat_repository.dart';
import '../../../payments/presentation/widgets/payment_sheet.dart';

class OrderScreen extends ConsumerStatefulWidget {
  final Product product;
  final int quantity;
  final String? selectedImage;

  const OrderScreen({
    super.key,
    required this.product,
    this.quantity = 1,
    this.selectedImage,
    this.selectedSize,
    this.deliveryChoice,
  });

  final String? selectedSize;
  final String? deliveryChoice;

  @override
  ConsumerState<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends ConsumerState<OrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _detailedAddressController = TextEditingController();
  bool _isLoading = false;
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
    _loadUserProfile();
    _getCurrentLocation();
  }

  Future<void> _loadUserProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      final profile =
          await ref.read(authRepositoryProvider).getProfile(user.id);
      if (profile != null) {
        setState(() {
          _phoneController.text = profile['phone'] ?? '';
        });
      }
    }
  }

  Future<void> _getCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final position = await Geolocator.getCurrentPosition();
        setState(() => _currentPosition = position);
      }
    } catch (e) {
      debugPrint('Error getting location: $e');
    }
  }

  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedProvince == null || _selectedDistrict == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select your location')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw 'Please login to place an order';

      final fullAddress =
          '$_selectedProvince, $_selectedDistrict, ${_selectedSector ?? ''}, ${_selectedCell ?? ''} - ${_detailedAddressController.text.trim()}';

      final orderId = const Uuid().v4();

      final order = Order(
        id: orderId,
        buyerId: user.id,
        sellerId: widget.product.sellerId,
        productId: widget.product.id,
        buyerPhone: _phoneController.text.trim(),
        address: fullAddress,
        lat: _currentPosition?.latitude,
        lng: _currentPosition?.longitude,
        createdAt: DateTime.now(),
        quantity: widget.quantity,
        selectedImage: widget.selectedImage,
        selectedSize: widget.selectedSize,
        deliveryChoice: widget.deliveryChoice,
        paymentStatus: 'unpaid',
      );

      // 1. Save order first (status = pending, payment = unpaid)
      await ref.read(dashboardRepositoryProvider).createOrder(order);

      setState(() => _isLoading = false);

      if (!mounted) return;

      // 2. Open payment sheet — user pays via Mobile Money
      final totalAmount = widget.product.price * widget.quantity;
      final bool? paymentSuccess = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        isDismissible: false,
        builder: (_) => PaymentSheet(
          amount: totalAmount,
          itemName: widget.product.name,
          orderId: orderId,
        ),
      );

      if (!mounted) return;

      if (paymentSuccess == true) {
        // 3. Payment confirmed — notify seller via chat
        final String orderImageUrl = widget.selectedImage ??
            (widget.product.images.isNotEmpty
                ? widget.product.images.first
                : null) ??
            '';

        final String productMessage = '✅ Itegeko rishya ryishyuriwe!\n'
            'Igicuruzwa: ${widget.product.name}\n'
            'Umubare: ${widget.quantity}\n'
            '${widget.selectedSize != null ? 'Ingano: ${widget.selectedSize}\n' : ''}'
            'Kohereza: ${widget.deliveryChoice ?? 'Ntabwo byagaragajwe'}\n'
            'Amafaranga: ${totalAmount.toStringAsFixed(0)} RWF 💰\n'
            'Aderesi: $fullAddress\n'
            'Telefone: ${_phoneController.text.trim()}';

        await ref.read(chatRepositoryProvider).sendMessage(
              senderId: user.id,
              receiverId: widget.product.sellerId,
              text: productMessage,
              mediaUrl: orderImageUrl.isNotEmpty ? orderImageUrl : null,
              fileType: orderImageUrl.isNotEmpty ? 'image' : null,
              bypassMutualCheck: true,
            );

        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24)),
              title: const Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: Color(0xFF10B981), size: 28),
                  SizedBox(width: 8),
                  Text('Byagenze Neza!',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ],
              ),
              content: const Text(
                'Itegeko ryawe ryishyuriwe kandi ryoherejwe umuguzi. Azakuvugisha vuba.',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context); // Close dialog
                    Navigator.pop(context); // Back to product
                  },
                  child: const Text('Sawa',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          );
        }
      } else {
        // Payment cancelled or failed — order remains as unpaid
        // User can retry from their orders page later
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Itegeko ryabitswe ariko ntarishyurwa. Ushobora kurishyura nyuma.'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 4),
            ),
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ikosa: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalPrice = widget.product.price * widget.quantity;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        centerTitle: true,
      ),
      body: LinkaBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProductSummary(theme),
                const SizedBox(height: 32),
                Text('Delivery Information',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.onSurface)),
                const SizedBox(height: 24),
                _buildLabel('Phone Number', theme),
                _buildTextField(
                  controller: _phoneController,
                  hintText: 'Enter your phone',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (v) => v!.isEmpty ? 'Phone required' : null,
                  theme: theme,
                ),
                const SizedBox(height: 20),
                _buildLabel('Region', theme),
                _buildLocationDropdowns(theme),
                const SizedBox(height: 20),
                _buildLabel('Detailed Address / Landmark', theme),
                _buildTextField(
                  controller: _detailedAddressController,
                  hintText: 'e.g., Near Kimironko Market, House #12',
                  icon: Icons.location_on_outlined,
                  maxLines: 2,
                  validator: (v) => v!.isEmpty ? 'Address required' : null,
                  theme: theme,
                ),
                const SizedBox(height: 12),
                _buildLocationStatus(),
                const SizedBox(height: 32),
                _buildOrderSummary(totalPrice, theme),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF7A00), Color(0xFFFF008A)],
                      ),
                    ),
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submitOrder,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Komeza Ubwishyu',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900, fontSize: 16)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationDropdowns(ThemeData theme) {
    return Column(
      children: [
        DropdownButtonFormField<String>(
          initialValue: _selectedProvince,
          decoration: _inputDecoration('Province', Icons.map_outlined, theme),
          items: _districts.keys
              .map((p) => DropdownMenuItem(value: p, child: Text(p)))
              .toList(),
          onChanged: (v) => setState(() {
            _selectedProvince = v;
            _selectedDistrict = null;
            _selectedSector = null;
          }),
        ),
        if (_selectedProvince != null) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedDistrict,
            decoration: _inputDecoration(
                'District', Icons.location_city_rounded, theme),
            items: _districts[_selectedProvince]!
                .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                .toList(),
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
            validator: (v) => null, // Optional for now
            onChanged: (v) => _selectedSector = v,
          ),
        ],
      ],
    );
  }

  InputDecoration _inputDecoration(
      String label, IconData icon, ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    );
  }

  Widget _buildLocationStatus() {
    if (_currentPosition != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.gps_fixed, color: Colors.green, size: 16),
            SizedBox(width: 8),
            Text('GPS Position Locked',
                style: TextStyle(
                    color: Colors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }
    return TextButton.icon(
      onPressed: _getCurrentLocation,
      icon: const Icon(Icons.my_location, size: 16),
      label: const Text('Enable GPS for precision',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildOrderSummary(double total, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border:
            Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          _buildSummaryRow(
              'Price', '${widget.product.price.toStringAsFixed(0)} RWF'),
          _buildSummaryRow('Quantity', 'x${widget.quantity}'),
          if (widget.selectedSize != null)
            _buildSummaryRow('Size', widget.selectedSize!),
          _buildSummaryRow('Delivery', widget.deliveryChoice ?? 'Not specified'),
          const Divider(height: 24),
          _buildSummaryRow('Total', '${total.toStringAsFixed(0)} RWF',
              isTotal: true),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isTotal = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                fontWeight: isTotal ? FontWeight.w900 : FontWeight.w600,
                fontSize: isTotal ? 16 : 14)),
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: isTotal ? 18 : 14,
                color: isTotal ? const Color(0xFFFF008A) : null)),
      ],
    );
  }

  Widget _buildProductSummary(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              image: DecorationImage(
                  image: NetworkImage(widget.selectedImage ??
                      (widget.product.images.isNotEmpty
                          ? widget.product.images[0]
                          : '')),
                  fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 4),
                Text('Qty: ${widget.quantity}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String label, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(label,
          style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: theme.colorScheme.onSurface)),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required ThemeData theme,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: Icon(icon, size: 20),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
      ),
    );
  }
}

