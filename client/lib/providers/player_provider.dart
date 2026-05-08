import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/track.dart';
import '../services/subsonic_api.dart';

/// Provider for audio playback state
class PlayerProvider extends ChangeNotifier {
  final SubsonicApi _api;

  bool _playing = false;
  bool _loading = false;
  int _currentIndex = 0;
  double _position = 0;
  double _duration = 0;
  List<Track> _queue = [];
  Track? _currentTrack;

  bool get playing => _playing;
  bool get loading => _loading;
  int get currentIndex => _currentIndex;
  double get position => _position;
  double get duration => _duration;
  List<Track> get queue => List.unmodifiable(_queue);
  Track? get currentTrack => _currentTrack;

  PlayerProvider(this._api);

  void playTrack(Track track, {List<Track>? queue}) {
    if (queue != null) {
      _queue = queue;
      _currentIndex = queue.indexOf(track);
      if (_currentIndex == -1) {
        _queue.insert(0, track);
        _currentIndex = 0;
      }
    } else {
      if (!_queue.contains(track)) {
        _queue.add(track);
        _currentIndex = _queue.length - 1;
      } else {
        _currentIndex = _queue.indexOf(track);
      }
    }

    _currentTrack = track;
    _playing = true;
    notifyListeners();
  }

  void playIndex(int index) {
    if (index < 0 || index >= _queue.length) return;
    _currentIndex = index;
    _currentTrack = _queue[index];
    _playing = true;
    notifyListeners();
  }

  void togglePlayPause() {
    if (_currentTrack == null) return;
    _playing = !_playing;
    notifyListeners();
  }

  void next() {
    if (_queue.isEmpty) return;
    _currentIndex = (_currentIndex + 1) % _queue.length;
    _currentTrack = _queue[_currentIndex];
    _playing = true;
    notifyListeners();
  }

  void previous() {
    if (_queue.isEmpty) return;
    _currentIndex = (_currentIndex - 1 + _queue.length) % _queue.length;
    _currentTrack = _queue[_currentIndex];
    _playing = true;
    notifyListeners();
  }

  void seek(double pos) {
    _position = pos;
    notifyListeners();
  }

  void updatePosition(double pos) {
    _position = pos;
    notifyListeners();
  }

  void updateDuration(double dur) {
    _duration = dur;
    notifyListeners();
  }

  void setQueue(List<Track> tracks, {int startIndex = 0}) {
    _queue = List.from(tracks);
    _currentIndex = startIndex.clamp(0, _queue.length - 1);
    if (_queue.isNotEmpty) {
      _currentTrack = _queue[_currentIndex];
    }
    notifyListeners();
  }

  void stop() {
    _playing = false;
    _position = 0;
    _currentTrack = null;
    _queue = [];
    notifyListeners();
  }

  String getStreamUrl(String trackId) => _api.getStreamUrl(trackId);
  String getCoverUrl(String coverArtId) => _api.getCoverUrl(coverArtId);
}
