import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../../core/widgets/linka_back_button.dart';

class AboutLinkaScreen extends ConsumerWidget {
  const AboutLinkaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentLang = ref.watch(languageProvider);

    String t(String key) => AppTranslations.translate(currentLang, key);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        leading: const LinkaBackButton(),
        title: Text(
          t('about_linka'),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Column(
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF6366F1), Color(0xFFFF008A)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF008A).withValues(alpha: 0.2),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(20),
                    child: const Icon(Icons.stars_rounded,
                        color: Colors.white, size: 60),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Linka',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1),
                  ),
                  Text(
                    '${t('version')} 2.0.1 (Premium)',
                    style: TextStyle(
                      fontSize: 14,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 48),
            _buildSection(
              theme,
              title: t('vision_mission'),
              content: t('vision_desc'),
            ),
            const SizedBox(height: 32),
            _buildSection(
              theme,
              title: t('what_linka_does'),
              content: t('features_desc'),
            ),
            const SizedBox(height: 32),
            _buildSection(
              theme,
              title: t('terms_service'),
              isTerms: true,
              content: t('terms_desc'),
            ),
            const SizedBox(height: 40),
            Center(
              child: Text(
                '© 2026 Linka Inc. All Rights Reserved.',
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(ThemeData theme,
      {required String title, required String content, bool isTerms = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
              fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.5),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isTerms
                ? theme.colorScheme.primary.withValues(alpha: 0.03)
                : theme.colorScheme.onSurface.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(20),
            border: isTerms
                ? Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1))
                : null,
          ),
          child: Text(
            content,
            style: TextStyle(
              fontSize: 14,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
              height: 1.6,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

