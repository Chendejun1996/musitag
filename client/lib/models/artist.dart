/// Artist model
class Artist {
  final String id;
  final String? name;
  final int? albumCount;
  final String? coverArt;

  Artist({
    required this.id,
    this.name,
    this.albumCount,
    this.coverArt,
  });

  factory Artist.fromJson(Map<String, dynamic> json) {
    return Artist(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString(),
      albumCount: _parseInt(json['albumCount']),
      coverArt: json['coverArt']?.toString(),
    );
  }

  static int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is String) return int.tryParse(v);
    return null;
  }
}
