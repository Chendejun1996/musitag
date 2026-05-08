"""
Tag Editor - Read/Write music file tags using mutagen
"""
import os
import mutagen


class TagEditor:
    """Read and edit music file tags"""

    def __init__(self, path: str):
        self.path = path
        self.audio = None
        self._load()

    def _load(self):
        if os.path.exists(self.path):
            try:
                self.audio = mutagen.File(self.path, easy=True)
            except:
                self.audio = None

    def read(self) -> dict:
        """Read all tags from the file"""
        if not self.audio:
            return {"error": "Cannot read file", "path": self.path}

        tags = self.audio.tags or {}
        info = self.audio.info

        result = {
            "path": self.path,
            "filename": os.path.basename(self.path),
            "title": self._get("title"),
            "artist": self._get("artist"),
            "album": self._get("album"),
            "tracknumber": self._get("tracknumber"),
            "discnumber": self._get("discnumber"),
            "genre": self._get("genre"),
            "year": self._get("date") or self._get("year"),
            "comment": self._get("comment"),
            "lyrics": self._get("lyrics"),
        }

        if info:
            result["duration"] = int(info.length)
            result["bitrate"] = int(info.bitrate / 1000) if hasattr(info, 'bitrate') and info.bitrate else 0
            result["codec"] = str(type(info).__name__).replace("Info", "").lower()

        return result

    def write(self, tags: dict) -> bool:
        """Write tags to the file"""
        if not self.audio:
            return False

        mapping = {
            "title": "title",
            "artist": "artist",
            "album": "album",
            "tracknumber": "tracknumber",
            "discnumber": "discnumber",
            "genre": "genre",
            "year": "date",
            "comment": "comment",
            "lyrics": "lyrics",
        }

        for key, tag_name in mapping.items():
            if key in tags and tags[key] is not None:
                val = tags[key]
                if tag_name == "tracknumber" and isinstance(val, (int, float)):
                    val = str(int(val))
                elif tag_name == "discnumber" and isinstance(val, (int, float)):
                    val = str(int(val))
                self.audio[tag_name] = str(val)

        try:
            self.audio.save()
            return True
        except Exception as e:
            print(f"Error saving tags to {self.path}: {e}")
            return False

    def _get(self, key):
        """Get a tag value safely"""
        tags = self.audio.tags or {}
        if key in tags:
            val = tags[key]
            if hasattr(val, '__iter__') and not isinstance(val, str):
                try:
                    return str(list(val)[0])
                except:
                    return str(val)
            return str(val)
        return ""
