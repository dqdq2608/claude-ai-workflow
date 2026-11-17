import sys

import storage
import todo


def main(argv):
    cmd, *rest = argv[1:] or ["list"]
    items = storage.load()
    if cmd == "add":
        todo.add(items, " ".join(rest))
        storage.save(items)
    elif cmd == "list":
        for item in items:
            print(todo.format_item(item))
    else:
        print(f"unknown command: {cmd}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
