# MidnightChef v2.0 — Development Environment Documentation

เอกสารสรุปสภาพแวดล้อมการพัฒนา (Development Environment) บน macOS Apple Silicon สำหรับโปรเจค **MidnightChef**

---

## 1. Verified Tooling & Versions

| Tool / Component | Version / Path | Status |
| :--- | :--- | :--- |
| **OS & Architecture** | macOS `26.5.1` (`Build 25F80`, `arm64` Apple Silicon) | Verified |
| **Flutter SDK** | `3.50.1` (`channel stable`) at `~/development/flutter` | Installed & Verified |
| **Dart SDK** | `3.14.0` (bundled with Flutter `3.50.1`) | Installed & Verified |
| **Android SDK** | Android SDK `36.0.0` at `~/Library/Android/sdk` | Installed (NDK `28.2.13676358`, Platform `36`) |
| **ADB** | `Android Debug Bridge version 1.0.41 (37.0.1)` at `~/Library/Android/sdk/platform-tools/adb` | Installed |
| **Xcode** | `Xcode 26.5` (`Build 17F42`) at `/Applications/Xcode.app/Contents/Developer` | Installed |
| **CocoaPods** | Not installed (`pod not found`) | Missing (Required for iOS plugin builds) |
| **Python ML Env** | `Python 3.12.14` (`ml_pipeline/.venv`) | Installed & Verified |

---

## 2. Environment Variables (`~/.zshrc`)

```zsh
export ANDROID_HOME="$HOME/Library/Android/sdk"
export PATH="$HOME/development/flutter/bin:$ANDROID_HOME/platform-tools:$PATH"
```

---

## 3. Common Commands

### Flutter Verification & Tests
```bash
cd flutter_app
flutter pub get
flutter analyze
flutter test
```

### Python Integrity & Catalog Validation
```bash
ml_pipeline/.venv/bin/python ml_pipeline/scripts/evaluate_recipe_engine.py
```

### Platform Builds
```bash
# Android
flutter build apk --debug
flutter build apk --release

# iOS (requires CocoaPods + iOS runtime)
flutter build ios --no-codesign
```

---

## 4. Known Environment Limitations
1. **Android `cmdline-tools` & Build:** `flutter doctor` รายงานว่า `cmdline-tools component is missing` และ `flutter build apk --debug` ล้มเหลวที่ `:app:mergeDebugJavaResource` (`com.google.common.base.VerifyException`)
2. **iOS Toolchain:** ยังไม่ได้ติดตั้ง `CocoaPods` (`brew install cocoapods`) และ `xcodebuild` ยังไม่พบ Simulator runtimes ส่งผลให้ `flutter build ios --no-codesign` ยังไม่สำเร็จ
3. **ML Model Artifact:** ยังไม่มีไฟล์โมเดล `flutter_app/assets/ml/yolo11n_ingredients_fp16.tflite` (ต้องเทรนบน Google Colab ผ่าน `ml_pipeline/notebooks/02_train_yolo11n_colab.ipynb`)

