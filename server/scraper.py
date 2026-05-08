"""
Scraper engine - fetch metadata from online music sources

Port of music-tag-web's scraping logic to async Python
"""
import io
import re
import json
import hashlib
from typing import Optional

import httpx
from PIL import Image

from config import DATA_DIR
from database import SessionLocal, Track, Album, Artist


class NetEaseClient:
    """NetEase Cloud Music scraper (ported from music-tag-web)"""

    BASE_URL = "https://music.163.com/"
    USER_AGENT = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"

    def __init__(self):
        self.covers_dir = DATA_DIR / "covers"
        self.covers_dir.mkdir(parents=True, exist_ok=True)

    async def search(self, query: str) -> list:
        """Search songs by title/artist"""
        url = self.BASE_URL + "weapi/cloudsearch/get/web"
        data = {
            "s": query,
            "type": 1,
            "limit": 10,
            "offset": 0,
        }

        async with httpx.AsyncClient(timeout=15) as client:
            try:
                resp = await client.post(
                    url,
                    data=self._encrypt(data),
                    headers={"User-Agent": self.USER_AGENT}
                )
                result = resp.json()

                songs = []
                for song in result.get("result", {}).get("songs", []):
                    artists = song.get("ar", [])
                    album = song.get("al", {})
                    album_img = album.get("picUrl", "")
                    year = song.get("publishTime", 0)
                    if year:
                        import datetime as dt
                        year = dt.datetime.fromtimestamp(year / 1000).year

                    songs.append({
                        "id": song["id"],
                        "title": song["name"],
                        "artist": artists[0]["name"] if artists else "",
                        "artist_id": artists[0]["id"] if artists else "",
                        "album": album.get("name", ""),
                        "album_id": album.get("id", ""),
                        "album_cover": album_img,
                        "year": year or "",
                    })
                return songs
            except Exception as e:
                print(f"NetEase search error: {e}")
                return []

    async def fetch_lyrics(self, song_id: int) -> str:
        """Fetch lyrics for a song"""
        url = self.BASE_URL + "api/song/lyric"
        async with httpx.AsyncClient(timeout=10) as client:
            try:
                resp = await client.get(
                    url,
                    params={"id": song_id, "lv": -1, "kv": -1, "tv": -1},
                    headers={"User-Agent": self.USER_AGENT}
                )
                data = resp.json()
                return data.get("lrc", {}).get("lyric", "")
            except:
                return ""

    async def download_cover(self, url: str) -> Optional[str]:
        """Download album cover and save locally"""
        if not url:
            return None
        async with httpx.AsyncClient(timeout=15) as client:
            try:
                resp = await client.get(url)
                img_data = resp.content
                img = Image.open(io.BytesIO(img_data))
                # Resize if too large
                if img.width > 500 or img.height > 500:
                    img.thumbnail((500, 500), Image.LANCZOS)
                # Save
                hash_key = hashlib.md5(url.encode()).hexdigest()[:12]
                path = self.covers_dir / f"netease_{hash_key}.jpg"
                img.save(str(path), "JPEG", quality=85)
                return str(path)
            except:
                return None

    def _encrypt(self, data: dict) -> dict:
        """Encrypt request data (simplified version)"""
        # Real encryption uses AES + RSA, but for basic search we can use the POST directly
        return data


class Scraper:
    """Main scraper orchestrator"""

    def __init__(self):
        self.netease = NetEaseClient()

    async def scrape_file(self, path: str) -> dict:
        """Scrape metadata for a single file"""
        import mutagen
        audio = mutagen.File(path, easy=True)
        if not audio:
            return {"error": "Cannot read file", "path": path}

        tags = audio.tags or {}
        title = str(tags.get("title", [""])[0]) if "title" in tags else ""
        artist = str(tags.get("artist", [""])[0]) if "artist" in tags else ""

        query = f"{title} {artist}".strip()
        if not query:
            return {"error": "No title or artist to search with"}

        # Search NetEase
        results = await self.netease.search(query)
        if not results:
            return {"error": "No results found", "query": query}

        best = results[0]
        result = {
            "title": best["title"],
            "artist": best["artist"],
            "album": best["album"],
            "year": best["year"],
            "album_cover_url": best["album_cover"],
        }

        # Download cover
        if best["album_cover"]:
            cover_path = await self.netease.download_cover(best["album_cover"])
            if cover_path:
                result["cover_path"] = cover_path

        # Fetch lyrics
        lyrics = await self.netease.fetch_lyrics(best["id"])
        if lyrics:
            result["lyrics"] = lyrics

        return result


def get_scraper() -> Scraper:
    return Scraper()
