import 'package:flutter/services.dart';

import '../../domain/banks.dart';
import 'bank_files.dart';

/// Folder of the question banks shipped with the app. Every `.json` or `.md`
/// file in it is loaded, so adding a bank needs no code change.
const String bundledBanksFolder = 'assets/banks/';

/// Reads every bundled bank file from [bundle], sorted by path.
Future<List<BankFile>> loadBundledBanks(AssetBundle bundle) async {
  final manifest = await AssetManifest.loadFromAssetBundle(bundle);
  final paths =
      manifest
          .listAssets()
          .where(
            (p) =>
                p.startsWith(bundledBanksFolder) &&
                bankFileExtensions.contains(fileExtension(p)),
          )
          .toList()
        ..sort();
  return [
    for (final path in paths)
      // Read once at startup; caching would only keep the text in memory.
      (name: path, content: await bundle.loadString(path, cache: false)),
  ];
}
