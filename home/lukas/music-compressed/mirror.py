import base64
import errno
import os
import shutil
import stat
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from mutagen.flac import FLAC
from mutagen.oggopus import OggOpus


STAMP = "user.music-compressed"
COPY = {".mp3", ".jpg", ".jpeg", ".png"}


def raise_error(error):
    raise error


def files(root):
    for directory, folders, names in root.walk(on_error=raise_error):
        folders[:] = [name for name in folders if not name.startswith(".")]
        for name in names:
            path = directory / name
            if not name.startswith(".") and stat.S_ISREG(path.lstat().st_mode):
                yield path


def stamp(path):
    try:
        return os.getxattr(path, STAMP, follow_symlinks=False)
    except OSError as error:
        if error.errno == errno.ENODATA:
            return None
        raise


def encode_flac(source, output, bitrate):
    # opusenc otherwise puts album ReplayGain in the mandatory playback gain.
    subprocess.run(
        [
            "opusenc", "--quiet", "--bitrate", bitrate, "--vbr", "--comp", "10",
            "--discard-comments", "--discard-pictures", source, output,
        ],
        check=True,
    )
    flac = FLAC(source)
    opus = OggOpus(output)
    if abs(flac.info.length - opus.info.length) > 0.001:
        raise ValueError(f"Duration mismatch for {source}")

    for key, values in flac.items():
        if not key.startswith("replaygain_") and key not in opus:
            opus[key] = values
    for scope in ("track", "album"):
        gain = flac.get(f"replaygain_{scope}_gain")
        if gain:
            # Opus R128 tags use -23 LUFS instead of -18, in units of 1/256 dB.
            db = float(gain[0].lower().removesuffix("db").strip())
            opus[f"r128_{scope}_gain"] = str(round((db - 5) * 256))
    if flac.pictures:
        opus["metadata_block_picture"] = [
            base64.b64encode(pic.write()).decode("ascii") for pic in flac.pictures
        ]
    opus.save()


def update(source, target, bitrate):
    if target.resolve() != target:
        raise ValueError(f"Refusing to follow a symlink to {target}")
    original = source.stat()
    encode = source.suffix.lower() == ".flac"
    mode = bitrate if encode else "copy"
    signature = f"{original.st_size}:{original.st_mtime_ns}:{mode}".encode()
    if target.exists():
        previous = stamp(target)
        if previous is None:
            raise FileExistsError(f"Refusing to overwrite unmanaged file {target}")
        if previous == signature:
            return

    target.parent.mkdir(parents=True, exist_ok=True)
    # Syncthing ignores this temporary filename while the output is incomplete.
    with tempfile.NamedTemporaryFile(
        dir=target.parent, prefix=".syncthing.", suffix=".tmp", delete=False
    ) as handle:
        temp = Path(handle.name)
    try:
        if encode:
            encode_flac(source, temp, bitrate)
        else:
            shutil.copyfile(source, temp)
        current = source.stat()
        if not os.path.samestat(original, current) or original.st_ctime_ns != current.st_ctime_ns:
            raise RuntimeError(f"Source changed while processing {source}")
        os.setxattr(temp, STAMP, signature)
        temp.replace(target)
        print(f"Updated {target}", flush=True)
    finally:
        temp.unlink(missing_ok=True)


def remove_stale(destination, targets):
    for path in files(destination):
        if path in targets or stamp(path) is None:
            continue
        path.unlink()
        print(f"Removed {path}", flush=True)
        for directory in path.parents:
            if directory == destination:
                break
            try:
                directory.rmdir()
            except OSError as error:
                if error.errno == errno.ENOTEMPTY:
                    break
                raise


def mirror(source, destination, bitrate):
    if source.is_symlink() or destination.is_symlink() or not (source / ".stfolder").is_dir():
        raise ValueError("Expected a Syncthing music library and a separate output directory")
    targets = {}
    for path in files(source):
        relative = path.relative_to(source)
        if path.suffix.lower() == ".flac":
            relative = relative.with_suffix(".opus")
        elif path.suffix.lower() not in COPY:
            continue
        target = destination / relative
        if target in targets:
            raise ValueError(f"Multiple sources for {target}")
        targets[target] = path

    if not any(path.suffix.lower() in {".flac", ".mp3"} for path in targets.values()):
        raise ValueError("Refusing to mirror an empty library")

    destination.mkdir(exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        jobs = [pool.submit(update, path, target, bitrate) for target, path in targets.items()]
        for job in jobs:
            job.result()

    remove_stale(destination, targets)


if __name__ == "__main__":
    mirror(Path.home() / "music", Path.home() / "music-compressed", sys.argv[1])
    print("~/music-compressed is up to date.")
