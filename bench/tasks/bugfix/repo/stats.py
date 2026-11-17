def median(xs):
    if not xs:
        raise ValueError("median of empty list")
    s = sorted(xs)
    return s[len(s) // 2]
