import os
import hashlib
import hmac
import stat
import tempfile
from pathlib import Path

MAX_PROFILE_SIZE = 1048576
CHUNK_SIZE = 32768


def read_profile(path):
    path = Path(path)

    flags = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
    fd = os.open(path, flags)

    with os.fdopen(fd, "rb") as handle:
        info = os.fstat(handle.fileno())

        if not stat.S_ISREG(info.st_mode):
            raise ValueError("Profile must be a regular file")

        if info.st_size > MAX_PROFILE_SIZE:
            raise ValueError("Profile file is too large")

        raw = handle.read(MAX_PROFILE_SIZE + 1)

        if len(raw) > MAX_PROFILE_SIZE:
            raise ValueError("Profile file is too large")

        return raw


def safe_destination(path, protected_directory):
    path = Path(path)

    if not path.is_absolute():
        raise ValueError("Destination must be an absolute path")

    protected = Path(protected_directory).resolve(strict=True)
    parent = path.parent.resolve(strict=True)
    destination = parent / path.name

    if destination.is_relative_to(protected):
        raise ValueError("Internal profile directory is protected")

    try:
        info = destination.lstat()
    except FileNotFoundError:
        return destination

    if stat.S_ISLNK(info.st_mode):
        raise ValueError("Symbolic link destinations are not allowed")

    if not stat.S_ISREG(info.st_mode):
        raise ValueError("Destination must be a regular file")

    if info.st_nlink > 1:
        raise ValueError("Hard-linked destinations are not allowed")

    return destination


def export_profile(source, destination, protected_directory,
                   overwrite=False, expected_digest=None):
    destination = safe_destination(
        destination, protected_directory
    )

    raw = read_profile(source)

    if expected_digest is not None:
        actual_digest = hashlib.sha256(raw).hexdigest()

        if not hmac.compare_digest(actual_digest, expected_digest):
            raise ValueError(
                "Active profiles changed during export. Please retry."
            )

    if destination.exists() and not overwrite:
        raise FileExistsError("Destination already exists")

    temporary = None

    try:
        with tempfile.NamedTemporaryFile(
            mode="wb",
            prefix=".touchpad-backup-",
            dir=destination.parent,
            delete=False,
        ) as handle:
            temporary = Path(handle.name)
            os.fchmod(handle.fileno(), 0o600)
            handle.write(raw)
            handle.flush()
            os.fsync(handle.fileno())

        if read_profile(temporary) != raw:
            raise OSError("Temporary backup verification failed")

        destination = safe_destination(
            destination, protected_directory
        )

        if overwrite:
            os.replace(temporary, destination)
        else:
            os.link(temporary, destination)

        if read_profile(destination) != raw:
            raise OSError("Backup verification failed")

        return destination

    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def main():
    import argparse
    import json

    parser = argparse.ArgumentParser(
        description="Touchpad Control filesystem helper"
    )

    commands = parser.add_subparsers(
        dest="command", required=True
    )

    reader = commands.add_parser("read")
    reader.add_argument("path")
    reader.add_argument("--offset", type=int, default=0)
    reader.add_argument("--expected-digest")

    exporter = commands.add_parser("export")
    exporter.add_argument("source")
    exporter.add_argument("destination")
    exporter.add_argument("protected_directory")
    exporter.add_argument(
        "--overwrite", action="store_true"
    )

    exporter.add_argument("--expected-digest")

    args = parser.parse_args()

    try:
        if args.command == "read":
            raw = read_profile(args.path)

            digest = hashlib.sha256(raw).hexdigest()

            if args.expected_digest is not None:
                if not hmac.compare_digest(
                    digest, args.expected_digest
                ):
                    raise ValueError(
                        "Profile changed during transfer. Please retry."
                    )

            raw.decode("utf-8")

            offset = args.offset

            if not 0 <= offset <= len(raw):
                raise ValueError("Invalid chunk offset")

            end = min(offset + CHUNK_SIZE, len(raw))

            # Avoid splitting a UTF-8 character.
            while end < len(raw) and raw[end] & 0xC0 == 0x80:
                end -= 1

            content = raw[offset:end].decode("utf-8")

            result = {
                "ok": True,
                "content": content,
                "digest": digest,
                "offset": offset,
                "nextOffset": end,
                "totalSize": len(raw),
                "complete": end == len(raw),
            }

        elif args.command == "export":
            destination = export_profile(
                args.source,
                args.destination,
                args.protected_directory,
                overwrite=args.overwrite,
                expected_digest=args.expected_digest,
            )

            result = {
                "ok": True,
                "path": str(destination),
            }

        print(json.dumps(result))
        return 0

    except (OSError, ValueError, RuntimeError) as error:
        print(json.dumps({
            "ok": False,
            "error": str(error),
        }))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
