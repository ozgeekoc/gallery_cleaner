# 🧹 Gallery Cleaner

A personal Android app built with Flutter for cleaning up your photo gallery — fast, local, and satisfying.

Swipe through your photos Tinder-style, mark what to delete, review before anything gets removed, and restore if you change your mind. No cloud, no backend, no ads. Just you and your camera roll.

---

## 📱 Screenshots

> _Add your own screenshots here_

---

## ✨ Features

- **Tinder-style swipe interface** — swipe left to mark for deletion, right to keep
- **Nothing deleted immediately** — photos go into a delete queue first
- **Review screen** — see a grid of everything you marked before confirming
- **Safe trash deletion** — photos are moved to the Android system trash (recoverable for 30 days), not permanently deleted
- **In-app restore** — restore individual photos or all of them directly from the app after deletion, without going to the gallery
- **Undo last swipe** — changed your mind? Tap ↩ to take back your last decision
- **Remove from queue** — tap any photo on the review screen to remove it from the delete list before confirming
- **Photo metadata** — see each photo's date, time, and folder name displayed above the card
- **Full screen viewer** — tap any card to view the photo full screen with pinch-to-zoom
- **Swipe down to close** — dismiss the full screen viewer with a downward swipe, just like YouTube
- **Session memory** — photos you already swiped (keep or delete) don't reappear in the same session
- **Fully local** — everything runs on-device, no internet connection required

---

## 🏗️ Architecture

The project is intentionally simple — no over-engineering, just three files:

```
lib/
├── main.dart                 # App entry, swipe screen, card UI, animations
├── gallery_service.dart      # Gallery access, permissions, trash API
└── confirmation_screen.dart  # Delete review, restore functionality
```

**State management:** plain `setState` — no Provider, Riverpod, or Bloc needed for an app this size.

**Layers:**
- `GalleryService` handles all `photo_manager` calls (fetch, trash, restore) and is fully separate from the UI
- The swipe screen owns the session state (current index, delete queue, undo history)
- The confirmation screen is stateless from the parent's perspective — it receives a queue and fires callbacks

---

## 🚀 Getting Started

### Prerequisites

- [Flutter SDK](https://flutter.dev/docs/get-started/install) (3.x or higher)
- Android Studio (for Android SDK)
- A physical Android device running **Android 11 (API 30) or higher**
  - The system trash API requires Android 11+
  - USB debugging enabled

### Installation

```bash
# Clone the repo
git clone https://github.com/ozgeekoc/gallery-cleaner.git
cd gallery-cleaner

# Install dependencies
flutter pub get

# Run on your connected device
flutter run
```

### First Launch

On first launch, Android will ask for photo library permission. Tap **Allow** to proceed. If you accidentally deny it, go to **Settings → Apps → Gallery Cleaner → Permissions → Photos** and enable it manually.

---

## 📦 Dependencies

| Package | Purpose |
|---|---|
| [`photo_manager`](https://pub.dev/packages/photo_manager) | Gallery access, thumbnail loading, trash/restore API |

That's it. No extra UI libraries, no state management packages, no analytics.

---

## ⚙️ Android Permissions

Declared in `AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"
    android:maxSdkVersion="32" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE"
    android:maxSdkVersion="29" />
```

---

## 🗺️ Roadmap

Planned features for future sessions:

- [ ] Random mode — shuffle photos instead of newest-first
- [ ] Folder picker — choose which albums to clean
- [ ] Filter by date range
- [ ] App icon and splash screen

---

## ⚠️ Platform Support

| Platform | Status |
|---|---|
| Android | ✅ Supported (API 30+) |
| iOS | ❌ Not implemented yet |
| Web / Desktop | ❌ Not planned |

---

## 📄 License

This project is for personal use. Feel free to fork it and adapt it for your own needs.
