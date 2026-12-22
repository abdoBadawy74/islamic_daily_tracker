// E2E: every main user flow on a fresh install, with screenshots.
// Run:
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/app_flows_test.dart -d <device>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/prayer_tracker_widget.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/widgets/prayer_habit_grid.dart';
import 'package:islamic_daily_tracker/main.dart' as app;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'e2e_helpers.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('all main flows', (t) async {
    // Fresh database.
    await deleteDatabase(p.join(await getDatabasesPath(), AppConstants.dbName));

    app.main();
    final e2e = E2E(t, binding);
    e2e.captureErrors();

    // ---------------- launch ----------------
    final splash = await e2e.waitForHome(dismissPermissions: false);
    debugPrint('E2E splash->home: ${splash.inMilliseconds} ms');
    // The splash's own work is capped at 2.5 s (unit-tested in
    // test/features/splash_timeout_test.dart). This wall-clock bound only
    // catches a *blocked* launch (e.g. a system prompt), and leaves headroom
    // for slow simulators.
    expect(splash.inMilliseconds, lessThan(10000), reason: 'Splash must not block');

    // In-app permissions dialog: once per install.
    if (find.text('لاحقاً').evaluate().isNotEmpty) {
      await e2e.shot('permissions_dialog');
      await e2e.tapText('لاحقاً');
    }
    expect(find.text('لاحقاً'), findsNothing);
    final handled = await e2e.q(
        "SELECT value FROM app_settings WHERE key='permissions_prompt_handled'");
    expect(handled.single['value'], '1', reason: '"later" is remembered');

    // ---------------- home ----------------
    await e2e.shot('home_top');
    expect(find.byType(PrayerTrackerWidget), findsOneWidget,
        reason: 'Five daily prayers tracker is on home');
    expect(find.byTooltip('اليوم التالي').evaluate().isEmpty ||
            t.widget<IconButton>(find.ancestor(of: find.byTooltip('اليوم التالي'), matching: find.byType(IconButton)).first).onPressed == null,
        isTrue,
        reason: 'Cannot navigate into the future from today');

    // Log Fajr from the tracker.
    await e2e.tap(find.descendant(
        of: find.byType(PrayerTrackerWidget), matching: find.text('الفجر')));
    final fajr = await e2e.q(
        "SELECT state FROM prayers WHERE prayer_name='الفجر' AND date=date('now','localtime')");
    expect(fajr, isNotEmpty, reason: 'Tapping a prayer logs it');
    await e2e.shot('home_prayer_logged');
    await e2e.scroll();
    await e2e.shot('home_bottom');

    // ---------------- shortcuts ----------------
    for (final s in ['الإحصائيات', 'سجل الأيام', 'إدارة العبادات']) {
      await e2e.tapText(s, settle: 1500);
      expect(find.byType(BottomNavigationBar).hitTestable(), findsNothing,
          reason: '$s opened a new screen');
      await e2e.shot('screen_$s');
      if (s == 'الإحصائيات') {
        expect(find.textContaining('40'), findsNothing,
            reason: 'No fabricated percentages on a fresh install');
        expect(
          find.descendant(
            of: find.byType(PrayerHabitGrid),
            matching: find.byWidgetPredicate(
                (w) => w is Icon && w.icon == Icons.check && w.size == 16),
          ),
          findsOneWidget,
          reason: "Today's logged Fajr shows in the 7-day grid",
        );
        await e2e.scroll();
        await e2e.shot('screen_stats_scrolled');
      }
      await e2e.back();
    }
    await e2e.scroll(900);

    // ---------------- prayer category ----------------
    await e2e.tapText('الصلاة');
    await e2e.shot('cat_prayer');
    final plus = find.descendant(of: e2e.card('النوافل'), matching: find.byIcon(Icons.add));
    final plusBox = t.getSize(find.ancestor(of: plus, matching: find.byType(InkWell)).first);
    expect(plusBox.width >= 44 && plusBox.height >= 44, isTrue,
        reason: '+ hit target is ${plusBox.width}x${plusBox.height}');
    for (var i = 0; i < 5; i++) {
      await t.tap(plus, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 40));
    }
    await e2e.wait(1500);
    expect(await e2e.recordValue('النوافل'), 5, reason: '5 quick taps = 5');
    await e2e.tap(find.descendant(of: e2e.card('النوافل'), matching: find.byIcon(Icons.remove)));
    expect(await e2e.recordValue('النوافل'), 4);
    await e2e.tap(find.descendant(of: e2e.card('الوتر'), matching: find.byType(Checkbox)));
    expect(await e2e.recordValue('الوتر', col: 'is_completed'), 1);
    await e2e.shot('cat_prayer_logged');
    await e2e.back();

    // ---------------- quran & dhikr category ----------------
    await e2e.tapText('القرآن والذكر والدعاء');
    final qty = find.descendant(of: e2e.card('ورد القرآن'), matching: find.byIcon(Icons.edit));
    Future<void> enterQty(String v) async {
      await e2e.tap(qty);
      await t.enterText(find.byType(TextField).last, v);
      await e2e.tap(find.text('حفظ').last);
    }

    await enterQty('-5');
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'negative rejected, dialog stays');
    await e2e.shot('qty_negative_error');
    expect(await e2e.recordValue('ورد القرآن'), isNull);
    await t.enterText(find.byType(TextField).last, '٣');
    await e2e.tap(find.text('حفظ').last);
    expect(await e2e.recordValue('ورد القرآن'), 3, reason: 'Arabic-Indic digits accepted');
    await enterQty('999999');
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'huge value rejected');
    await e2e.tap(find.text('إلغاء').last);
    expect(await e2e.recordValue('ورد القرآن'), 3);

    // Editing "الدعاء" used to crash (dropdown assertion).
    await e2e.tap(find.descendant(of: e2e.card('الدعاء'), matching: find.byIcon(Icons.more_vert)));
    await e2e.tapText('تعديل');
    expect(find.text('اسم العبادة أو العادة الإيمانية *'), findsOneWidget);
    await e2e.shot('edit_dua_dialog');
    await e2e.tap(find.text('إلغاء').last);
    await e2e.back();

    // ---------------- delete a default + add a custom worship ----------------
    await e2e.tapText('الصلاة');
    await e2e.tap(find.descendant(of: e2e.card('الوتر'), matching: find.byIcon(Icons.more_vert)));
    await e2e.tapText('حذف');
    await e2e.tap(find.widgetWithText(ElevatedButton, 'حذف'));
    expect(find.text('الوتر'), findsNothing);
    await e2e.tap(find.byTooltip('إضافة عبادة'));
    await t.enterText(
        find.widgetWithText(TextFormField, 'اسم العبادة أو العادة الإيمانية *'), 'قراءة كتاب');
    // Double submit must not create two worships.
    await t.tap(find.text('إضافة').last, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 30));
    if (find.text('إضافة').evaluate().isNotEmpty) {
      await t.tap(find.text('إضافة').last, warnIfMissed: false);
    }
    await e2e.wait(1500);
    final customs = await e2e.q("SELECT id FROM worships WHERE name='قراءة كتاب'");
    expect(customs.length, 1, reason: 'Custom worship created once');
    await e2e.shot('custom_worship_added');
    await e2e.back();

    // ---------------- fasting / other ----------------
    await e2e.scroll();
    await e2e.tapText('الصيام');
    await e2e.shot('cat_fasting');
    await e2e.back();
    await e2e.tapText('عبادات أخرى');
    await e2e.shot('cat_other');
    await e2e.back();
    await e2e.scroll(900);

    // ---------------- large text ----------------
    binding.platformDispatcher.textScaleFactorTestValue = 1.4;
    await e2e.wait(1200);
    await e2e.shot('home_text_1_4x');
    await e2e.tapText('الصلاة');
    await e2e.shot('cat_prayer_text_1_4x');
    await e2e.back();
    binding.platformDispatcher.clearTextScaleFactorTestValue();
    await e2e.wait(800);

    // ---------------- settings ----------------
    await e2e.tap(find.byTooltip('الإعدادات'), settle: 1500);
    await e2e.shot('settings_1');
    for (var i = 2; i <= 4; i++) {
      await e2e.scroll(-650);
      await e2e.shot('settings_$i');
    }
    await e2e.tapText('اختيار صوت الأذان', settle: 1500);
    await e2e.shot('adhan_voice_picker');
    await e2e.back();
    await e2e.back();

    // ---------------- quran tab ----------------
    await e2e.tab('القرآن');
    await e2e.shot('quran_home');
    await t.enterText(find.byType(TextField).first, 'الإخلاص');
    await e2e.wait(800);
    await e2e.tap(find.textContaining('سُورَةُ الإخلاص').hitTestable(), settle: 1000);
    // Page 604 holds الإخلاص, الفلق and الناس. The selected surah (toolbar
    // title, audio, bookmarks) must be the one the user opened, not الناس.
    for (var i = 0; i < 20 && find.textContaining('الإخلاص').evaluate().isEmpty; i++) {
      await e2e.wait(500);
    }
    await t.tapAt(t.getCenter(find.byType(Scaffold).last));
    await e2e.wait(1000);
    await e2e.shot('surah_ikhlas_opened');
    expect(find.text('سورة الإخلاص'), findsWidgets, reason: 'Selected surah is الإخلاص');
    expect(find.text('سورة الناس'), findsNothing);
    await e2e.shot('surah_ikhlas');
    await e2e.back();
    await t.enterText(find.byType(TextField).first, '');
    await e2e.wait(500);

    await e2e.tap(find.byTooltip('بحث في آيات القرآن'), settle: 1200);
    await t.enterText(find.byType(TextField).last, 'الصلاة');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await e2e.wait(3000);
    expect(find.textContaining('لا توجد آيات'), findsNothing, reason: 'Ayah search finds الصلاة');
    await e2e.shot('ayah_search_salah');
    await e2e.back();

    // Log reading in the Quran tab -> home "ورد القرآن" agrees.
    await e2e.tapText('تسجيل قراءة', settle: 1200);
    await t.enterText(find.widgetWithText(TextFormField, 'عدد الأرباع المقروءة اليوم *'), '2');
    await e2e.tapText('تسجيل', settle: 1500);
    expect(await e2e.recordValue('ورد القرآن'), 5, reason: '3 (home) + 2 (Quran tab) = 5');
    await e2e.shot('quran_logged');

    // ---------------- azkar tab ----------------
    await e2e.tab('الأذكار والأدعية');
    await e2e.shot('azkar_home');
    await e2e.tapText('المسبحة', settle: 1200);
    final ring = find.byType(CircularProgressIndicator).first;
    for (var i = 0; i < 3; i++) {
      await t.tap(ring, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 80));
    }
    await e2e.wait(800);
    expect(find.text('3'), findsWidgets);
    await e2e.back();
    await e2e.tapText('المسبحة', settle: 1200);
    expect(find.text('3'), findsWidgets, reason: 'Tasbih count persists');
    await e2e.shot('tasbih_persisted');
    await e2e.back();
    await e2e.tapText('حصن المسلم', settle: 1500);
    await e2e.shot('hisn_almuslim');
    await e2e.back();

    // ---------------- radio ----------------
    await e2e.tab('الإذاعة');
    await e2e.shot('radio');

    // ---------------- notes ----------------
    await e2e.tab('الملاحظات');
    await e2e.shot('notes_empty');
    await e2e.tap(find.byTooltip('إضافة ملاحظة'));
    await e2e.tap(find.text('حفظ').last);
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'empty note rejected');
    await e2e.shot('note_empty_validation');
    final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    await t.enterText(fields.at(0), 'فائدة');
    await t.enterText(fields.at(1), 'محتوى الملاحظة');
    await t.tap(find.text('حفظ').last, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 30));
    await t.tap(find.text('حفظ').last, warnIfMissed: false);
    await e2e.wait(1500);
    final notes = await e2e.q("SELECT COUNT(*) c FROM notes WHERE title='فائدة'");
    expect(notes.first['c'], 1, reason: 'Double tap saves one note');
    await e2e.shot('notes_saved');
    await e2e.tab('الرئيسية');

    // ---------------- restart path keeps user data ----------------
    await DatabaseHelper().close();
    await DatabaseHelper().database;
    expect((await e2e.q("SELECT id FROM worships WHERE name='قراءة كتاب'")).length, 1,
        reason: 'Custom worship survives reopen');
    expect(await e2e.q("SELECT id FROM worships WHERE name='الوتر'"), isEmpty,
        reason: 'Deleted default stays deleted');

    e2e.expectNoErrors();
  }, timeout: const Timeout(Duration(minutes: 10)));
}
