# LeetTrack

Private LeetCode daily progress tracker for a **50-member friend cohort**, built with **Flutter (Material 3)**, **Firebase Auth & Cloud Firestore**, **Riverpod**, **fl_chart**, and a **Discord-inspired dark purple UI**.

---

## Folder Structure

```text
lib/
├── firebase_options.dart         # Generated via `flutterfire configure`
├── main.dart                     # App entry, ThemeMode, AuthGate
├── theme/
│   └── app_theme.dart            # Discord dark/light palette, ThemeExtension, Material 3 themes
├── models/
│   ├── checklist_item.dart       # Saved future questions model
│   ├── cohort_config.dart        # app_config/cohort model
│   ├── solved_question.dart      # solved_questions subcollection model
│   └── user_profile.dart         # users/{uid} model + presence/effective metrics
├── utils/
│   ├── invite_code_generator.dart# 6-char uppercase code excluding 0, O, 1, I
│   ├── report_formatter.dart     # Discord leaderboard markdown + CSV exporter
│   ├── streak_calculator.dart    # Calendar-date streak & backdated recomputation
│   └── week_helper.dart          # Local YYYY-MM-DD & ISO week YYYY-Www helpers
├── services/
│   └── firebase_service.dart     # Google Auth, invite-code & first-admin transactions, logs & admin ops
├── providers/
│   └── app_providers.dart        # Riverpod streams & persisted ThemeModeNotifier
├── widgets/
│   ├── discord_card.dart         # Cards, channel AppBar, section headers, skeletons
│   ├── log_question_sheet.dart   # Bottom sheet to log daily solved problems
│   ├── member_profile_sheet.dart # Discord profile banner sheet + Admin Inspector
│   ├── presence_avatar.dart      # Purple-gradient initials + 2.5px cutout status dot
│   ├── role_badge.dart           # ADMIN, streak, and Easy/Medium/Hard pills
│   └── weekly_bar_chart.dart     # Mon–Sun fl_chart bar graph
└── screens/
    ├── admin_screen.dart         # # admin-console (KPIs, directory, cohort ops, export)
    ├── auth_screen.dart          # Google Sign-In
    ├── checklist_screen.dart     # # checklist (saved problems + one-tap log flow)
    ├── dashboard_screen.dart     # # dashboard (streak banner, progress, chart, feed)
    ├── friends_screen.dart       # # squad-50 (grouped leaderboard + search/sort)
    ├── invite_gate_screen.dart   # First-time squad creation (Admin) or Invite Code gate
    ├── main_shell.dart           # Docked #1E1F22 Bottom Nav (conditional Admin tab)
    └── profile_screen.dart       # # profile (Discord banner, theme toggle, logout)
```

---

## Firebase Setup Instructions

### 1. Configure FlutterFire
```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

### 2. Enable Firebase Services
In the **Firebase Console**:
1. **Authentication → Sign-in method:** Enable **Google**.
2. **Android SHA-1 (required for Google Sign-In on Android):** Add your debug/release SHA-1 fingerprint under **Project Settings → Your Android app (`com.leettrack.leettrack`)**, then re-run `flutterfire configure`.
3. **Cloud Firestore:** Create a Firestore database in production mode.

### 3. Deploy Firestore Security Rules
```bash
firebase deploy --only firestore:rules --project=YOUR_FIREBASE_PROJECT_ID
```

### 4. First-Time Cohort & Admin Setup
Sign in with Google and complete **Create Squad & Become Admin** directly in the app (or create `app_config/cohort` manually in Firestore).

---

## Running & Testing

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```
