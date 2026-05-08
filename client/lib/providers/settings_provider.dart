import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/subsonic_api.dart';

/// Provider for server connection settings
class SettingsProvider extends ChangeNotifier {
  final SubsonicApi _api;
  SharedPreferences? _prefs;

  String _serverUrl = 'http://192.168.10.106:8765';
  String _username = 'admin';
  String _password = 'admin';
  bool _connected = false;
  bool _connecting = false;

  String get serverUrl => _serverUrl;
  String get username => _username;
  String get password => _password;
  bool get connected => _connected;
  bool get connecting => _connecting;
  SubsonicApi get api => _api;

  SettingsProvider(this._api);

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _serverUrl = _prefs!.getString('serverUrl') ?? _serverUrl;
    _username = _prefs!.getString('username') ?? _username;
    _password = _prefs!.getString('password') ?? _password;
    _api.baseUrl = _serverUrl;
    _api.username = _username;
    _api.password = _password;
    notifyListeners();
  }

  Future<bool> connect(String url, String user, String pass) async {
    _connecting = true;
    notifyListeners();

    _api.baseUrl = url;
    _api.username = user;
    _api.password = pass;

    final ok = await _api.ping();
    if (ok) {
      _serverUrl = url;
      _username = user;
      _password = pass;
      _connected = true;

      await _prefs?.setString('serverUrl', url);
      await _prefs?.setString('username', user);
      await _prefs?.setString('password', pass);
    }

    _connecting = false;
    notifyListeners();
    return ok;
  }

  void disconnect() {
    _connected = false;
    _prefs?.remove('serverUrl');
    _prefs?.remove('username');
    _prefs?.remove('password');
    notifyListeners();
  }
}
