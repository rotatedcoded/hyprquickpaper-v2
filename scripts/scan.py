import os, sys, glob, json, hashlib, subprocess
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
Image.MAX_IMAGE_PIXELS = None

CACHE_DIR = os.path.expanduser('~/.cache/quickshell/thumbs')
JSON_OUT = os.path.expanduser('~/.cache/quickshell/wallpapers.json')
STATIC_DIR = os.path.expanduser('~/Pictures/Wallpapers')
LIVE_DIR = os.path.expanduser('~/Pictures/LiveWallpapers')

os.makedirs(CACHE_DIR, exist_ok=True)

# Collect static wallpapers
static_files = []
if os.path.exists(STATIC_DIR):
    for root, _, files in os.walk(STATIC_DIR):
        for f in sorted(files):
            if f.lower().endswith(('.jpg', '.jpeg', '.png', '.webp', '.avif')):
                static_files.append(os.path.join(root, f))

# Collect live wallpapers
live_files = []
if os.path.exists(LIVE_DIR):
    for root, _, files in os.walk(LIVE_DIR):
        for f in sorted(files):
            if f.lower().endswith(('.mp4', '.webm', '.mkv')):
                live_files.append(os.path.join(root, f))

def process_static(file_path):
    mtime = os.path.getmtime(file_path)
    # Include resolution and quality in hash key to force update to crisp thumbnails
    key = f"static_720p_q92_{file_path}_{mtime}"
    h = hashlib.md5(key.encode('utf-8')).hexdigest()
    thumb_path = os.path.join(CACHE_DIR, f"{h}.jpg")
    
    if not os.path.exists(thumb_path) or os.path.getsize(thumb_path) == 0:
        try:
            with Image.open(file_path) as img:
                img.thumbnail((720, 1280), Image.Resampling.LANCZOS)
                if img.mode != 'RGB':
                    img = img.convert('RGB')
                img.save(thumb_path, 'JPEG', quality=92)
        except Exception:
            thumb_path = file_path

    filename = os.path.basename(file_path)
    name_no_ext = os.path.splitext(filename)[0]
    return {
        "path": file_path,
        "name": name_no_ext,
        "type": "static",
        "thumb": thumb_path
    }

def process_live(file_path):
    mtime = os.path.getmtime(file_path)
    key = f"live_720p_q92_{file_path}_{mtime}"
    h = hashlib.md5(key.encode('utf-8')).hexdigest()
    thumb_path = os.path.join(CACHE_DIR, f"{h}.jpg")

    if not os.path.exists(thumb_path) or os.path.getsize(thumb_path) == 0:
        cmd = [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-ss", "0", "-i", file_path, "-frames:v", "1",
            "-vf", "scale=720:-1", "-q:v", "2", thumb_path
        ]
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if not os.path.exists(thumb_path) or os.path.getsize(thumb_path) == 0:
            thumb_path = file_path

    filename = os.path.basename(file_path)
    name_no_ext = os.path.splitext(filename)[0]
    return {
        "path": file_path,
        "name": name_no_ext,
        "type": "live",
        "thumb": thumb_path
    }

with ThreadPoolExecutor(max_workers=8) as ex:
    static_results = list(ex.map(process_static, static_files))
    live_results = list(ex.map(process_live, live_files))

all_entries = static_results + live_results

tmp_json = JSON_OUT + ".tmp"
with open(tmp_json, 'w') as f:
    json.dump(all_entries, f, indent=2)

os.replace(tmp_json, JSON_OUT)
print(f"Scanned {len(static_results)} static and {len(live_results)} live wallpapers with crisp 720p thumbnails.")
