import sys


def count_lines(text):
    return len(text.splitlines())


def main(argv):
    print(count_lines(sys.stdin.read()))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
