# Mediary

An offline medicine tracker for Android and iOS, built with Flutter. Available in English and Bangla.

Mediary keeps medicines, prescriptions and medical reports in one place on the phone. There is no account and no server: everything is stored locally.

## Features

- **Medicine schedules:** dosage, form, meal instructions and several times a day
- **Reminders:** a notification 30 minutes before each dose and another at dose time
- **Low-stock warnings:** set a refill level per medicine
- **Dose history:** tap a dose when it is taken, then see your streak, missed doses and weekly adherence
- **Prescriptions:** doctor, hospital, visit dates, linked medicines and a photo
- **Medical reports:** blood tests, X-rays, ECG and more, with a photo or PDF attached
- **English and Bangla**, switchable in settings

## Built with

| Purpose | Package |
| :--- | :--- |
| Local database | `hive`, `hive_flutter` |
| State | `provider` |
| Notifications | `flutter_local_notifications`, `timezone` |
| Files and photos | `image_picker`, `file_picker` |
| Languages | `flutter_localizations`, `intl` |

## Run it

```bash
git clone https://github.com/faysal-mondal/medtracker.git
cd medtracker
flutter pub get
flutter run
```

A release build for Android needs your own signing key, described in `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`).

Run the tests with `flutter test`.

## Project structure

```
lib/
  main.dart      app start, Hive setup
  models/        Medicine, Prescription, Report, DoseLog
  screens/       home, medicines, records, history, profile
  services/      notifications, dose log, language
  l10n/          English and Bangla text
  utils/         theme
  widgets/       shared widgets
```

## Note

Mediary is a personal organiser, not medical advice. Follow the instructions of your doctor or pharmacist.
