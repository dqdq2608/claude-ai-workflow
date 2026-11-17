import sys


def count_lines(text):
    return len(text.splitlines())


def main(argv):
    text = sys.stdin.read()
    print(len(text.split()) if "--words" in argv[1:] else count_lines(text))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
