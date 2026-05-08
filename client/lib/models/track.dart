/// Track model
class Track {
  final String id;
  final String? parent;
  final String? title;
  final String? artist;
  final String? album;
  final String? artistId;
  final String? coverArt;
  final int? trackNumber;
  final int? discNumber;
  final int? duration;
  final int? bitRate;
  final String? contentType;
  final String? suffix;
  final int? size;
  final int? year;
  final String? genre;
  final String? path;
  final String? lyrics;
  final int? playCount;

  Track({
    required this.id,
    this.parent,
    this.title,
    this.artist,
    this.album,
    this.artistId,
    this.coverArt,
    this.trackNumber,
    this.discNumber,
    this.duration,
    this.bitRate,
    this.contentType,
    this.suffix,
    this.size,
    this.year,
    this.genre,
    this.path,
    this.lyrics,
    this.playCount,
  });

  factory Track.fromJson(Map<String, dynamic> json) {
    return Track(
      id: json['id']?.toString() ?? '',
      parent: json['parent']?.toString(),
      title: json['title']?.toString(),
      artist: json['artist']?.toString(),
      album: json['album']?.toString(),
      artistId: json['artistId']?.toString(),
      coverArt: json['coverArt']?.toString(),
      trackNumber: _parseInt(json['track']),
      discNumber: _parseInt(json['discNumber']),
      duration: _parseInt(json['duration']),
      bitRate: _parseInt(json['bitRate']),
      contentType: json['contentType']?.toString(),
      suffix: json['suffix']?.toString(),
      size: _parseInt(json['size']),
      year: _parseInt(json['year']),
      genre: json['genre']?.toString(),
      path: json['path']?.toString(),
      lyrics: json['lyrics']?.toString(),
      playCount: _parseInt(json['playCount']),
    );
  }

  String get displayDuration {
    if (duration == null || duration == 0) return '--:--';
    final d = Duration(seconds: duration!);
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60);
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is String) return int.tryParse(v);
    return null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'parent': parent,
    'title': title,
    'artist': artist,
    'album': album,
    'artistId': artistId,
    'coverArt': coverArt,
    'track': trackNumber,
    'discNumber': discNumber,
    'duration': duration,
    'bitRate': bitRate,
    'contentType': contentType,
    'suffix': suffix,
    'size': size,
    'year': year,
    'genre': genre,
    'path': path,
    'lyrics': lyrics,
    'playCount': playCount,
  };
}
