"""
MusiTag Backend Configuration
"""
import os
from pathlib import Path

# Base paths
BASE_DIR = Path(__file__).resolve().parent
DATA_DIR = BASE_DIR / "data"
MUSIC_DIR = os.environ.get("MUSIC_DIR", str(BASE_DIR / "music"))

# Server config
HOST = os.environ.get("HOST", "0.0.0.0")
PORT = int(os.environ.get("MUSITAG_PORT", "8765"))

# Database
DATABASE_URL = os.environ.get(
    "DATABASE_URL",
    f"sqlite:///{DATA_DIR}/musitag.db"
)

# Subsonic API
SUBSONIC_NAME = "MusiTag"
SUBSONIC_VERSION = "1.16.0"

# Scanner
SCAN_INTERVAL = int(os.environ.get("SCAN_INTERVAL", "300"))  # seconds
AUDIO_EXTENSIONS = {".mp3", ".flac", ".ogg", ".m4a", ".wma", ".wav", ".aac", ".opus"}
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".gif", ".webp"}

os.makedirs(DATA_DIR, exist_ok=True)
os.makedirs(MUSIC_DIR, exist_ok=True)
