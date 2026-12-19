import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Serves real app assets from memory, synchronously.
///
/// Widget tests run in a fake-async zone where the real asset bundle can hang:
/// it decodes strings over 50 KB in a background isolate. Preloading the
/// assets outside that zone (e.g. in `setUpAll`) and serving them from memory
/// keeps the app's real startup code under test.
final class PreloadedAssetBundle extends CachingAssetBundle {
  PreloadedAssetBundle._(this._assets);

  /// Loads the asset manifest and every asset whose key passes [include].
  static Future<PreloadedAssetBundle> fromRootBundle(
    bool Function(String key) include,
  ) async {
    const manifestKey = 'AssetManifest.bin';
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = {manifestKey: await rootBundle.load(manifestKey)};
    for (final key in manifest.listAssets().where(include)) {
      assets[key] = await rootBundle.load(key);
    }
    return PreloadedAssetBundle._(assets);
  }

  final Map<String, ByteData> _assets;

  @override
  Future<ByteData> load(String key) {
    final data = _assets[key];
    if (data == null) throw FlutterError('Asset not preloaded: $key');
    return SynchronousFuture(data);
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      utf8.decode(Uint8List.sublistView(await load(key)));
}
