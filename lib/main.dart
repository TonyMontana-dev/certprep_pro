/// CertPrep Pro: offline cybersecurity study and exam practice.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/app/app.dart';

void main() {
  runApp(
    const ProviderScope(
      // Everything is local, so retrying a failure would fail the same way.
      // Screens offer a "Try again" button instead.
      retry: _noRetry,
      child: CertPrepApp(),
    ),
  );
}

Duration? _noRetry(int retryCount, Object error) => null;
