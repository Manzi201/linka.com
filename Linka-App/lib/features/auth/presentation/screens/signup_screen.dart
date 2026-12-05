import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../../features/auth/auth_error_helper.dart';
import '../../../../features/auth/data/auth_repository.dart';
import '../../../../shared/widgets/linka_logo.dart';
import '../../../../core/widgets/linka_back_button.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../shared/widgets/auth_background.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();

  DateTime? _selectedDate;
  String? _selectedGender;

  int _currentStep = 0;
  final int _totalSteps = 6;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String t(String key) =>
      AppTranslations.translate(ref.read(languageProvider), key);

  void _nextStep() {
    if (_currentStep == 0 &&
        (_firstNameController.text.isEmpty ||
            _lastNameController.text.isEmpty)) {
      _showError('Please enter your first and last name');
      return;
    }
    if (_currentStep == 1 && _selectedDate == null) {
      _showError('Please select your birthdate');
      return;
    }
    if (_currentStep == 2 && _selectedGender == null) {
      _showError('Please select your gender');
      return;
    }
    if (_currentStep == 3 && _phoneController.text.isEmpty) {
      _showError('Please enter your phone number');
      return;
    }
    if (_currentStep == 4 && _emailController.text.isEmpty) {
      _showError('Please enter your email');
      return;
    }

    setState(() {
      _currentStep++;
    });
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _previousStep() {
    setState(() {
      _currentStep--;
    });
  }

  void _signup() async {
    if (_passwordController.text.isEmpty ||
        _confirmPasswordController.text.isEmpty) {
      _showError('Please enter a password');
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      _showError('Passwords do not match');
      return;
    }

    if (_passwordController.text.length < 6) {
      _showError('Password must be at least 6 characters');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final username =
          '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}';
      final response = await ref.read(authRepositoryProvider).signUp(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
            username: username,
            phone: _phoneController.text.trim(),
            gender: _selectedGender,
            birthdate: _selectedDate?.toIso8601String(),
          );
      if (!mounted) return;

      if (response.session != null) {
        Navigator.pop(context);
        return;
      }

      setState(() => _currentStep = 6);
    } catch (e) {
      if (mounted) _showError(authFriendlyError(e.toString()));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).colorScheme.primary,
              onPrimary: Colors.white,
              onSurface: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(languageProvider);
    String tr(String key) => AppTranslations.translate(currentLang, key);
    final theme = Theme.of(context);

    return AuthBackground(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  LinkaBackButton(
                    onPressed: () {
                      if (_currentStep > 0 && _currentStep < 6) {
                        _previousStep();
                      } else {
                        Navigator.pop(context);
                      }
                    },
                  ),
                  const Spacer(),
                  const LinkaLogo(size: 44, useImage: true),
                  const SizedBox(width: 48),
                  const Spacer(),
                ],
              ),
            ),
            if (_currentStep < 6)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: (_currentStep + 1) / _totalSteps,
                    backgroundColor:
                        theme.colorScheme.primary.withValues(alpha: 0.1),
                    valueColor: AlwaysStoppedAnimation<Color>(
                        theme.colorScheme.primary),
                    minHeight: 4,
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) {
                    return FadeTransition(opacity: animation, child: child);
                  },
                  child: _buildStepContent(tr),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildActionButton(theme, tr),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepContent(String Function(String) tr) {
    final theme = Theme.of(context);
    switch (_currentStep) {
      case 0:
        return Column(
          key: const ValueKey(0),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Text(tr('tell_name_q'),
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5)),
            const SizedBox(height: 12),
            Text(tr('name_official_desc'),
                style: TextStyle(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.5)),
            const SizedBox(height: 48),
            _buildModernTextField(
              controller: _firstNameController,
              label: tr('first_name'),
              hint: 'Manzi',
              icon: Icons.person_rounded,
            ),
            const SizedBox(height: 20),
            _buildModernTextField(
              controller: _lastNameController,
              label: tr('last_name'),
              hint: 'K Gad',
              icon: Icons.person_outline_rounded,
            ),
            const SizedBox(height: 48),

            // Social Sign Up Section
            Row(
              children: [
                Expanded(
                    child: Divider(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.1))),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    tr('or_continue_with').toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                    ),
                  ),
                ),
                Expanded(
                    child: Divider(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.1))),
              ],
            ),
            const SizedBox(height: 32),

            _buildGoogleButton(theme, tr),
          ],
        );
      case 1:
        return Column(
          key: const ValueKey(1),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Text(tr('tell_birthdate_q'),
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5)),
            const SizedBox(height: 48),
            GestureDetector(
              onTap: () => _selectDate(context),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: theme.brightness == Brightness.dark ? 0.3 : 1.0),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.1)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.cake_rounded,
                        color: theme.colorScheme.primary, size: 24),
                    const SizedBox(width: 16),
                    Text(
                      _selectedDate == null
                          ? tr('select_birthday')
                          : '${_selectedDate!.day} / ${_selectedDate!.month} / ${_selectedDate!.year}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _selectedDate == null
                            ? Colors.grey
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      case 2:
        return Column(
          key: const ValueKey(2),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Text(tr('tell_gender_q'),
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5)),
            const SizedBox(height: 48),
            _buildGenderOption(tr('male'), 'Male', Icons.male_rounded),
            const SizedBox(height: 16),
            _buildGenderOption(tr('female'), 'Female', Icons.female_rounded),
            const SizedBox(height: 16),
            _buildGenderOption(
                tr('custom'), 'Custom', Icons.person_search_rounded),
          ],
        );
      case 3:
        return Column(
          key: const ValueKey(3),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Text(tr('tell_phone_q'),
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5)),
            const SizedBox(height: 12),
            Text(tr('phone_desc'),
                style: TextStyle(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.5)),
            const SizedBox(height: 48),
            _buildModernTextField(
              controller: _phoneController,
              label: tr('phone_number'),
              hint: '+250 780 000 000',
              icon: Icons.phone_android_rounded,
              keyboardType: TextInputType.phone,
            ),
          ],
        );
      case 4:
        return Column(
          key: const ValueKey(4),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Text(tr('enter_email'),
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5)),
            const SizedBox(height: 48),
            _buildModernTextField(
              controller: _emailController,
              label: tr('email'),
              hint: 'example@linka.com',
              icon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        );
      case 5:
        return Column(
          key: const ValueKey(5),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Text(tr('create_password'),
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5)),
            const SizedBox(height: 12),
            Text(tr('password_security_desc'),
                style: TextStyle(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.5)),
            const SizedBox(height: 48),
            _buildModernTextField(
              controller: _passwordController,
              label: tr('password'),
              hint: '••••••••',
              icon: Icons.lock_person_rounded,
              isPassword: true,
              obscureText: _obscurePassword,
              onTogglePassword: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
            const SizedBox(height: 20),
            _buildModernTextField(
              controller: _confirmPasswordController,
              label: tr('confirm_password'),
              hint: '••••••••',
              icon: Icons.lock_reset_rounded,
              isPassword: true,
              obscureText: _obscureConfirmPassword,
              onTogglePassword: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword),
            ),
          ],
        );
      case 6:
        return Column(
          key: const ValueKey(6),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),
            const Center(
              child: Icon(Icons.mark_email_read_rounded,
                  size: 80, color: Color(0xFF007AFF)),
            ),
            const SizedBox(height: 32),
            Text(tr('check_email'),
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Text(
              tr('email_confirm_desc')
                  .replaceAll('{email}', _emailController.text.trim()),
              style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 48),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      color: theme.colorScheme.primary, size: 24),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'If you don\'t see the email, please check your spam folder.',
                      style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF0056B3),
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      default:
        return const SizedBox();
    }
  }

  Widget _buildModernTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool isPassword = false,
    bool obscureText = false,
    VoidCallback? onTogglePassword,
    TextInputType? keyboardType,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: theme.colorScheme.onSurface),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
        hintText: hint,
        hintStyle: TextStyle(
            fontSize: 14,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.3)),
        prefixIcon: Icon(icon, color: theme.colorScheme.primary, size: 22),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(
                  obscureText
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  size: 20,
                ),
                onPressed: onTogglePassword,
              )
            : null,
        filled: true,
        fillColor: theme.colorScheme.surfaceContainerHighest
            .withValues(alpha: isDark ? 0.3 : 1.0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
              color: theme.colorScheme.outline.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
    );
  }

  Widget _buildGenderOption(String label, String value, IconData icon) {
    final isSelected = _selectedGender == value;
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => setState(() => _selectedGender = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.08)
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.2 : 0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline.withValues(alpha: 0.1),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                color: isSelected ? theme.colorScheme.primary : Colors.grey,
                size: 24),
            const SizedBox(width: 16),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface,
              ),
            ),
            const Spacer(),
            if (isSelected)
              Icon(Icons.check_circle_rounded,
                  color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(ThemeData theme, String Function(String) tr) {
    return SizedBox(
      height: 60,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () {
          if (_currentStep == 6) {
            Navigator.pop(context);
          } else if (_currentStep < 5) {
            _nextStep();
          } else {
            _signup();
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
        ),
        child: Text(
          (_currentStep == 6
                  ? tr('sign_in')
                  : (_currentStep < 5 ? tr('next') : tr('finish_sign_up')))
              .toUpperCase(),
          style: const TextStyle(
              fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
        ),
      ),
    );
  }

  Widget _buildGoogleButton(ThemeData theme, String Function(String) tr) {
    final isDark = theme.brightness == Brightness.dark;
    return GestureDetector(
      onTap: () async {
        setState(() => _isLoading = true);
        try {
          await ref.read(authRepositoryProvider).signInWithGoogle();
          if (mounted) Navigator.pop(context);
        } on GoogleSignInCancelledException {
          // User cancelled sign in; ignore.
        } on GoogleSignInException catch (e) {
          if (mounted) {
            _showError('Google Signup failed: ${e.message}');
          }
        } catch (e) {
          if (mounted) {
            final error = e.toString().toLowerCase();
            if (!error.contains('aborted') && !error.contains('canceled')) {
              _showError('Google Signup failed: $e');
            }
          }
        } finally {
          if (mounted) setState(() => _isLoading = false);
        }
      },
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.1)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.network(
              'https://www.vectorlogo.zone/logos/google/google-icon.svg',
              height: 24,
            ),
            const SizedBox(width: 16),
            Text(
              tr('sign_up_google'), // Use tr for translation
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
