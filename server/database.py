"""
MusiTag Database Models
"""
import datetime
from sqlalchemy import (
    create_engine, Column, Integer, String, Float, Boolean,
    DateTime, Text, ForeignKey, JSON, Table
)
from sqlalchemy.orm import declarative_base, relationship, sessionmaker

from config import DATABASE_URL

engine = create_engine(DATABASE_URL, echo=False)
SessionLocal = sessionmaker(bind=engine)
Base = declarative_base()


class Artist(Base):
    __tablename__ = "artists"

    id = Column(Integer, primary_key=True, autoincrement=True)
    name = Column(String(255), nullable=False, index=True, default="未知艺术家")
    sort_name = Column(String(255), default="")
    mbz_artist_id = Column(String(255), default="")
    cover_path = Column(String(512), default="")
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)

    albums = relationship("Album", back_populates="artist")
    tracks = relationship("Track", back_populates="artist")


class Album(Base):
    __tablename__ = "albums"

    id = Column(Integer, primary_key=True, autoincrement=True)
    name = Column(String(255), nullable=False, index=True, default="未知专辑")
    artist_id = Column(Integer, ForeignKey("artists.id"), nullable=True)
    year = Column(Integer, default=0)
    genre = Column(String(100), default="")
    song_count = Column(Integer, default=0)
    duration = Column(Float, default=0.0)
    cover_path = Column(String(512), default="")
    cover_mime = Column(String(50), default="")
    mbz_album_id = Column(String(255), default="")
    mbz_album_type = Column(String(50), default="")
    comment = Column(Text, default="")
    description = Column(Text, default="")
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)

    artist = relationship("Artist", back_populates="albums")
    tracks = relationship("Track", back_populates="album")


class Track(Base):
    __tablename__ = "tracks"

    id = Column(Integer, primary_key=True, autoincrement=True)
    title = Column(String(255), nullable=False, index=True, default="")
    path = Column(String(1024), nullable=False, unique=True)
    album_id = Column(Integer, ForeignKey("albums.id"), nullable=True)
    artist_id = Column(Integer, ForeignKey("artists.id"), nullable=True)
    track_number = Column(Integer, default=0)
    disc_number = Column(Integer, default=1)
    duration = Column(Float, default=0.0)
    size = Column(Integer, default=0)
    bit_rate = Column(Integer, default=0)
    suffix = Column(String(10), default="")
    mime_type = Column(String(50), default="")
    year = Column(Integer, default=0)
    genre = Column(String(100), default="")
    has_cover = Column(Boolean, default=False)
    lyrics = Column(Text, default="")
    comment = Column(Text, default="")
    play_count = Column(Integer, default=0)
    mbz_track_id = Column(String(255), default="")
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)

    album = relationship("Album", back_populates="tracks")
    artist = relationship("Artist", back_populates="tracks")


class Playlist(Base):
    __tablename__ = "playlists"

    id = Column(Integer, primary_key=True, autoincrement=True)
    name = Column(String(255), nullable=False)
    comment = Column(Text, default="")
    owner = Column(String(100), default="admin")
    is_public = Column(Boolean, default=False)
    duration = Column(Float, default=0.0)
    song_count = Column(Integer, default=0)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.datetime.utcnow, onupdate=datetime.datetime.utcnow)


class PlaylistTrack(Base):
    __tablename__ = "playlist_tracks"

    id = Column(Integer, primary_key=True, autoincrement=True)
    playlist_id = Column(Integer, ForeignKey("playlists.id"), nullable=False)
    track_id = Column(Integer, ForeignKey("tracks.id"), nullable=False)
    sort_order = Column(Integer, default=0)


class ScrapeCache(Base):
    __tablename__ = "scrape_cache"

    id = Column(Integer, primary_key=True, autoincrement=True)
    query = Column(String(512), nullable=False, index=True)
    source = Column(String(50), nullable=False)  # netease, migu
    result_json = Column(Text, nullable=False)
    created_at = Column(DateTime, default=datetime.datetime.utcnow)


class Folder(Base):
    """监控文件夹状态"""
    __tablename__ = "folders"

    id = Column(Integer, primary_key=True, autoincrement=True)
    path = Column(String(1024), nullable=False)
    is_directory = Column(Boolean, default=True)
    last_modified = Column(DateTime, default=datetime.datetime.utcnow)
    checked_at = Column(DateTime, default=datetime.datetime.utcnow)


def init_db():
    """Initialize database tables"""
    Base.metadata.create_all(engine)


def get_db():
    """Get database session"""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
