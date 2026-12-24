import sys
from datetime import date
from pathlib import Path


def main():
    message = " ".join(sys.argv[1:])
    if not message.strip() or "\n" in message or "\r" in message:
        sys.exit("メモを一行で指定してください。")

    path = Path(__file__).resolve().parent.parent / "memo.md"
    entry = f"- {date.today().isoformat()} {message}\n"
    with path.open("a+b") as memo:
        memo.seek(0, 2)
        if memo.tell():
            memo.seek(-1, 2)
            if memo.read(1) != b"\n":
                entry = "\n" + entry
        memo.write(entry.encode("utf-8"))


if __name__ == "__main__":
    main()
