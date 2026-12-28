"""Create only an absent Quick Actions store, with no group/world access."""
import os
import sys
import tempfile
from pathlib import Path


def initialize(directory):
    directory = Path(directory)
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    # Publish a complete array without replacing a concurrently created file.
    with tempfile.NamedTemporaryFile(dir=directory) as handle:
        handle.write(b"[]")
        handle.flush()
        try:
            os.link(handle.name, directory / "notes.json")
        except FileExistsError:
            pass


if __name__ == "__main__":
    try:
        initialize(sys.argv[1])
    except OSError:
        sys.exit(1)
