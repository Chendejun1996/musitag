import 'package:flutter/material.dart';
import '../models/track.dart';

/// A track list tile widget
class TrackListTile extends StatelessWidget {
  final Track track;
  final int index;
  final VoidCallback? onTap;
  final bool showAlbum;

  const TrackListTile({
    super.key,
    required this.track,
    required this.index,
    this.onTap,
    this.showAlbum = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: SizedBox(
        width: 24,
        child: Text(
          '$index',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey[500], fontSize: 13),
        ),
      ),
      title: Text(
        track.title ?? 'Unknown Track',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
      subtitle: Row(
        children: [
          if (track.artist != null && showAlbum) ...[
            Text(track.artist!, style: TextStyle(color: Colors.grey[500], fontSize: 12)),
            Text(' • ', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
          ],
          Text(track.displayDuration, style: TextStyle(color: Colors.grey[500], fontSize: 12)),
        ],
      ),
      onTap: onTap,
    );
  }
}
