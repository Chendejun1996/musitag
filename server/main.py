"""
MusiTag - Subsonic API compatible streaming server
"""
import os
import re
import math
import hashlib
import datetime
from io import BytesIO
from typing import Optional

from fastapi import FastAPI, Depends, HTTPException, Query, Request, Response
from fastapi.responses import FileResponse, StreamingResponse, JSONResponse
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.orm import Session
from sqlalchemy import func, or_
import mutagen

from config import MUSIC_DIR, SUBSONIC_VERSION, SUBSONIC_NAME, AUDIO_EXTENSIONS
from database import init_db, get_db, Artist, Album, Track, Playlist, Folder
from scanner import MusicScanner
from tag_editor import TagEditor
from scraper import Scraper

app = FastAPI(title="MusiTag", version="0.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

scanner = MusicScanner()
scraper = Scraper()


# ─── Subsonic Auth ───────────────────────────────────────
def verify_subsonic_auth(request: Request):
    """Subsonic basic auth or query param auth"""
    params = dict(request.query_params)
    username = params.get("u", "")
    password = params.get("p", "")
    token = params.get("t", "")
    salt = params.get("s", "")

    if not username:
        auth = request.headers.get("Authorization", "")
        if auth.startswith("Basic "):
            import base64
            try:
                decoded = base64.b64decode(auth[6:]).decode()
                username, password = decoded.split(":", 1)
            except:
                pass

    # For now, accept any credentials (MVP mode)
    # TODO: real auth
    return username or "admin"


def subsonic_response(data: dict) -> dict:
    """Wrap response in Subsonic envelope"""
    return {
        "subsonic-response": {
            "status": "ok",
            "version": SUBSONIC_VERSION,
            "type": SUBSONIC_NAME,
            "serverVersion": "0.1.0",
            **data
        }
    }


# ─── Subsonic API Endpoints ──────────────────────────────

@app.get("/rest/ping")
@app.get("/rest/ping.view")
async def ping():
    return subsonic_response({})


@app.get("/rest/getLicense")
@app.get("/rest/getLicense.view")
async def get_license():
    return subsonic_response({
        "license": {
            "valid": True,
            "email": "musitag@local"
        }
    })


@app.get("/rest/getMusicFolders")
@app.get("/rest/getMusicFolders.view")
async def get_music_folders():
    return subsonic_response({
        "musicFolders": {
            "musicFolder": [
                {"id": 1, "name": "Music"}
            ]
        }
    })


@app.get("/rest/getIndexes")
@app.get("/rest/getIndexes.view")
async def get_indexes(db: Session = Depends(get_db)):
    artists = db.query(Artist).order_by(Artist.sort_name, Artist.name).all()

    # Group by first letter
    indexes = {}
    for artist in artists:
        name = artist.name or "?"
        first_char = name[0].upper() if name else "?"
        if re.match(r'[A-Z]', first_char):
            pass
        elif re.match(r'[a-z]', first_char):
            first_char = first_char.upper()
        elif re.match(r'[0-9]', first_char):
            first_char = "#"
        else:
            first_char = "?"

        if first_char not in indexes:
            indexes[first_char] = []
        indexes[first_char].append({
            "id": str(artist.id),
            "name": name,
            "artistId": str(artist.id),
            "coverArt": f"ar-{artist.id}" if artist.cover_path else None,
        })

    index_list = [
        {"name": letter, "artist": artists_list}
        for letter, artists_list in sorted(indexes.items())
    ]

    return subsonic_response({
        "indexes": {
            "lastModified": 0,
            "ignoredArticles": "",
            "index": index_list if index_list else None
        }
    })


@app.get("/rest/getArtists")
@app.get("/rest/getArtists.view")
async def get_artists(db: Session = Depends(get_db)):
    return await get_indexes(db)


@app.get("/rest/getArtist")
@app.get("/rest/getArtist.view")
async def get_artist(id: str = Query(...), db: Session = Depends(get_db)):
    artist = db.query(Artist).filter(Artist.id == int(id)).first()
    if not artist:
        raise HTTPException(404, "Artist not found")

    albums = db.query(Album).filter(Album.artist_id == artist.id).order_by(Album.year).all()
    album_list = []
    for a in albums:
        album_list.append({
            "id": str(a.id),
            "name": a.name or "未知专辑",
            "artist": artist.name,
            "artistId": str(artist.id),
            "coverArt": f"al-{a.id}",
            "songCount": a.song_count,
            "duration": int(a.duration),
            "created": a.created_at.isoformat() if a.created_at else None,
            "year": a.year or None,
            "genre": a.genre or None,
        })

    return subsonic_response({
        "artist": {
            "id": str(artist.id),
            "name": artist.name,
            "albumCount": len(albums),
            "coverArt": f"ar-{artist.id}" if artist.cover_path else None,
            "album": album_list if album_list else None,
        }
    })


@app.get("/rest/getAlbum")
@app.get("/rest/getAlbum.view")
async def get_album(id: str = Query(...), db: Session = Depends(get_db)):
    album = db.query(Album).filter(Album.id == int(id)).first()
    if not album:
        raise HTTPException(404, "Album not found")

    tracks = db.query(Track).filter(Track.album_id == album.id).order_by(Track.disc_number, Track.track_number).all()
    track_list = []
    for t in tracks:
        artist_name = t.artist.name if t.artist else album.artist.name if album.artist else "未知艺术家"
        track_list.append({
            "id": str(t.id),
            "parent": str(album.id),
            "title": t.title or t.path.split("/")[-1],
            "artist": artist_name,
            "album": album.name,
            "artistId": str(t.artist_id or album.artist_id or 0),
            "coverArt": f"al-{album.id}",
            "track": t.track_number or None,
            "discNumber": t.disc_number or None,
            "duration": int(t.duration),
            "bitRate": t.bit_rate,
            "contentType": t.mime_type or "audio/mpeg",
            "suffix": t.suffix or "mp3",
            "size": t.size,
            "year": t.year or None,
            "genre": t.genre or None,
            "path": t.path,
            "lyrics": t.lyrics or None,
            "playCount": t.play_count,
            "created": t.created_at.isoformat() if t.created_at else None,
        })

    return subsonic_response({
        "album": {
            "id": str(album.id),
            "name": album.name,
            "artist": album.artist.name if album.artist else "未知艺术家",
            "artistId": str(album.artist_id or 0),
            "coverArt": f"al-{album.id}",
            "songCount": len(tracks),
            "duration": int(album.duration),
            "created": album.created_at.isoformat() if album.created_at else None,
            "year": album.year or None,
            "genre": album.genre or None,
            "song": track_list if track_list else None,
        }
    })


@app.get("/rest/getSong")
@app.get("/rest/getSong.view")
async def get_song(id: str = Query(...), db: Session = Depends(get_db)):
    track = db.query(Track).filter(Track.id == int(id)).first()
    if not track:
        raise HTTPException(404, "Song not found")

    artist_name = track.artist.name if track.artist else "未知艺术家"
    album_name = track.album.name if track.album else "未知专辑"

    return subsonic_response({
        "song": {
            "id": str(track.id),
            "parent": str(track.album_id or 0),
            "title": track.title or track.path.split("/")[-1],
            "artist": artist_name,
            "album": album_name,
            "artistId": str(track.artist_id or 0),
            "coverArt": f"al-{track.album_id}",
            "track": track.track_number or None,
            "discNumber": track.disc_number or None,
            "duration": int(track.duration),
            "bitRate": track.bit_rate,
            "contentType": track.mime_type or "audio/mpeg",
            "suffix": track.suffix or "mp3",
            "size": track.size,
            "year": track.year or None,
            "genre": track.genre or None,
            "path": track.path,
        }
    })


@app.get("/rest/stream")
@app.get("/rest/stream.view")
async def stream(id: str = Query(...), maxBitRate: Optional[int] = Query(None), db: Session = Depends(get_db)):
    track = db.query(Track).filter(Track.id == int(id)).first()
    if not track:
        raise HTTPException(404, "Song not found")

    if not os.path.exists(track.path):
        raise HTTPException(404, f"File not found: {track.path}")

    # Update play count
    track.play_count += 1
    db.commit()

    content_type = track.mime_type or "audio/mpeg"
    return FileResponse(track.path, media_type=content_type, filename=os.path.basename(track.path))


@app.get("/rest/download")
@app.get("/rest/download.view")
async def download(id: str = Query(...), db: Session = Depends(get_db)):
    return await stream(id, db=db)


@app.get("/rest/getCoverArt")
@app.get("/rest/getCoverArt.view")
async def get_cover_art(id: str = Query(...), size: Optional[int] = Query(None)):
    """Get cover art by album or artist id (format: al-123 or ar-123)"""
    entity_type = "album"
    entity_id = id
    if id.startswith("al-"):
        entity_id = id[3:]
    elif id.startswith("ar-"):
        entity_type = "artist"
        entity_id = id[3:]

    db = next(get_db())
    try:
        if entity_type == "album":
            album = db.query(Album).filter(Album.id == int(entity_id)).first()
            if album and album.cover_path and os.path.exists(album.cover_path):
                return FileResponse(album.cover_path, media_type=album.cover_mime or "image/jpeg")
        else:
            artist = db.query(Artist).filter(Artist.id == int(entity_id)).first()
            if artist and artist.cover_path and os.path.exists(artist.cover_path):
                return FileResponse(artist.cover_path, media_type="image/jpeg")

        # Try embedded cover from tracks
        if entity_type == "album":
            track = db.query(Track).filter(Track.album_id == int(entity_id), Track.has_cover == True).first()
            if track and os.path.exists(track.path):
                try:
                    audio = mutagen.File(track.path)
                    if audio and audio.tags:
                        for tag_key in ["APIC:Cover", "APIC:", "covr", "metadata_block_picture"]:
                            if tag_key in audio:
                                pic_data = audio[tag_key].data if hasattr(audio[tag_key], 'data') else audio[tag_key]
                                return Response(content=pic_data, media_type="image/jpeg")
                except:
                    pass
    finally:
        db.close()

    # Transparent default cover
    raise HTTPException(404, "Cover art not found")


@app.get("/rest/search2")
@app.get("/rest/search2.view")
@app.get("/rest/search3")
@app.get("/rest/search3.view")
async def search(
    query: str = Query(default=""),
    artistCount: int = Query(default=20),
    artistOffset: int = Query(default=0),
    albumCount: int = Query(default=20),
    albumOffset: int = Query(default=0),
    songCount: int = Query(default=20),
    songOffset: int = Query(default=0),
    db: Session = Depends(get_db)
):
    q = f"%{query}%"

    # Artists
    artists = db.query(Artist).filter(Artist.name.ilike(q)).offset(artistOffset).limit(artistCount).all()
    artist_list = [{
        "id": str(a.id),
        "name": a.name,
        "albumCount": len(a.albums) if a.albums else 0,
        "coverArt": f"ar-{a.id}" if a.cover_path else None,
    } for a in artists]

    # Albums
    albums = db.query(Album).filter(Album.name.ilike(q)).offset(albumOffset).limit(albumCount).all()
    album_list = [{
        "id": str(a.id),
        "name": a.name,
        "artist": a.artist.name if a.artist else "",
        "artistId": str(a.artist_id or 0),
        "coverArt": f"al-{a.id}" if a.cover_path else None,
        "songCount": a.song_count,
        "duration": int(a.duration),
        "year": a.year or None,
        "genre": a.genre or None,
    } for a in albums]

    # Songs
    tracks = db.query(Track).filter(
        or_(Track.title.ilike(q), Track.path.ilike(q))
    ).offset(songOffset).limit(songCount).all()
    song_list = [{
        "id": str(t.id),
        "parent": str(t.album_id or 0),
        "title": t.title or os.path.basename(t.path),
        "artist": t.artist.name if t.artist else "",
        "album": t.album.name if t.album else "",
        "artistId": str(t.artist_id or 0),
        "coverArt": f"al-{t.album_id}" if t.album and t.album.cover_path else None,
        "duration": int(t.duration),
        "bitRate": t.bit_rate,
        "track": t.track_number or None,
        "year": t.year or None,
        "genre": t.genre or None,
        "size": t.size,
        "contentType": t.mime_type or "audio/mpeg",
        "suffix": t.suffix or "mp3",
        "path": t.path,
    } for t in tracks]

    return subsonic_response({
        "searchResult2": {
            "artist": artist_list if artist_list else None,
            "album": album_list if album_list else None,
            "song": song_list if song_list else None,
        }
    })


@app.get("/rest/getAlbumList")
@app.get("/rest/getAlbumList.view")
@app.get("/rest/getAlbumList2")
@app.get("/rest/getAlbumList2.view")
async def get_album_list(
    type: str = Query(default="newest"),
    size: int = Query(default=20),
    offset: int = Query(default=0),
    fromYear: Optional[int] = Query(None),
    toYear: Optional[int] = Query(None),
    genre: Optional[str] = Query(None),
    db: Session = Depends(get_db)
):
    query = db.query(Album)

    if type == "newest":
        query = query.order_by(Album.created_at.desc())
    elif type == "random":
        query = query.order_by(func.random())
    elif type == "alphabetical":
        query = query.order_by(Album.name)
    elif type == "byYear":
        if fromYear:
            query = query.filter(Album.year >= fromYear)
        if toYear:
            query = query.filter(Album.year <= toYear)
        query = query.order_by(Album.year.desc())
    elif type == "frequent":
        query = query.order_by(Album.song_count.desc())
    elif type == "recent":
        query = query.order_by(Album.updated_at.desc())

    if genre:
        query = query.filter(Album.genre.ilike(f"%{genre}%"))

    albums = query.offset(offset).limit(size).all()
    album_list = [{
        "id": str(a.id),
        "name": a.name,
        "artist": a.artist.name if a.artist else "",
        "artistId": str(a.artist_id or 0),
        "coverArt": f"al-{a.id}",
        "songCount": a.song_count,
        "duration": int(a.duration),
        "created": a.created_at.isoformat() if a.created_at else None,
        "year": a.year or None,
        "genre": a.genre or None,
    } for a in albums]

    return subsonic_response({
        "albumList2": {
            "album": album_list if album_list else None
        }
    })


@app.get("/rest/getPlaylists")
@app.get("/rest/getPlaylists.view")
async def get_playlists(db: Session = Depends(get_db)):
    playlists = db.query(Playlist).all()
    playlist_list = [{
        "id": str(p.id),
        "name": p.name,
        "comment": p.comment or "",
        "owner": p.owner,
        "public": p.is_public,
        "songCount": p.song_count,
        "duration": int(p.duration),
        "created": p.created_at.isoformat() if p.created_at else None,
    } for p in playlists]
    return subsonic_response({
        "playlists": {
            "playlist": playlist_list if playlist_list else None
        }
    })


@app.get("/rest/getPlaylist")
@app.get("/rest/getPlaylist.view")
async def get_playlist(id: str = Query(...), db: Session = Depends(get_db)):
    playlist = db.query(Playlist).filter(Playlist.id == int(id)).first()
    if not playlist:
        raise HTTPException(404, "Playlist not found")

    entries = db.query(Track).join(PlaylistTrack).filter(
        PlaylistTrack.playlist_id == playlist.id
    ).order_by(PlaylistTrack.sort_order).all()

    song_list = [{
        "id": str(t.id),
        "parent": str(t.album_id or 0),
        "title": t.title or os.path.basename(t.path),
        "artist": t.artist.name if t.artist else "",
        "album": t.album.name if t.album else "",
        "artistId": str(t.artist_id or 0),
        "duration": int(t.duration),
        "track": t.track_number or None,
        "year": t.year or None,
        "genre": t.genre or None,
        "size": t.size,
        "suffix": t.suffix or "mp3",
        "contentType": t.mime_type or "audio/mpeg",
        "path": t.path,
    } for t in entries]

    return subsonic_response({
        "playlist": {
            "id": str(playlist.id),
            "name": playlist.name,
            "owner": playlist.owner,
            "public": playlist.is_public,
            "songCount": len(song_list),
            "duration": int(playlist.duration),
            "created": playlist.created_at.isoformat() if playlist.created_at else None,
            "entry": song_list if song_list else None,
        }
    })


@app.get("/rest/getRandomSongs")
@app.get("/rest/getRandomSongs.view")
async def get_random_songs(size: int = Query(default=10), db: Session = Depends(get_db)):
    tracks = db.query(Track).order_by(func.random()).limit(size).all()
    song_list = [{
        "id": str(t.id),
        "parent": str(t.album_id or 0),
        "title": t.title or os.path.basename(t.path),
        "artist": t.artist.name if t.artist else "",
        "album": t.album.name if t.album else "",
        "duration": int(t.duration),
        "size": t.size,
        "suffix": t.suffix or "mp3",
        "contentType": t.mime_type or "audio/mpeg",
        "path": t.path,
    } for t in tracks]
    return subsonic_response({"randomSongs": {"song": song_list if song_list else None}})


@app.get("/rest/getStarred")
@app.get("/rest/getStarred.view")
@app.get("/rest/getStarred2")
@app.get("/rest/getStarred2.view")
async def get_starred(db: Session = Depends(get_db)):
    # MVP: return empty
    return subsonic_response({"starred2": {"artist": None, "album": None, "song": None}})


@app.get("/rest/getNowPlaying")
@app.get("/rest/getNowPlaying.view")
async def get_now_playing():
    return subsonic_response({"nowPlaying": {"entry": None}})


@app.get("/rest/getGenres")
@app.get("/rest/getGenres.view")
async def get_genres(db: Session = Depends(get_db)):
    genres = db.query(Track.genre, func.count(Track.id).label("count")).filter(
        Track.genre != "", Track.genre.isnot(None)
    ).group_by(Track.genre).all()

    genre_list = [{"songCount": c, "albumCount": 0, "value": g or ""} for g, c in genres]
    return subsonic_response({"genres": {"genre": genre_list if genre_list else None}})


# ─── MusiTag Specific API (刮削/标签管理) ──────────────────

@app.post("/api/scrape")
async def api_scrape(path: str = Query(...)):
    """Scrape a single file"""
    result = await scraper.scrape_file(path)
    return {"status": "ok", "result": result}


@app.post("/api/scrape/album")
async def api_scrape_album(album_id: int = Query(...), db: Session = Depends(get_db)):
    """Scrape all tracks in an album"""
    tracks = db.query(Track).filter(Track.album_id == album_id).all()
    results = []
    for t in tracks:
        result = await scraper.scrape_file(t.path)
        results.append(result)
    return {"status": "ok", "results": results}


@app.post("/api/scan")
async def api_scan():
    """Trigger full scan"""
    scanner.scan()
    return {"status": "ok", "message": "Scan started"}


@app.get("/api/stats")
async def api_stats(db: Session = Depends(get_db)):
    """Get library statistics"""
    artist_count = db.query(func.count(Artist.id)).scalar() or 0
    album_count = db.query(func.count(Album.id)).scalar() or 0
    track_count = db.query(func.count(Track.id)).scalar() or 0
    total_duration = db.query(func.sum(Track.duration)).scalar() or 0
    total_size = db.query(func.sum(Track.size)).scalar() or 0
    return {
        "artists": artist_count,
        "albums": album_count,
        "tracks": track_count,
        "totalDuration": total_duration,
        "totalSize": total_size,
    }


@app.get("/api/scrape/status")
async def api_scrape_status(db: Session = Depends(get_db)):
    """List tracks without covers (need scraping)"""
    tracks = db.query(Track).filter(
        Track.has_cover == False
    ).order_by(Track.created_at.desc()).limit(100).all()

    return [{
        "id": t.id,
        "title": t.title or os.path.basename(t.path),
        "path": t.path,
        "album": t.album.name if t.album else "",
    } for t in tracks]


@app.get("/api/tags/{track_id}")
async def api_get_tags(track_id: int, db: Session = Depends(get_db)):
    """Get editable tags for a track"""
    track = db.query(Track).filter(Track.id == track_id).first()
    if not track:
        raise HTTPException(404)
    editor = TagEditor(track.path)
    return editor.read()


@app.post("/api/tags/{track_id}")
async def api_save_tags(track_id: int, tags: dict, db: Session = Depends(get_db)):
    """Save edited tags for a track"""
    track = db.query(Track).filter(Track.id == track_id).first()
    if not track:
        raise HTTPException(404)
    editor = TagEditor(track.path)
    saved = editor.write(tags)
    if saved:
        # Re-scan this track
        scanner.scan_file(track.path, db)
    return {"status": "ok" if saved else "error"}


@app.on_event("startup")
async def startup():
    """Initialize on startup"""
    init_db()
    # Run initial scan
    scanner.scan()
    print(f"📡 MusiTag server ready on http://0.0.0.0:8765")
    print(f"   Subsonic API: http://0.0.0.0:8765/rest/ping")


@app.get("/health")
async def health():
    return {"status": "ok", "version": "0.1.0", "service": "MusiTag"}


# ─── Entry Point ──────────────────────────────────────────
if __name__ == "__main__":
    import uvicorn
    import os
    host = os.environ.get("MUSITAG_HOST", "0.0.0.0")
    port = int(os.environ.get("MUSITAG_PORT", "8765"))
    uvicorn.run(app, host=host, port=port, log_level="info")
