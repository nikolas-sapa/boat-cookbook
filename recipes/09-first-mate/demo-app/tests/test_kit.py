import pytest

from minikit.kit import median, slugify, top_k


def test_slugify_joins_words_with_hyphens():
    assert slugify("Deck  One  Rigged") == "deck-one-rigged"


def test_top_k_returns_largest_first_and_rejects_negative():
    assert top_k([3, 9, 1, 7], 2) == [9, 7]
    with pytest.raises(ValueError):
        top_k([1], -1)


def test_median_handles_even_and_odd_and_empty():
    assert median([5]) == 5.0
    assert median([4, 1]) == 2.5
    with pytest.raises(ValueError):
        median([])
