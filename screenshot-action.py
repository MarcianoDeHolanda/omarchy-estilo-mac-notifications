import os
import re
import stat
import subprocess
import sys
from pathlib import Path


def main():
    if len(sys.argv) != 4:
        return 2
    kind, filename, token = sys.argv[1:]
    source = Path(filename)
    if not source.is_absolute() or source.suffix.lower() != ".png":
        return 2
    if kind != "open" and (kind != "edit" or not re.fullmatch(r"[a-fA-F0-9]{32}", token)):
        return 2

    try:
        source = source.resolve(strict=True)
        if source.suffix.lower() != ".png":
            return 2
        fd = os.open(source, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        try:
            if not stat.S_ISREG(os.fstat(fd).st_mode) or os.read(fd, 8) != b"\x89PNG\r\n\x1a\n":
                return 2
        finally:
            os.close(fd)

        argv = ["/usr/bin/xdg-open", str(source)]
        if kind == "edit":
            argv = ["/usr/bin/omasnap", "--recent", token, str(source)]
        subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
    except (OSError, ValueError):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
