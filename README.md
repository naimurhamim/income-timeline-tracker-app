<div align="center">

<img src="assets/images/app_icon.png" alt="H-AssetFlow Logo" width="110" height="110" style="border-radius: 24px;" />

# H-AssetFlow

### *Personal Assets, Income Timeline & Liquid Cash — Private & Offline-First*

> **Track upcoming & received income, principal investments with maturity alerts, and ready-to-spend cash accounts in one Obsidian-Mint & Cream-Forest glassmorphic workspace.**

[![Made by](https://img.shields.io/badge/Made%20by-Naimur%20Rashid-14452F?style=flat-square)](https://github.com/naimurhamim)
[![Version](https://img.shields.io/badge/Version-3.1.3-2EBD73?style=flat-square)](https://github.com/naimurhamim/income-timeline-tracker-app/releases/latest)
[![License](https://img.shields.io/badge/License-MIT-green?style=flat-square)](#)
[![Dart](https://img.shields.io/badge/Dart-3.0+-0175C2?style=flat-square)](#)
[![Flutter](https://img.shields.io/badge/Flutter-Stable-02569B?style=flat-square)](#)

<br/>

[![Download APK](https://img.shields.io/badge/Download-H--AssetFlow%20APK-14452F?style=for-the-badge&logo=android)](https://github.com/naimurhamim/income-timeline-tracker-app/releases/latest)

</div>

---

## 📌 Project Overview

**H-AssetFlow** is a privacy-first personal wealth and income timeline application built with Flutter — designed for people who don't want the friction of logging every daily coffee expense, yet still want total clarity over **where their wealth sits** and **when returns are arriving**.

1. **Income Timeline (`Entries`):** Forecast upcoming interest, dividends, salary, rent, or custom income streams across a clean timeline with smart recurring projections (`Monthly`, `Quarterly`, `Half-Yearly`, `Yearly`).
2. **Assets Hub (`Investments` + `Cash`):** Manage principal investments (`FD`, `Savings`, `Gold`, `Pension`, `DPS`, `Bond`, `Property`, `Stock`, or custom types) with optional **Validity / Maturity Dates**, alongside ready cash accounts (`Bank`, `bKash`, `Nagad`, `Rocket`, `Cash`, `Card`, or custom) with instant `+/-` calculator balance updates.
3. **Private Local-First Storage + Silent Google Drive Sync:** Data always lives in on-device SQLite (`money_tracker.db`), with optional one-click backup and hidden startup reconciliation inside your own private Google Drive (`appDataFolder`) — plus portable JSON Export / Merge / Replace.

---

## ✨ Key Features

| Feature | Description |
|---|---|
| 💎 **Unified Assets Hub** | View **Total Assets (`Investments + Cash`)** across Dashboard, Assets, and Summary, with interactive allocation donuts and type filters. |
| 🧮 **One-Tap `+/-` Cash Balances** | Adjust liquid balances (`Bank`, `bKash`, `Nagad`, `Cash`) using the built-in calculator keyboard with confirmation dialog — zero daily expense clutter. |
| ⏳ **Investment Maturity Reminders** | Add optional **Validity / Maturity Dates** with status badges (`Valid till`, `Matures in Xd`, `Matures today`, `Matured`) and automatic **30d / 7d / maturity-day** alerts. |
| 🔄 **Smart Recurring Timeline** | Clamped month-end recurring dates (`Jan 31 → Feb 28/29`), 3-month & yearly forecasts, and swipe actions to **Mark Received**, **Edit**, or **Delete**. |
| 🔔 **Reliable Custom Alarms** | Customize your exact reminder time for both upcoming income (7d, 3d, due day) and investment maturity alerts, with in-app bell badges. |
| ☁️ **Hidden Google Drive Sync & JSON** | Existing signed-in users reconcile silently on startup; new users keep 100% local privacy with an optional non-intrusive backup reminder and offline `.json` export/import. |
| 🚀 **In-App Auto-Updater & Shorebird OTA** | Checks GitHub Releases on launch, previews **What's New**, downloads and installs release APKs directly inside the app, and supports silent Shorebird OTA Dart patches. |
| 🔒 **PIN & Biometric Auto-Lock** | Protects financial records with 4-digit PIN + fingerprint unlock, automatically re-locking when returning from the background. |
| 🎨 **Obsidian-Mint & Cream-Forest UI** | Adaptive Light & Dark glassmorphism themes, smooth `flutter_animate` transitions, and multi-currency formatting (`BDT`, `USD`, `EUR`, `GBP`, `INR`, `SAR`, `AED`). |

---

## 🎬 App Walkthrough & Screenshots

### 🔐 PIN & Biometric App Lock

Enable a **4-digit PIN** and optional **Fingerprint** lock from Settings. H-AssetFlow automatically locks when placed in the background so sensitive balances stay protected.

| PIN Lock Screen | Security Settings |
|---|---|
| ![PIN Lock](assets/Screenshots/pin_lock.jpg) | ![Security](assets/Screenshots/settings_security.jpg) |

---

### 🏠 Dashboard & Monthly Cashflow

See **Total Assets (`Invested + Cash`)**, **This Month** expected vs **Received** totals, next upcoming countdown, and unified notification bell alerts in Light and Dark themes.

| Dashboard (Light Mode) | Dashboard (Dark Mode) |
|---|---|
| ![Dashboard Light](assets/Screenshots/dashboard_light.jpg) | ![Dashboard Dark](assets/Screenshots/dashboard_dark.jpg) |

---

### ➕ Add Entries & Smart Recurrence

Create one-time or recurring receivables (`Monthly`, `Quarterly`, `Half-Yearly`, `Yearly`) with optional expiry dates and priority tags.

| Add Entry — Top Section | Add Entry — Bottom Section |
|---|---|
| ![Add Entry Top](assets/Screenshots/add_entry_top.jpg) | ![Add Entry Bottom](assets/Screenshots/add_entry_bottom.jpg) |

---

### 📋 Income Timeline (`Upcoming` & `Received`)

Swipe right to **Mark Received**, or swipe left to **Edit** or **Delete**. Dashboard and Summary calculations remain accurate even while filtering or searching entries.

| Upcoming Entries | Received Entries |
|---|---|
| ![Upcoming](assets/Screenshots/entries_upcoming.jpg) | ![Received](assets/Screenshots/entries_received.jpg) |

---

### 📊 Yearly Summary & Analytics

Track yearly projected vs received totals, **Assets Overview (Invested + Cash)**, category share donuts, and accurate monthly breakdowns based on collected dates.

| Summary & Analytics |
|---|
| ![Summary](assets/Screenshots/summary.jpg) |

---

### ⚙️ Settings, Backups & Auto-Updates

Configure custom alert times, switch Light/Dark themes and currencies, manage categories, run Google Drive or JSON backups, and check GitHub releases directly inside Settings.

| Settings (Top) | Settings (Bottom) |
|---|---|
| ![Settings Top](assets/Screenshots/settings_top.jpg) | ![Settings Bottom](assets/Screenshots/settings_bottom.jpg) |

---

## 🛠️ Tech Stack

| Component | Technology |
|---|---|
| **Framework & Language** | Flutter & Dart (SDK `^3.11.4`) |
| **State Management** | `provider` |
| **Local Storage** | SQLite (`sqflite` + `sqflite_common_ffi`, schema v6) |
| **Cloud Sync** | Private Google Drive `appDataFolder` REST v3 (`google_sign_in`, `http`) |
| **Notifications & Security** | `flutter_local_notifications`, `timezone`, `local_auth` |
| **Charts & Motion** | `flutter_animate`, `flutter_slidable`, Custom Canvas Charts |

---

## 🚀 Getting Started

### 1. Prerequisites
- Flutter SDK (stable channel)
- Android Studio / VS Code

### 2. Installation & Testing
```powershell
# Clone the repository
git clone https://github.com/naimurhamim/income-timeline-tracker-app.git
cd income-timeline-tracker-app

# Install dependencies
flutter pub get

# Analyze & run tests
flutter analyze
flutter test

# Run in debug mode
flutter run
```

### 3. Building for Production
```powershell
# Standard Flutter release APK
flutter build apk --release

# Shorebird OTA-enabled release APK & silent Dart patches
shorebird release android --artifact=apk --flutter-version=3.41.6
shorebird patch android
```

---

## 📁 Repository Structure

```text
H-AssetFlow/
├── android/                          # Android native config & Gradle build
├── assets/                           # Custom Obsidian-Mint logo, images & screenshots
├── lib/
│   ├── data/                         # Repository interfaces & deduplicating merge logic
│   ├── database/                     # Local SQLite database (v6) & migrations
│   ├── models/                       # Entry, Category, Investment, Wallet, BackupPayload (v5)
│   ├── providers/                    # Account, Entry, Investment, Wallet, Update, Notification
│   ├── screens/                      # Dashboard, Entries, Assets Hub, Summary, Settings, Lock
│   ├── services/                     # Google Drive REST sync, Notifications, Auth, Update, JSON
│   ├── theme/                        # Obsidian-Mint & Cream-Forest colors & glass tokens
│   └── widgets/                      # Calculator keyboard, glass surfaces, charts & tiles
├── test/                             # Unit & widget tests (investment, backup, update, app)
├── pubspec.yaml                      # H-AssetFlow v3.1.3+13 configuration
├── shorebird.yaml                    # Shorebird OTA app configuration
└── README.md                         # Project documentation
```

---

## 👨‍💻 Author

**MD Naimur Rashid (Hamim)**
- 🌐 **Website:** [naimurrashid.dev](https://naimurrashid.dev/)
- 💼 **LinkedIn:** [md-naimur-rashid](https://www.linkedin.com/in/md-naimur-rashid/)
- 🐙 **GitHub:** [@naimurhamim](https://github.com/naimurhamim)

---
*Built with clean offline-first architecture, thoughtful UX, and personal finance privacy at heart.*
