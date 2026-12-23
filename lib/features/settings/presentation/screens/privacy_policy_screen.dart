import 'package:flutter/material.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';

/// In-app privacy policy (Google Play requires one inside the app as well as
/// on the store page). Keep it in step with the published web version.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const lastUpdated = '23 ديسمبر 2026';

  static const sections = <(String, String)>[
    (
      'باختصار',
      'لا يحتاج التطبيق إلى إنشاء حساب، ولا يعرض إعلانات، ولا يبيع بياناتك. سجلات عباداتك وملاحظاتك تبقى على جهازك.',
    ),
    (
      'البيانات المحفوظة على جهازك',
      'الاسم الذي تكتبه في الملف الشخصي، وسجلات الصلاة والصيام والقرآن والأذكار، والملاحظات، والإعدادات، وملفات الأذان التي تختارها. لا يرسل التطبيق هذه البيانات إلينا. قد تدخل ضمن النسخ الاحتياطي لجهازك إذا كان مفعّلًا لديك.',
    ),
    (
      'الموقع الجغرافي',
      'يُستخدم موقعك، بعد موافقتك وأثناء استخدام التطبيق فقط، لحساب مواقيت الصلاة واتجاه القبلة. يُحفظ على جهازك، وتُرسل الإحداثيات إلى خدمة تحديد العناوين في نظام التشغيل (مثل خدمات Google) لمعرفة اسم المكان. يمكنك رفض الإذن واختيار مدينتك يدويًا.',
    ),
    (
      'الإشعارات',
      'نستخدم خدمة Firebase Cloud Messaging من Google لإرسال إشعارات عامة. تعالج الخدمة معرّفًا خاصًا بتثبيت التطبيق وبيانات تقنية لازمة لتوصيل الإشعار. تنبيهات الصلاة نفسها تُجدول على جهازك.',
    ),
    (
      'الاتصال بالإنترنت',
      'عند تشغيل الإذاعات أو التلاوات أو تنزيل أصوات الأذان أو الخطوط أو محتوى المصحف، يتصل التطبيق بخوادم خارجية تقدم هذا المحتوى، وتصلها بيانات الاتصال المعتادة مثل عنوان IP.',
    ),
    (
      'حذف بياناتك',
      'يمكنك حذف سجلاتك من «إعادة ضبط» في الإعدادات. ولحذف كل بيانات التطبيق من الجهاز، امسح بيانات التطبيق من إعدادات الهاتف أو أزل التطبيق.',
    ),
    (
      'الأطفال',
      'التطبيق موجّه للجمهور العام وليس مصممًا خصيصًا للأطفال.',
    ),
    (
      'التواصل والتغييرات',
      'للاستفسار عن الخصوصية، راسلنا عبر بريد المطوّر المذكور في صفحة التطبيق على المتجر. إذا تغيّرت هذه السياسة فسنحدّث النص وتاريخه هنا.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سياسة الخصوصية')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'آخر تحديث: $lastUpdated',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          for (final (title, body) in sections) ...[
            const SizedBox(height: 18),
            Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(body, style: const TextStyle(fontSize: 13, height: 1.7)),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
