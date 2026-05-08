import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/album.dart';
import '../models/track.dart';
import '../providers/player_provider.dart';
import '../providers/library_provider.dart';
import '../widgets/track_list_tile.dart';

/// Album detail page showing track list
class AlbumDetailPage extends StatefulWidget {
  final Album album;

  const AlbumDetailPage({super.key, required this.album});

  @override
  State<AlbumDetailPage> createState() => _AlbumDetailPageState();
}

class _AlbumDetailPageState extends State<AlbumDetailPage> {
  late Album _album;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _album = widget.album;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    final lib = context.read<LibraryProvider>();
    final detail = await lib.getAlbumDetail(_album.id);
    if (detail != null && mounted) {
      setState(() => _album = detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    final coverUrl = _album.coverArt != null ? settings.api.getCoverUrl(_album.coverArt!) : null;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (val) async {
              if (val == 'scrape' && _album.id.isNotEmpty) {
                final ok = await settings.api.scrapeAlbum(int.parse(_album.id));
                if (ok && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Scraping album...'), duration: Duration(seconds: 2)),
                  );
                  _loadDetail();
                }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'scrape', child: Row(
                children: [Icon(Icons.cloud_download, size: 20), SizedBox(width: 8), Text('Scrape Metadata')],
              )),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Album art hero
            Stack(
              children: [
                Container(
                  height: 300,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.indigo.shade900.withOpacity(0.6), const Color(0xFF121212)],
                    ),
                  ),
                  child: Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: coverUrl != null
                          ? Image.network(coverUrl, width: 200, height: 200, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _placeholderCover())
                          : _placeholderCover(),
                    ),
                  ),
                ),
              ],
            ),

            // Album info
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _album.name ?? 'Unknown Album',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _album.artist ?? '',
                    style: TextStyle(fontSize: 16, color: Colors.grey[300]),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (_album.year != null && _album.year! > 0)
                        Text('${_album.year}', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                      if (_album.year != null && _album.year! > 0 && _album.songCount != null) ...[
                        Text(' • ', style: TextStyle(color: Colors.grey[600])),
                      ],
                      if (_album.songCount != null)
                        Text('${_album.songCount} songs', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Play all button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton.icon(
                  onPressed: _album.tracks != null && _album.tracks!.isNotEmpty
                      ? () {
                          final player = context.read<PlayerProvider>();
                          player.setQueue(_album.tracks!);
                          player.playIndex(0);
                        }
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text('Play All (${_album.tracks?.length ?? 0} songs)'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Track list
            if (_album.tracks != null)
              ..._album.tracks!.asMap().entries.map((entry) {
                final track = entry.value;
                return TrackListTile(
                  track: track,
                  index: entry.key + 1,
                  onTap: () {
                    final player = context.read<PlayerProvider>();
                    player.setQueue(_album.tracks!, startIndex: entry.key);
                    player.playIndex(entry.key);
                  },
                );
              }),
            const SizedBox(height: 100), // Space for mini player
          ],
        ),
      ),
    );
  }

  Widget _placeholderCover() {
    return Container(
      width: 200, height: 200,
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(child: Icon(Icons.music_note, size: 64, color: Colors.grey)),
    );
  }
}
