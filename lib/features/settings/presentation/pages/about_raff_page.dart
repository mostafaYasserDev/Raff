import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/widgets/raff_logo.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/features/settings/presentation/pages/privacy_policy_page.dart';
import 'package:raff/features/settings/presentation/pages/settings_common_widgets.dart';

/// About Raff Subpage (v0.0.3-beta).
class AboutRaffPage extends StatelessWidget {
  const AboutRaffPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isAr = s.isArabic;
    final theme = Theme.of(context);

    final highlights = isAr
        ? const [
            (
              Icons.menu_book_rounded,
              Color(0xFF8C5D3B),
              'صيغ الكتب المتعدّدة',
              'PDF وEPUB وDOCX (قراءة) وTXT وMarkdown وFB2 وCBZ.',
            ),
            (
              Icons.auto_awesome_outlined,
              Color(0xFF5A56D6),
              'التظليل الذكي وبطاقات الاقتباس',
              'ممحاة كلمةً بكلمة، نقر مزدوج للتظليل، قصاصة ورقية، وOCR عربي أوفلاين («ورقة»).',
            ),
            (
              Icons.sync_lock_rounded,
              Color(0xFF3A79B8),
              'أمان ومزامنة Zero-Knowledge',
              'نسخ مشفّر (.raff v2) بـ Argon2id + XChaCha20 ومزامنة Cloudflare اختيارية بـ QR.',
            ),
            (
              Icons.language_rounded,
              Color(0xFF317852),
              '8 لغات وتجربة هادئة',
              'العربية، الإنجليزية، الألمانية، الفرنسية، الإسبانية، التركية، الإندونيسية، والبرتغالية.',
            ),
          ]
        : const [
            (
              Icons.menu_book_rounded,
              Color(0xFF8C5D3B),
              'Multi-Format Books',
              'PDF, EPUB, read-only DOCX, TXT, Markdown, FB2, and CBZ.',
            ),
            (
              Icons.auto_awesome_outlined,
              Color(0xFF5A56D6),
              'Smart Highlights & Quote Studio',
              'Word-by-word eraser, double-tap highlight, paper clips, and offline Waraqa OCR.',
            ),
            (
              Icons.sync_lock_rounded,
              Color(0xFF3A79B8),
              'Zero-Knowledge Security & Sync',
              'Encrypted .raff v2 backups (Argon2id + XChaCha20) and optional Cloudflare QR sync.',
            ),
            (
              Icons.language_rounded,
              Color(0xFF317852),
              '8 Languages & Calm UX',
              'Arabic, English, German, French, Spanish, Turkish, Indonesian, and Portuguese.',
            ),
          ];

    return SettingsSubPageScaffold(
      title: s.catAbout,
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              children: [
                const RaffLogo(size: 46),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isAr ? 'الإصدار التجريبي • v0.0.3' : 'Beta • v0.0.3',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        InsetGroupedCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                s.aboutDescription,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
              ),
            ),
            const Divider(height: 1, indent: 14, endIndent: 14),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                isAr
                    ? 'قراءة النصوص العربية أوفلاين مدعومة بمحرّك «ورقة» (ieasybooks/waraqa) برخصة Apache-2.0.'
                    : 'Offline Arabic OCR is powered by Waraqa (ieasybooks/waraqa) under the Apache-2.0 license.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 2, 4, 8),
          child: Text(
            isAr ? 'أبرز مميزات الإصدار' : 'Highlights',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        InsetGroupedCard(
          children: [
            for (var i = 0; i < highlights.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SquircleIconBadge(
                      icon: highlights[i].$1,
                      color: highlights[i].$2,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            highlights[i].$3,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            highlights[i].$4,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < highlights.length - 1)
                const Divider(height: 1, indent: 58, endIndent: 14),
            ],
          ],
        ),
        const SizedBox(height: 14),
        InsetGroupedCard(
          children: [
            InsetGroupedTile(
              leading: const SquircleIconBadge(
                icon: Icons.privacy_tip_outlined,
                color: Color(0xFF317852),
                size: 32,
              ),
              title: Text(isAr ? 'سياسة الخصوصية' : 'Privacy Policy'),
              subtitle: Text(
                isAr
                    ? 'اطّلع على تفاصيل حماية بياناتك أوفلاين'
                    : 'How Raff keeps your data private & offline',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()),
                );
              },
            ),
            const Divider(height: 1, indent: 58, endIndent: 14),
            InsetGroupedTile(
              leading: const SquircleIconBadge(
                icon: Icons.public_rounded,
                color: Color(0xFF3A79B8),
                size: 32,
              ),
              title: Text(isAr ? 'الموقع الرسمي' : 'Official Website'),
              subtitle: const Text('raffapp.pages.dev'),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => openRaffExternalUrl(context, kRaffWebsiteUrl),
            ),
            const Divider(height: 1, indent: 58, endIndent: 14),
            InsetGroupedTile(
              leading: const SquircleIconBadge(
                icon: Icons.code_rounded,
                color: Color(0xFF6B6560),
                size: 32,
              ),
              title: const Text('GitHub'),
              subtitle: const Text('mostafaYasserDev/Raff'),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => openRaffExternalUrl(context, kRaffGithubUrl),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SoftActionButton(
          label: s.supportRaff,
          icon: Icons.favorite_rounded,
          filled: true,
          padding: const EdgeInsets.symmetric(vertical: 13),
          onPressed: () => openRaffSupportSite(context),
        ),
      ],
    );
  }
}
