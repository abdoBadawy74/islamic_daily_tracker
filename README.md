# Hasibu (حاسبوا)

An open-source, offline-first Islamic daily worship and self-accountability mobile application built with **Flutter** and **Riverpod**.

> *"Hold yourselves to account before you are held to account."*

---

## Features

### 1. Prayer Times, Alerts & Adhan
- **Automatic location-based prayer times** with GPS or manual city selection.
- **Pre-prayer alerts (15 min before)**: Natural Arabic voice reminders (*اقترب موعد صلاة ...*), including automatic Friday (*Jummah*) alerts.
- **Adhan intro & full Adhan playback**: Plays *حان الآن موعد صلاة ...* followed seamlessly by the selected reciter's full Adhan.
- **Built-in & online Adhan catalog**: Preview before downloading, offline playback, or add/delete custom audio from your phone.
- **Iqama alerts** after prayer time (Al-Hosary concise Iqama + custom audio support).
- **One-press volume button silence**: Stops Adhan/alerts reliably even when the screen is off or locked using Android `MediaSession` + `VolumeProvider`, `VOLUME_CHANGED_ACTION` receiver, and key-event handling.

### 2. Daily Worship Tracking (4 Categories)
- **Prayer (`الصلاة`)**: Congregation (`الصلاة في جماعة`), Takbirat al-Ihram (`تكبيرة الإحرام`), First Row (`الصف الأول`), Nawafil, Duha, Qiyam, and Witr.
- **Quran, Dhikr & Dua (`القرآن والذكر والدعاء`)**: Daily Quran reading (`ورد القرآن` checkbox), Morning/Evening/Sleep Adhkar with direct reader links, Dua, and an interactive **Electronic Tasbih** with haptic vibration.
- **Fasting (`الصيام`)**: Hijri-aware Monday & Thursday fasting, White Days (13, 14, 15 Hijri), special fasting days (Ashura, Arafah, etc.), and daily Voluntary Fasting (`صيام التطوع`) with accurate Hijri monthly counts.
- **Other Worships (`عبادات أخرى`)**: Knowledge Lesson (`درس علمي`), Charity (`الصدقة`), Hidden Good Deed (`عمل خفي`), Shuruq Sitting (`جلسة الشروق`), Time Management (`تنظيم الوقت`), Tawba (`التوبة`), Daily Reflection (`المحاسبة اليومية`), and Gratitude (`الشكر`).
- Add, edit, and delete custom worship items per category.

### 3. Quran Mushaf & Offline Tafsir Library
- **Page-accurate Madinah Mushaf** powered by `quran_library` with bookmarks, search, index, and recitation playback.
- **Offline Tafsir Library (`مكتبة التفسير`)**:
  - *Al-Muyassar fi Gharib al-Quran* (King Fahd Complex)
  - *As-Siraj fi Bayan Gharib al-Quran* (Dr. Muhammad al-Khudairi)
  - *At-Tafsir al-Muyassar* (King Fahd Complex)
  - *Al-Mukhtasar fi Tafsir al-Quran* (Tafsir Center)
  - *Al-Muharrar fi Asbab Nuzul al-Quran* (Dr. Khalid al-Muzayni)

### 4. Adhkar Books & Electronic Tasbih
- Complete offline Arabic text libraries (no bulky PDF bloat):
  - *Awrad Ahl al-Sunnah wal-Jama'ah*
  - *Mukhtasar al-Naseeha*
  - *Hisn al-Muslim*
- Dedicated daily Azkar reader with tap-to-count progression and swipe navigation.

### 5. Curated Quran Radio & Recording
- Featured live streams: **Cairo Quran Radio**, **Saudi Quran Radio**, and **Saudi Sunnah Radio (Masjid an-Nabawi)**.
- Curated list of **23 renowned reciters** and **5 Arabic Tafsir channels** (including *Ibn Kathir* and *Al-Mukhtasar*).
- Built-in live **recording with pause/resume** support.
- Favorites and instant search.

### 6. Statistics, Notes & Dual Calendar
- Clean, text-first **3-tier Statistics tab** (`عبادات مميزة`, `عبادات متوسطة`, `عبادات ضعيفة`) with period filters (Today, Last 7 Days, Last 30 Days, Custom Range).
- **Notes (`الملاحظات`)** tab for personal reflections.
- Interactive **Hijri / Gregorian dual calendar**.

---

## Download (Android)

Download the latest signed APK from [**GitHub Releases**](https://github.com/abdoBadawy74/islamic_daily_tracker/releases/latest) (64-bit Android / `arm64-v8a`).

> **Note:** Sideloaded GitHub releases may require uninstalling before switching to a future Google Play build (which clears local SQLite records).

---

## Tech Stack

- **Framework:** Flutter (Dart 3)
- **State Management:** Riverpod (`flutter_riverpod`)
- **Local Database:** SQLite (`sqflite`) with safe, non-destructive `seed_key` schema migrations
- **Audio & Radio:** `just_audio`, custom pure-Dart HLS/MPEG-TS recorder, native Android `MediaPlayer` + `MediaSession` foreground service
- **Mushaf:** `quran_library`
- **Notifications & Alarms:** Android `AlarmManager` exact alarms + `flutter_local_notifications` + Firebase Cloud Messaging
- **Icons & Splash:** `font_awesome_flutter`, `flutter_launcher_icons`, `flutter_native_splash`

---

## Getting Started (Build from Source)

```bash
# 1. Clone the repository
git clone https://github.com/abdoBadawy74/islamic_daily_tracker.git
cd islamic_daily_tracker

# 2. Install dependencies
flutter pub get

# 3. Run static analysis
dart analyze

# 4. Run on a connected device
flutter run

# 5. Build a 64-bit release APK
flutter build apk --release --target-platform android-arm64
```

### Android Release Signing (Optional)
Create `android/key.properties` (git-ignored) with your upload keystore credentials. Without it, release builds automatically fall back to the debug signing key for local testing.

---

## Project Structure

```text
lib/
├── core/            # Theme, constants, services (alarms, notifications, prayer times), shared widgets
├── data/            # SQLite database helper, models, repositories, seeded authentic Azkar & Awrad
├── features/
│   ├── azkar/       # Azkar books, readers, and electronic tasbih
│   ├── home/        # Dashboard, category screens, Hijri/Gregorian date header, prayer times banner
│   ├── notes/       # Personal notes & reflections
│   ├── quran/       # Mushaf reader, offline Tafsir library, audio playback
│   ├── radio/       # Curated live radio stations & recording
│   ├── settings/    # Location, Adhan catalog, notification toggles, privacy policy
│   ├── splash/      # Animated launch screen
│   ├── statistics/  # 3-tier commitment breakdown & calendar history
│   └── worship/     # Worship rules, CRUD dialogs, and validation
└── navigation/      # Main bottom navigation shell
```

---

## Privacy

All worship logs, prayers, notes, and tasbih counts are stored **locally on your device** in SQLite. No ads, no tracking, and no third-party analytics.
