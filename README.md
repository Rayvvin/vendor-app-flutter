# Rayvvin Merchant UK (Flutter)

Mobile & web merchant app for UK-based African & Nigerian produce and grocery shops selling on **Rayvvin** in **£ GBP**.

## Key Info for iOS TestFlight & Android Builds
- **App Display Name**: `Rayvvin Merchant`
- **iOS Bundle Identifier**: `com.rayvvin.rayvvinMerchant`
- **iOS Minimum Deployment Target**: `13.0`
- **Export Compliance**: `ITSAppUsesNonExemptEncryption = false` (already set in `ios/Runner/Info.plist`)
- **Privacy Descriptions**: Camera & Photo Library usage strings pre-configured in `ios/Runner/Info.plist`

## Quick Start

```bash
flutter pub get
```

### Run on Chrome (Web)
```bash
flutter run -d chrome --web-port 5174
```

### Build for iOS TestFlight (macOS + Xcode)
```bash
flutter pub get
cd ios && pod install && cd ..
# Open ios/Runner.xcworkspace in Xcode to select your Apple Team & Provisioning Profile
flutter build ipa --release
```

### Build Android Debug / Release APK
```bash
flutter build apk --debug
# or
flutter build appbundle --release
```

## Backend Endpoint
Inside the app, open **Shop → Backend API Endpoint → Configure** to point to your production Rayvvin Medusa API URL (or local server during QA).
