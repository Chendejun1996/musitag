import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/album.dart';
import '../models/artist.dart';
import '../models/track.dart';

/// Service that communicates with the MusiTag Subsonic API
class SubsonicApi {
  String baseUrl;
  String username;
  String password;

  SubsonicApi({
    this.baseUrl = 'http://localhost:8765',
    this.username = 'admin',
    this.password = 'admin',
  });

  String get _apiUrl => '$baseUrl/rest';
  String get _auth => '?u=$username&p=$password&v=1.16.0&c=musitag';

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
  };

  /// Test connection by pinging server
  Future<bool> ping() async {
    try {
      final res = await http
          .get(Uri.parse('$_apiUrl/ping$_auth'), headers: _headers)
          .timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Get all albums
  Future<List<Album>> getAlbums({String type = 'newest', int size = 50}) async {
    try {
      final res = await http.get(
        Uri.parse('$_apiUrl/getAlbumList2$_auth&type=$type&size=$size'),
        headers: _headers,
      );
      if (res.statusCode != 200) return [];

      final json = jsonDecode(res.body);
      final response = json['subsonic-response'];
      final albumList2 = response['albumList2'];
      final albums = albumList2?['album'];

      if (albums == null) return [];
      if (albums is! List) return [];

      return albums.map((a) => Album.fromJson(a)).toList();
    } catch (e) {
      print('getAlbums error: $e');
      return [];
    }
  }

  /// Get album details including tracks
  Future<Album?> getAlbum(String id) async {
    try {
      final res = await http.get(
        Uri.parse('$_apiUrl/getAlbum$_auth&id=$id'),
        headers: _headers,
      );
      if (res.statusCode != 200) return null;

      final json = jsonDecode(res.body);
      final response = json['subsonic-response'];
      final album = response['album'];

      return Album.fromJson(album);
    } catch (e) {
      print('getAlbum error: $e');
      return null;
    }
  }

  /// Get all artists
  Future<List<Artist>> getArtists() async {
    try {
      final res = await http.get(
        Uri.parse('$_apiUrl/getArtists$_auth'),
        headers: _headers,
      );
      if (res.statusCode != 200) return [];

      final json = jsonDecode(res.body);
      final response = json['subsonic-response'];
      final artists = response['artists'];
      final indexes = artists?['index'];
      if (indexes == null) return [];

      List<Artist> list = [];
      for (final idx in indexes) {
        final artistList = idx['artist'];
        if (artistList != null && artistList is List) {
          list.addAll(artistList.map((a) => Artist.fromJson(a)));
        }
      }
      return list;
    } catch (e) {
      print('getArtists error: $e');
      return [];
    }
  }

  /// Search
  Future<({List<Album> albums, List<Artist> artists, List<Track> tracks})>
      search(String query) async {
    try {
      final res = await http.get(
        Uri.parse(
            '$_apiUrl/search3$_auth&query=$query&albumCount=20&artistCount=20&songCount=20'),
        headers: _headers,
      );
      if (res.statusCode != 200) {
        return (albums: [], artists: [], tracks: []);
      }

      final json = jsonDecode(res.body);
      final response = json['subsonic-response'];
      final result = response['searchResult3'];

      final albumList = (result?['album'] as List?)
              ?.map((a) => Album.fromJson(a))
              .toList() ??
          [];
      final artistList = (result?['artist'] as List?)
              ?.map((a) => Artist.fromJson(a))
              .toList() ??
          [];
      final trackList = (result?['song'] as List?)
              ?.map((t) => Track.fromJson(t))
              .toList() ??
          [];

      return (albums: albumList, artists: artistList, tracks: trackList);
    } catch (e) {
      print('search error: $e');
      return (albums: [], artists: [], tracks: []);
    }
  }

  /// Get cover art URL
  String getCoverUrl(String coverArtId) {
    return '$_apiUrl/getCoverArt$_auth&id=$coverArtId';
  }

  /// Stream URL for a track
  String getStreamUrl(String trackId) {
    return '$_apiUrl/stream$_auth&id=$trackId';
  }

  /// Download URL
  String getDownloadUrl(String trackId) {
    return '$_apiUrl/download$_auth&id=$trackId';
  }

  /// Get unscraped tracks (tracks without covers)
  Future<List<Track>> getUnscrapedTracks() async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/scrape/status'),
        headers: _headers,
      );
      if (res.statusCode != 200) return [];
      final json = jsonDecode(res.body);
      if (json is List) {
        return json.map((t) {
          return Track(
            id: (t['id'] ?? '').toString(),
            title: t['title']?.toString(),
            path: t['path']?.toString(),
            album: t['album']?.toString(),
          );
        }).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  /// Get library stats
  Future<Map<String, dynamic>> getStats() async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/stats'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      }
      return {};
    } catch (e) {
      return {};
    }
  }

  /// Trigger scan
  Future<bool> triggerScan() async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/scan'),
        headers: _headers,
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Scrape a single file
  Future<bool> scrapeFile(String path) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/scrape?path=$path'),
        headers: _headers,
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Scrape all tracks in an album
  Future<bool> scrapeAlbum(int albumId) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/scrape/album?album_id=$albumId'),
        headers: _headers,
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Get tags for a track
  Future<Map<String, dynamic>> getTags(int trackId) async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/tags/$trackId'),
        headers: _headers,
      );
      if (res.statusCode == 200) return jsonDecode(res.body);
      return {};
    } catch (_) {
      return {};
    }
  }

  /// Save tags for a track
  Future<bool> saveTags(int trackId, Map<String, dynamic> tags) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/tags/$trackId'),
        headers: _headers,
        body: jsonEncode(tags),
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
