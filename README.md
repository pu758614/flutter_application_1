# 征服白波 - 聖經讀經進度追蹤

## 常用指令

### 更換 App Icon
1. 將新圖片（建議 1024×1024 PNG）覆蓋 `assets/icon/app_icon.png`
2. 重新產生 icon：
```
dart run flutter_launcher_icons
```

### 打包 APK
```bash
# Release APK（正式版）
flutter build apk --release

# Debug APK（測試用，較快）
flutter build apk --debug
```
產出位置：`build\app\outputs\flutter-apk\`

### 發布網頁版（Firebase Hosting）
```bash
flutter build web --release
firebase deploy --only hosting
```
網址：https://bibl-d1b5d.web.app

### 其他
```bash
# 安裝套件
flutter pub get

# 清除快取
flutter clean

# 取得 SHA-1（Firebase Google 登入用）
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr" ; cd android ; .\gradlew signingReport ; cd ..
```

---

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
