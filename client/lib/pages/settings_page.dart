import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../providers/library_provider.dart';

/// Settings page with server config and scrape management
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Map<String, dynamic> _stats = {};
  bool _loadingStats = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _loadingStats = true);
    final settings = context.read<SettingsProvider>();
    _stats = await settings.api.getStats();
    if (mounted) setState(() => _loadingStats = false);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final library = context.watch<LibraryProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Server info
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.dns, color: Colors.indigo, size: 20),
                      const SizedBox(width: 8),
                      const Text('Server', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.shade900,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('Connected', style: TextStyle(color: Colors.greenAccent, fontSize: 11)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(settings.serverUrl, style: TextStyle(color: Colors.grey[400], fontSize: 13)),
                  const SizedBox(height: 4),
                  Text('User: ${settings.username}', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Library stats
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.library_music, color: Colors.indigo, size: 20),
                      const SizedBox(width: 8),
                      const Text('Library', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                      if (_loadingStats)
                        const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _statRow('Artists', _stats['artists']?.toString() ?? '-'),
                  _statRow('Albums', _stats['albums']?.toString() ?? '-'),
                  _statRow('Tracks', _stats['tracks']?.toString() ?? '-'),
                  _statRow('Total Duration', _stats['totalDuration'] != null
                      ? '${(_stats['totalDuration'] / 60).round()} min'
                      : '-'),
                  _statRow('Total Size', _stats['totalSize'] != null
                      ? '${(_stats['totalSize'] / 1024 / 1024).round()} MB'
                      : '-'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Actions
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.refresh, color: Colors.indigo),
                  title: const Text('Rescan Library', style: TextStyle(color: Colors.white)),
                  subtitle: Text('Scan server/music directory for new files', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                  onTap: () async {
                    final ok = await settings.api.triggerScan();
                    if (ok && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Scan triggered! Reload albums to see changes.')),
                      );
                    }
                  },
                ),
                const Divider(color: Colors.grey, height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.cloud_download, color: Colors.orange),
                  title: const Text('Scrape Unscraped Tracks', style: TextStyle(color: Colors.white)),
                  subtitle: Text('${library.unscrapedTracks.length} tracks need covers', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                  onTap: () async {
                    int ok = 0;
                    for (final t in library.unscrapedTracks) {
                      final result = await settings.api.scrapeFile(t.path ?? '');
                      if (result) ok++;
                    }
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Scraped $ok/${library.unscrapedTracks.length} tracks')),
                      );
                      library.loadUnscraped();
                      _loadStats();
                    }
                  },
                ),
                const Divider(color: Colors.grey, height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.power_settings_new, color: Colors.redAccent),
                  title: const Text('Disconnect', style: TextStyle(color: Colors.redAccent)),
                  onTap: () => settings.disconnect(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // About
          Center(
            child: Text('MusiTag v0.1.0', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text('Connects to MusiTag Subsonic API', style: TextStyle(color: Colors.grey[700], fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[400], fontSize: 13)),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
