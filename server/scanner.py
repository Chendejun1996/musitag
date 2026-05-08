"""
Music file scanner - watches directories and updates database
"""
import os
import time
import datetime

import mutagen
from sqlalchemy.orm import Session

from config import MUSIC_DIR, AUDIO_EXTENSIONS, IMAGE_EXTENSIONS
from database import SessionLocal, Artist, Album, Track, Folder


class MusicScanner:
    """Scans music directories and populates database"""

    def scan(self, db: Session = None):
        """Full scan of music directory"""
        if not os.path.exists(MUSIC_DIR):
            print(f"⚠️ Music directory not found: {MUSIC_DIR}")
            return

        close_db = False
        if db is None:
            db = SessionLocal()
            close_db = True

        try:
            start = time.time()
            scanned = 0
            for root, dirs, files in os.walk(MUSIC_DIR):
                for f in files:
                    ext = os.path.splitext(f)[1].lower()
                    if ext in AUDIO_EXTENSIONS:
                        path = os.path.join(root, f)
                        self.scan_file(path, db)
                        scanned += 1

            db.commit()
            elapsed = time.time() - start
            print(f"✅ Scan complete: {scanned} files in {elapsed:.1f}s")
        finally:
            if close_db:
                db.close()

    def scan_file(self, path: str, db: Session):
        """Scan a single audio file and update database"""
        if not os.path.exists(path):
            return None

        try:
            audio = mutagen.File(path, easy=False)
            if audio is None:
                return None

            tags = audio.tags or {}

            # Read tags
            title = self._get_tag(tags, "title", os.path.splitext(os.path.basename(path))[0])
            artist_name = self._get_tag(tags, "artist", "未知艺术家")
            album_name = self._get_tag(tags, "album", "未知专辑")
            track_num = self._get_tag_int(tags, "tracknumber", 0)
            disc_num = self._get_tag_int(tags, "discnumber", 1)
            genre = self._get_tag(tags, "genre", "")
            year = self._get_tag_int(tags, "date", 0) or self._get_tag_int(tags, "year", 0)
            duration = int(audio.info.length) if audio.info else 0
            size = os.path.getsize(path)
            bit_rate = int(audio.info.bitrate / 1000) if audio.info and hasattr(audio.info, 'bitrate') else 0
            suffix = os.path.splitext(path)[1][1:].lower()
            mime = f"audio/{suffix}" if suffix != "mp3" else "audio/mpeg"
            if suffix == "m4a":
                mime = "audio/mp4"
            elif suffix == "ogg":
                mime = "audio/ogg"
            elif suffix == "flac":
                mime = "audio/flac"
            elif suffix == "wma":
                mime = "audio/x-ms-wma"

            lyrics = self._get_tag(tags, "lyrics", "")
            comment = self._get_tag(tags, "comment", "")

            # Has embedded cover art?
            has_cover = any(
                key in tags for key in ["APIC:Cover", "APIC:", "covr", "metadata_block_picture"]
            ) or (hasattr(audio, 'pictures') and len(audio.pictures) > 0)

            # Get or create artist
            artist = db.query(Artist).filter(Artist.name == artist_name).first()
            if not artist:
                artist = Artist(name=artist_name, sort_name=artist_name.lower())
                db.add(artist)
                db.flush()

            # Get or create album
            album = db.query(Album).filter(
                Album.name == album_name,
                Album.artist_id == artist.id
            ).first()
            if not album:
                album = Album(
                    name=album_name,
                    artist_id=artist.id,
                    year=year,
                    genre=genre,
                )
                db.add(album)
                db.flush()

            # Extract cover art if available
            if has_cover and not album.cover_path:
                cover = self._extract_cover(path, audio)
                if cover:
                    album.cover_path = cover["path"]
                    album.cover_mime = cover["mime"]
                    db.flush()

            # Get or create track
            track = db.query(Track).filter(Track.path == path).first()
            if track:
                # Update existing
                track.title = title
                track.album_id = album.id
                track.artist_id = artist.id
                track.track_number = track_num
                track.disc_number = disc_num
                track.duration = duration
                track.size = size
                track.bit_rate = bit_rate
                track.suffix = suffix
                track.mime_type = mime
                track.year = year
                track.genre = genre
                track.has_cover = has_cover
                track.lyrics = lyrics
                track.comment = comment
            else:
                track = Track(
                    title=title,
                    path=path,
                    album_id=album.id,
                    artist_id=artist.id,
                    track_number=track_num,
                    disc_number=disc_num,
                    duration=duration,
                    size=size,
                    bit_rate=bit_rate,
                    suffix=suffix,
                    mime_type=mime,
                    year=year,
                    genre=genre,
                    has_cover=has_cover,
                    lyrics=lyrics,
                    comment=comment,
                )
                db.add(track)

            # Update album stats
            album_tracks = db.query(Track).filter(Track.album_id == album.id).count()
            album_duration = db.query(Track.duration).filter(Track.album_id == album.id).all()
            album.song_count = album_tracks
            album.duration = sum(d[0] for d in album_duration if d[0])

            return track

        except Exception as e:
            print(f"⚠️ Error scanning {path}: {e}")
            return None

    def _get_tag(self, tags, key, default=""):
        """Safely get a tag value"""
        for variant in [key, key.capitalize(), key.upper()]:
            if variant in tags:
                val = tags[variant]
                if hasattr(val, '__iter__') and not isinstance(val, str):
                    try:
                        return str(list(val)[0]) if val else default
                    except:
                        return str(val) if val else default
                return str(val) if val else default
        return default

    def _get_tag_int(self, tags, key, default=0):
        """Safely get a tag as integer"""
        val = self._get_tag(tags, key, "")
        if not val:
            return default
        try:
            return int(float(str(val).split("/")[0].strip()))
        except:
            return default

    def _extract_cover(self, path, audio):
        """Extract embedded cover art to file"""
        from PIL import Image
        import io

        pic_data = None
        mime = "image/jpeg"

        # Try different tag formats
        for tag_key in ["APIC:Cover", "APIC:", "covr", "metadata_block_picture"]:
            if tag_key in audio.tags:
                pic = audio.tags[tag_key]
                if hasattr(pic, 'data'):
                    pic_data = pic.data
                    mime = pic.mime if hasattr(pic, 'mime') and pic.mime else "image/jpeg"
                elif isinstance(pic, bytes):
                    pic_data = pic
                break

        if not pic_data:
            return None

        # Save cover to data dir
        from config import DATA_DIR
        covers_dir = DATA_DIR / "covers"
        covers_dir.mkdir(parents=True, exist_ok=True)

        ext_map = {
            "image/jpeg": ".jpg",
            "image/png": ".png",
            "image/gif": ".gif",
            "image/webp": ".webp",
        }
        ext = ext_map.get(mime, ".jpg")
        cover_filename = f"cover_{abs(hash(path))}{ext}"
        cover_path = str(covers_dir / cover_filename)

        try:
            img = Image.open(io.BytesIO(pic_data))
            # Resize to reasonable size
            if img.width > 500 or img.height > 500:
                img.thumbnail((500, 500), Image.LANCZOS)
            img.save(cover_path, quality=85)
            return {"path": cover_path, "mime": mime}
        except:
            # Save raw
            with open(cover_path, "wb") as f:
                f.write(pic_data)
            return {"path": cover_path, "mime": mime}

        return None
