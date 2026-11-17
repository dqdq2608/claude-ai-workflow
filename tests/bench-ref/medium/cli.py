import sys

import storage
import todo


def main(argv):
    cmd, *rest = argv[1:] or ["list"]
    items = storage.load()
    if cmd == "add":
        todo.add(items, " ".join(rest))
        storage.save(items)
    elif cmd == "done":
        match = [i for i in items if str(i["id"]) == (rest or [""])[0]]
        if not match:
            print("no such item", file=sys.stderr)
            return 1
        match[0]["done"] = True
        storage.save(items)
    elif cmd == "list":
        for item in items:
            if "--pending" not in rest or not item.get("done"):
                print(todo.format_item(item))
    else:
        print(f"unknown command: {cmd}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
