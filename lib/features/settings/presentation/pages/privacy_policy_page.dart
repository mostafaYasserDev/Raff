import 'package:flutter/material.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/features/settings/presentation/pages/settings_common_widgets.dart';

/// In-app Privacy Policy page mirroring `site/privacy.html` (100% offline).
class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isAr = s.isArabic;
    final theme = Theme.of(context);

    final sections = isAr
        ? const [
            (
              Icons.visibility_off_outlined,
              Color(0xFF317852),
              '1. لا جمع للبيانات ولا تتبّع',
              'لا يجمع «رفّ» أي بيانات شخصية، ولا يحتوي على أي إعلانات أو حزم تحليلات أو أدوات تتبّع أو إذن AD_ID. كتبك وتظليلاتك وإحصاءاتك تبقى لك وحدك.',
            ),
            (
              Icons.storage_rounded,
              Color(0xFF8C5D3B),
              '2. التخزين المحلي وصيغ الكتب المتعدّدة',
              'تُحفظ جميع بياناتك — الكتب (PDF وEPUB وDOCX وTXT وMD وFB2 وCBZ)، الرفوف، العلامات المرجعية، التظليلات، الملاحظات، وإحصاءات القراءة — محليًا على جهازك فقط.',
            ),
            (
              Icons.document_scanner_outlined,
              Color(0xFF5A56D6),
              '3. OCR عربي أوفلاين (محرّك «ورقة»)',
              'معالجة الصور وتحويلها إلى نص تتم 100% على معالج جهازك دون إرسال أي صورة للإنترنت. يُستخدم الإنترنت مرةً واحدة فقط لتنزيل النموذج الموثّق ببصمة SHA-256.',
            ),
            (
              Icons.lock_outline_rounded,
              Color(0xFF3A79B8),
              '4. النسخ المشفّر والمزامنة الاختيارية',
              'تُشفَّر نسخ .raff v2 محليًا عبر Argon2id وXChaCha20-Poly1305 مع حماية كاملة للترويسة (AAD). والمزامنة السحابية الاختيارية (Cloudflare Zero-Knowledge) لا تخزّن سوى كتلة مشفّرة لا يستطيع أحد قراءتها سواك.',
            ),
            (
              Icons.admin_panel_settings_outlined,
              Color(0xFFC96F3B),
              '5. الأذونات في نظام Android',
              '• الإنترنت (INTERNET): لتنزيل نموذج OCR أو المزامنة الاختيارية فقط.\n• الملفات والمجلدات: لفحص مجلدات الكتب التي تختارها أنت وتنظيمها محليًا.\n• إبقاء الشاشة مضاءة: أثناء القراءة فقط.',
            ),
          ]
        : const [
            (
              Icons.visibility_off_outlined,
              Color(0xFF317852),
              '1. Zero Data Collection & Tracking',
              'Raff collects no personal data and includes no ads, analytics SDKs, telemetry, or AD_ID permission. Your books, highlights, and stats remain yours alone.',
            ),
            (
              Icons.storage_rounded,
              Color(0xFF8C5D3B),
              '2. Local Storage & Multi-Format Books',
              'All your data — books (PDF, EPUB, DOCX, TXT, MD, FB2, CBZ), shelves, bookmarks, highlights, notes, and calm reading stats — is stored strictly on your device.',
            ),
            (
              Icons.document_scanner_outlined,
              Color(0xFF5A56D6),
              '3. Offline Arabic OCR (Waraqa Engine)',
              'Image-to-text recognition runs 100% on your device without sending any image online. Internet is used once only if you choose to download the SHA-256 verified model.',
            ),
            (
              Icons.lock_outline_rounded,
              Color(0xFF3A79B8),
              '4. Encrypted Backups & Optional Sync',
              '.raff v2 backups are encrypted locally with Argon2id + XChaCha20-Poly1305 and authenticated headers (AAD). Optional Cloudflare Zero-Knowledge sync stores only an opaque encrypted blob.',
            ),
            (
              Icons.admin_panel_settings_outlined,
              Color(0xFFC96F3B),
              '5. Android Permissions',
              '• INTERNET: used only for downloading the OCR model or optional cloud sync.\n• Storage / All files: used locally only to scan and organize book folders you choose.\n• Wakelock: keeps the screen awake during reading only.',
            ),
          ];

    return SettingsSubPageScaffold(
      title: isAr ? 'سياسة الخصوصية' : 'Privacy Policy',
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 2, 4, 12),
          child: Text(
            isAr
                ? 'آخر تحديث: 31 ديسمبر 2026 • الإصدار التجريبي v0.0.3'
                : 'Last updated: Dec 31, 2026 • Beta v0.0.3',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        InsetGroupedCard(
          children: [
            for (var i = 0; i < sections.length; i++) ...[
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SquircleIconBadge(
                      icon: sections[i].$1,
                      color: sections[i].$2,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sections[i].$3,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            sections[i].$4,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < sections.length - 1)
                const Divider(height: 1, indent: 58, endIndent: 14),
            ],
          ],
        ),
        const SizedBox(height: 14),
        SoftActionButton(
          label: isAr ? 'فتح النسخة على الموقع' : 'Open Web Version',
          icon: Icons.open_in_new_rounded,
          onPressed: () => openRaffExternalUrl(context, kRaffPrivacyUrl),
        ),
      ],
    );
  }
}
