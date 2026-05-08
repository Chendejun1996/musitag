/// Album model
class Album {
  final String id;
  final String? name;
  final String? artist;
  final String? artistId;
  final String? coverArt;
  final int? songCount;
  final int? duration;
  final int? year;
  final String? genre;
  final String? createdAt;
  List<Track>? tracks;

  Album({
    required this.id,
    this.name,
    this.artist,
    this.artistId,
    this.coverArt,
    this.songCount,
    this.duration,
    this.year,
    this.genre,
    this.createdAt,
    this.tracks,
  });

  factory Album.fromJson(Map<String, dynamic> json) {
    List<Track>? trackList;
    if (json['song'] != null) {
      final songs = json['song'];
      if (songs is List) {
        trackList = songs.map((s) => Track.fromJson(s)).toList();
      } else if (songs is Map && songs['id'] != null) {
        trackList = [Track.fromJson(songs)];
      }
    }
    return Album(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString(),
      artist: json['artist']?.toString(),
      artistId: json['artistId']?.toString(),
      coverArt: json['coverArt']?.toString(),
      songCount: _parseInt(json['songCount']),
      duration: _parseInt(json['duration']),
      year: _parseInt(json['year']),
      genre: json['genre']?.toString(),
      createdAt: json['created']?.toString(),
      tracks: trackList,
    );
  }

  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is String) return int.tryParse(v);
    return null;
  }
}
