# Guide de build Release — Fonte (Android Play Store, F-Droid & iOS)

Toutes les configurations ci-dessous garantissent la conformité stricte à `AGENTS.md` : **100 % local, zéro permission `INTERNET` en release, zéro tracking, polices embarquées localement**.

---

## 1. Android — Google Play Store (`.aab`)

1. Créer `android/key.properties` (non versionné dans Git) :
   ```properties
   storePassword=<MOT_DE_PASSE_KEYSTORE>
   keyPassword=<MOT_DE_PASSE_CLE>
   keyAlias=fonte-release
   storeFile=/chemin/absolu/vers/fonte-release.jks
   ```
2. Compiler le bundle `.aab` :
   ```bash
   flutter build appbundle --release --obfuscate --split-debug-info=build/symbols/android
   ```
   Sortie : `build/app/outputs/bundle/release/app-release.aab`.

---

## 2. Android — APK Reproductible F-Droid (`.apk`)

`android/app/build.gradle.kts` désactive `dependenciesInfo` (`includeInApk = false`, `includeInBundle = false`) afin de supprimer le bloc binaire propriétaire Google Play et permettre la reproductibilité bit-à-bit sur F-Droid.

```bash
flutter build apk --release --split-per-abi --no-pub
```

### Vérification obligatoire des permissions sur le binaire final
Avant toute publication, vérifier qu'aucune permission réseau n'apparaît dans le manifeste fusionné :
```bash
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```
Permissions attendues **uniquement** :
- `android.permission.VIBRATE`
- `android.permission.POST_NOTIFICATIONS`
- `android.permission.SCHEDULE_EXACT_ALARM`

*(Toute présence de `android.permission.INTERNET` ou `android.permission.ACCESS_NETWORK_STATE` est bloquée au manifest-merge par `android/app/src/release/AndroidManifest.xml`.)*

### Exemple de métadonnées F-Droid (`metadata/com.fonte.fonte.yml`)
```yaml
Categories:
  - Sports & Health
License: GPL-3.0-or-later
SourceCode: https://example.org/fonte
AutoName: Fonte
Builds:
  - versionName: 1.0.0
    versionCode: 1
    commit: v1.0.0
    output: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
    srclibs:
      - flutter@3.50.3
    build:
      - $$flutter$$/bin/flutter build apk --release --split-per-abi
```

---

## 3. iOS — App Store / TestFlight (`.ipa`)

Sur macOS avec Xcode configuré et équipe de signature sélectionnée dans `ios/Runner.xcworkspace` :
```bash
flutter build ipa --release \
  --export-options-plist=ios/ExportOptions.plist \
  --obfuscate \
  --split-debug-info=build/symbols/ios
```
Sortie : `build/ios/ipa/fonte.ipa`.
`ios/Runner/Info.plist` déclare `ITSAppUsesNonExemptEncryption = false`, `UIUserInterfaceStyle = Dark` et aucune exception réseau (`NSAppTransportSecurity`) ni clé de tracking (`NSUserTrackingUsageDescription`).
