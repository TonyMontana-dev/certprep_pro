# CertPrep Pro

An offline study and practice app for cybersecurity certifications and
courses, for Android and iOS phones. It currently ships question banks for
ISC2 Certified in Cybersecurity (CC) and CompTIA Security+.

It is a personal, non-commercial project. The original version was written
with AI assistance as a learning experiment; it is now being rebuilt in small,
tested steps.

## Features

- **Practice**: a whole course, one topic, or a quick quiz of 10 random
  questions. Answer options are shuffled. After each answer the app shows
  whether it was right, which option was correct, and the explanation.
- **Flashcards**: read the question, then reveal the answer and explanation.
- **Bookmarks**: save any question; questions you miss are added
  automatically.
- **Progress**: accuracy and answering time per topic.
- **Your own question banks**: import JSON or Markdown files in Settings →
  Question banks; the app validates them and shows what they contain first.
- **Drafts**: questions not yet reviewed by a person are labelled as drafts.
- **Light, dark or system theme.**

## Privacy

- No account, no ads, no analytics, no network requests. The app's own
  Android manifest does not request the internet permission (debug and
  profile builds add it, for Flutter's development tools only).
- Answers, bookmarks and settings are stored in a local SQLite database in
  the app's private storage. They are removed when the app is uninstalled,
  and like other app data they can be included in the phone's own backups
  (iCloud or Android backup).

## Content

| Course | Questions | Topics |
|---|---|---|
| ISC2 Certified in Cybersecurity (CC) | 92 (25 drafts) | The 5 domains of the exam outline effective 1 September 2026 |
| CompTIA Security+ | 13 | 5, from an older exam outline |

Banks are JSON or Markdown files in `assets/banks/`; see
[docs/bank-format.md](docs/bank-format.md) to add or edit one, and
`dart run tool/validate_bank.dart <file>` to check one.
[docs/content/isc2-cc-review.md](docs/content/isc2-cc-review.md) maps every
CC question to the outline and lists what still needs review or coverage.

## Development

Requirements: Flutter 3.50.3 (stable), Xcode for iOS, Android Studio or the
Android SDK with JDK 17 for Android.

```bash
flutter pub get
flutter test
flutter analyze
flutter run
```

After changing the database tables in `lib/src/data/db/tables.dart`, bump
`schemaVersion`, add a migration, and regenerate code:

```bash
dart run build_runner build
dart run drift_dev make-migrations
```

### Structure

```
lib/
  main.dart
  src/
    app/        Startup, routes, theme, providers (dependency wiring)
    domain/     Entities, quiz logic, repository interfaces (pure Dart)
    data/       Bank parser and import, drift database, repositories
    features/   One folder per screen group
    shared/     Small widgets and formatting helpers
assets/banks/   Question banks
docs/           Bank format
test/           Unit, database and widget tests
```

### Stack

Flutter with `material_ui`, Riverpod for state and dependency injection,
go_router for navigation, drift (typed SQLite) for storage. CI
(`.github/workflows/ci.yml`) checks formatting, analysis, generated code and
tests, and builds Android and iOS.

### Not done yet

- Android release signing: release builds are still signed with the debug
  key, so they are for testing only.
- The app id is still the placeholder `com.example.certprep_pro`
  (`com.example.certprepPro` on iOS) and must be changed before publishing.

## License

Not chosen yet.
