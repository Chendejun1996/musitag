import 'package:flutter/foundation.dart';
import '../models/album.dart';
import '../models/artist.dart';
import '../models/track.dart';
import '../services/subsonic_api.dart';

/// Provider for music library state
class LibraryProvider extends ChangeNotifier {
  final SubsonicApi _api;

  List<Album> _albums = [];
  List<Artist> _artists = [];
  List<Track> _tracks = [];
  List<Track> _unscrapedTracks = [];

  bool _loading = false;
  String? _error;
  String _searchQuery = '';

  List<Album> get albums => _albums;
  List<Artist> get artists => _artists;
  List<Track> get tracks => _tracks;
  List<Track> get unscrapedTracks => _unscrapedTracks;
  bool get loading => _loading;
  String? get error => _error;
  String get searchQuery => _searchQuery;

  LibraryProvider(this._api);

  Future<void> loadAlbums({String type = 'newest'}) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _albums = await _api.getAlbums(type: type);
    } catch (e) {
      _error = e.toString();
    }

    _loading = false;
    notifyListeners();
  }

  Future<void> loadArtists() async {
    _loading = true;
    notifyListeners();

    try {
      _artists = await _api.getArtists();
    } catch (e) {
      _error = e.toString();
    }

    _loading = false;
    notifyListeners();
  }

  Future<void> search(String query) async {
    _searchQuery = query;
    if (query.isEmpty) {
      _tracks = [];
      notifyListeners();
      return;
    }

    _loading = true;
    notifyListeners();

    try {
      final result = await _api.search(query);
      _albums = result.albums;
      _artists = result.artists;
      _tracks = result.tracks;
    } catch (e) {
      _error = e.toString();
    }

    _loading = false;
    notifyListeners();
  }

  Future<void> loadUnscraped() async {
    try {
      _unscrapedTracks = await _api.getUnscrapedTracks();
      notifyListeners();
    } catch (_) {}
  }

  Future<Album?> getAlbumDetail(String id) async {
    return await _api.getAlbum(id);
  }

  void clearSearch() {
    _searchQuery = '';
    _tracks = [];
    notifyListeners();
  }
}
