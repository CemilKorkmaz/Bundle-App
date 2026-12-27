import 'package:shared_preferences/shared_preferences.dart' as native;
export 'package:shared_preferences/shared_preferences.dart' hide SharedPreferences;

/// Template code keeps the legacy SharedPreferences API, with independent keys.
/// clear() is deliberately limited to this template, never another template.
class BundlePreferences {
  final native.SharedPreferences _preferences;
  final String _prefix;
  BundlePreferences._(this._preferences, String namespace) : _prefix = '$namespace.';

  static Future<BundlePreferences> forTemplate(String namespace) async =>
      BundlePreferences._(await native.SharedPreferences.getInstance(), namespace);
  String _key(String key) => '$_prefix$key';
  Object? get(String key) => _preferences.get(_key(key));
  String? getString(String key) => _preferences.getString(_key(key));
  bool? getBool(String key) => _preferences.getBool(_key(key));
  int? getInt(String key) => _preferences.getInt(_key(key));
  double? getDouble(String key) => _preferences.getDouble(_key(key));
  List<String>? getStringList(String key) => _preferences.getStringList(_key(key));
  bool containsKey(String key) => _preferences.containsKey(_key(key));
  Set<String> getKeys() => _preferences.getKeys().where((k) => k.startsWith(_prefix)).map((k) => k.substring(_prefix.length)).toSet();
  Future<bool> setString(String key, String value) => _preferences.setString(_key(key), value);
  Future<bool> setBool(String key, bool value) => _preferences.setBool(_key(key), value);
  Future<bool> setInt(String key, int value) => _preferences.setInt(_key(key), value);
  Future<bool> setDouble(String key, double value) => _preferences.setDouble(_key(key), value);
  Future<bool> setStringList(String key, List<String> value) => _preferences.setStringList(_key(key), value);
  Future<bool> remove(String key) => _preferences.remove(_key(key));
  Future<void> reload() => _preferences.reload();
  Future<bool> clear() async {
    final results = await Future.wait(getKeys().map(remove));
    return results.every((success) => success);
  }
}
