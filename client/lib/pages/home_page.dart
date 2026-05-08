import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../models/album.dart';
import 'album_detail_page.dart';
import 'settings_page.dart';

/// Main home screen with bottom navigation
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentTab = 0;
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<LibraryProvider>().loadAlbums();
    context.read<LibraryProvider>().loadUnscraped();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();

    return Scaffold(
      appBar: _currentTab < 3
          ? AppBar(
              title: _searchQuery.isEmpty
                  ? Text(['Albums', 'Artists', 'Songs'][_currentTab])
                  : null,
              actions: [
                IconButton(
                  icon: const Icon(Icons.shuffle),
                  onPressed: () {
                    if (library.albums.isNotEmpty) {
                      // Quick play: shuffle first album
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.settings),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsPage()),
                    );
                  },
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search albums, artists, songs...',
                      hintStyle: TextStyle(color: Colors.grey[500]),
                      prefixIcon: Icon(Icons.search, color: Colors.grey[500], size: 20),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear, color: Colors.grey[500], size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                                library.clearSearch();
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: const Color(0xFF2A2A2A),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      setState(() => _searchQuery = val);
                      library.search(val);
                    },
                  ),
                ),
              ),
            )
          : null,

      body: Column(
        children: [
          Expanded(child: _buildBody(library)),
          // Mini player bar
          if (player.currentTrack != null)
            _MiniPlayerBar(
              track: player.currentTrack!,
              playing: player.playing,
              onTap: () => _openPlayer(context),
              onPlayPause: () => player.togglePlayPause(),
              coverUrl: player.currentTrack!.coverArt != null
                  ? context.read<SettingsProvider>().api.getCoverUrl(player.currentTrack!.coverArt!)
                  : null,
            ),
        ],
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab,
        onTap: (i) {
          if (i == 3) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            );
          } else {
            setState(() => _currentTab = i);
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.album), label: 'Albums'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Artists'),
          BottomNavigationBarItem(icon: Icon(Icons.music_note), label: 'Songs'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_outlined), label: 'More'),
        ],
        type: BottomNavigationBarType.fixed,
      ),
    );
  }

  Widget _buildBody(LibraryProvider lib) {
    if (lib.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Show search results when searching
    if (_searchQuery.isNotEmpty) {
      return _buildSearchResults(lib);
    }

    switch (_currentTab) {
      case 0:
        return _buildAlbums(lib);
      case 1:
        return _buildArtists(lib);
      case 2:
        return _buildAllSongs(lib);
      case 3:
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.settings_outlined, size: 48, color: Colors.grey[700]),
              const SizedBox(height: 12),
              Text('Settings', style: TextStyle(color: Colors.grey[500])),
            ],
          ),
        );
      default:
        return const SizedBox();
    }
  }

  Widget _buildAlbums(LibraryProvider lib) {
    if (lib.albums.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.album, size: 64, color: Colors.grey[700]),
            const SizedBox(height: 16),
            Text('No albums yet', style: TextStyle(color: Colors.grey[500])),
            const SizedBox(height: 8),
            Text('Put music files in server/music/', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        await lib.loadAlbums();
        await lib.loadUnscraped();
      },
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.8,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: lib.albums.length,
        itemBuilder: (ctx, i) => _buildAlbumCard(lib.albums[i]),
      ),
    );
  }

  Widget _buildAlbumCard(Album album) {
    final settings = context.read<SettingsProvider>();
    final coverUrl = album.coverArt != null ? settings.api.getCoverUrl(album.coverArt!) : null;

    return GestureDetector(
      onTap: () async {
        final detail = await context.read<LibraryProvider>().getAlbumDetail(album.id);
        if (detail != null && mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AlbumDetailPage(album: detail),
            ),
          );
        }
      },
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cover art
            Expanded(
              child: coverUrl != null
                  ? Image.network(coverUrl, fit: BoxFit.cover, width: double.infinity,
                      errorBuilder: (_, __, ___) => _placeholderCover())
                  : _placeholderCover(),
            ),
            // Info
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.name ?? 'Unknown Album',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    album.artist ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholderCover() {
    return Container(
      color: Colors.grey[850],
      child: const Center(
        child: Icon(Icons.music_note, size: 48, color: Colors.grey),
      ),
    );
  }

  Widget _buildArtists(LibraryProvider lib) {
    if (lib.artists.isEmpty) {
      return Center(child: Text('No artists', style: TextStyle(color: Colors.grey[500])));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: lib.artists.length,
      itemBuilder: (ctx, i) {
        final artist = lib.artists[i];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: Colors.indigo.shade800,
            child: Text(
              (artist.name ?? '?')[0].toUpperCase(),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          title: Text(artist.name ?? 'Unknown', style: const TextStyle(color: Colors.white)),
          subtitle: Text('${artist.albumCount ?? 0} albums', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
        );
      },
    );
  }

  Widget _buildAllSongs(LibraryProvider lib) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search, size: 48, color: Colors.grey[600]),
          const SizedBox(height: 12),
          Text('Use search to find songs', style: TextStyle(color: Colors.grey[500])),
        ],
      ),
    );
  }

  Widget _buildSearchResults(LibraryProvider lib) {
    final hasResults = lib.albums.isNotEmpty || lib.artists.isNotEmpty || lib.tracks.isNotEmpty;

    if (!hasResults && !lib.loading) {
      return Center(child: Text('No results for "$_searchQuery"', style: TextStyle(color: Colors.grey[500])));
    }

    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        if (lib.albums.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('Albums', style: TextStyle(color: Colors.grey[400], fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          ...lib.albums.map((a) => ListTile(
            leading: const Icon(Icons.album, color: Colors.indigo),
            title: Text(a.name ?? '', style: const TextStyle(color: Colors.white)),
            subtitle: Text(a.artist ?? '', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
            onTap: () async {
              final detail = await lib.getAlbumDetail(a.id);
              if (detail != null && mounted) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => AlbumDetailPage(album: detail)));
              }
            },
          )),
        ],
        if (lib.artists.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('Artists', style: TextStyle(color: Colors.grey[400], fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          ...lib.artists.map((a) => ListTile(
            leading: CircleAvatar(child: Text((a.name ?? '?')[0].toUpperCase())),
            title: Text(a.name ?? '', style: const TextStyle(color: Colors.white)),
          )),
        ],
        if (lib.tracks.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('Songs', style: TextStyle(color: Colors.grey[400], fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          ...lib.tracks.map((t) => _buildTrackTile(t, lib)),
        ],
      ],
    );
  }

  Widget _buildTrackTile(track, LibraryProvider lib) {
    final player = context.read<PlayerProvider>();
    return ListTile(
      leading: const Icon(Icons.music_note, color: Colors.indigo, size: 20),
      title: Text(track.title ?? '', style: const TextStyle(color: Colors.white, fontSize: 14)),
      subtitle: Text('${track.artist ?? ""} • ${track.displayDuration}',
          style: TextStyle(color: Colors.grey[500], fontSize: 12)),
      onTap: () => player.playTrack(track, queue: lib.tracks),
    );
  }

  void _openPlayer(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _PlayerSheet(),
    );
  }
}

/// Mini player bar at the bottom
class _MiniPlayerBar extends StatelessWidget {
  final track;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onPlayPause;
  final String? coverUrl;

  const _MiniPlayerBar({
    required this.track,
    required this.playing,
    required this.onTap,
    required this.onPlayPause,
    this.coverUrl,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          border: Border(top: BorderSide(color: Colors.grey[850]!)),
        ),
        child: Row(
          children: [
            // Cover art
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: coverUrl != null
                  ? Image.network(coverUrl!, width: 44, height: 44, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 44, height: 44, color: Colors.grey[850],
                        child: const Icon(Icons.music_note, color: Colors.grey, size: 24),
                      ))
                  : Container(
                      width: 44, height: 44, color: Colors.grey[850],
                      child: const Icon(Icons.music_note, color: Colors.grey, size: 24),
                    ),
            ),
            const SizedBox(width: 12),
            // Track info
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title ?? 'Unknown',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    track.artist ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey[400], fontSize: 12),
                  ),
                ],
              ),
            ),
            // Controls
            IconButton(
              icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 32),
              onPressed: onPlayPause,
            ),
          ],
        ),
      ),
    );
  }
}

/// Full screen player bottom sheet
class _PlayerSheet extends StatelessWidget {
  const _PlayerSheet();

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final settings = context.watch<SettingsProvider>();
    final track = player.currentTrack;
    if (track == null) return const SizedBox();

    final coverUrl = track.coverArt != null ? settings.api.getCoverUrl(track.coverArt!) : null;

    return Container(
      padding: const EdgeInsets.all(24),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(color: Colors.grey[600], borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 24),

          // Cover art
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: coverUrl != null
                ? Image.network(coverUrl, width: 280, height: 280, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _placeholderCover(280))
                : _placeholderCover(280),
          ),
          const SizedBox(height: 24),

          // Title & Artist
          Text(track.title ?? 'Unknown', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(track.artist ?? '', style: TextStyle(color: Colors.grey[400], fontSize: 15),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 24),

          // Seek bar
          Row(
            children: [
              Text('00:00', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: Colors.indigo,
                    inactiveTrackColor: Colors.grey[700],
                    thumbColor: Colors.white,
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                  ),
                  child: Slider(value: 0, onChanged: (_) {}), // TODO: real seek
                ),
              ),
              Text(track.displayDuration, style: TextStyle(color: Colors.grey[500], fontSize: 12)),
            ],
          ),
          const SizedBox(height: 16),

          // Play controls
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.skip_previous_rounded, size: 36, color: Colors.white),
                onPressed: () => player.previous(),
              ),
              const SizedBox(width: 24),
              Container(
                decoration: BoxDecoration(
                  color: Colors.indigo,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 36, color: Colors.white),
                  onPressed: () => player.togglePlayPause(),
                  iconSize: 40,
                ),
              ),
              const SizedBox(width: 24),
              IconButton(
                icon: const Icon(Icons.skip_next_rounded, size: 36, color: Colors.white),
                onPressed: () => player.next(),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _placeholderCover(double size) {
    return Container(
      width: size, height: size,
      color: Colors.grey[850],
      child: const Center(child: Icon(Icons.music_note, size: 80, color: Colors.grey)),
    );
  }
}
