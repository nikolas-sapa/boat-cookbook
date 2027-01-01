"""Small string and list helpers."""


def slugify(text: str) -> str:
    """Lowercase text and join words with single hyphens."""
    words = [w for w in text.lower().split() if w]
    return "-".join(words)


def top_k(items: list[int], k: int) -> list[int]:
    """Return the k largest values, highest first.

    Raises ValueError when k is negative.
    """
    if k < 0:
        raise ValueError("k must be non-negative")
    return sorted(items, reverse=True)[:k]


def median(values: list[int]) -> float:
    """Return the median of a non-empty list.

    Raises ValueError on an empty list.
    """
    if not values:
        raise ValueError("values must not be empty")
    ordered = sorted(values)
    n = len(ordered)
    mid = n // 2
    if n % 2 == 1:
        return float(ordered[mid])
    return (ordered[mid - 1] + ordered[mid]) / 2
