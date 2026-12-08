"""TF-IDF + cosine similarity, in pure Python (no extra library).

Idea: two texts are similar if they share many words, and rare words
("kubernetes") count more than common ones ("team").
"""

import math
import re
import unicodedata
from collections import Counter

# Very common words (English + French) that say nothing about a job
STOPWORDS = set("""
a an the and or but of to in on at for with from by as is are was were be been
this that these those it its we you they he she our your their i me my us
will can could should would may might must have has had do does did not no
yes all any some more most other such than too very also into about over
under up down out off again further then once here there when where why how
what which who whom while during before after above below between through
job jobs team work working role position candidate candidates company year
years experience experienced strong good great new using use used able etc
le la les un une des du de d l et ou en au aux pour par sur dans avec sans
ce cet cette ces son sa ses leur leurs nous vous ils elles est sont etre
avoir a ont plus moins tres qui que quoi dont ou se ne pas
""".split())

_TOKEN = re.compile(r"[a-z0-9][a-z0-9+#.]*[a-z0-9+#]|[a-z0-9]")


def tokenize(text: str) -> list[str]:
    """'Développeur React.js, 3 ans' -> ['developpeur', 'react.js', 'ans']"""
    text = unicodedata.normalize("NFKD", text.lower())
    text = "".join(c for c in text if not unicodedata.combining(c))
    return [
        t for t in _TOKEN.findall(text)
        if t not in STOPWORDS and len(t) > 1 and not t.isdigit()
    ]


def _tfidf_vectors(docs: list[list[str]]) -> list[dict[str, float]]:
    """One TF-IDF vector per document (computed on this small corpus)."""
    n = len(docs)
    df = Counter()  # in how many documents each word appears
    for tokens in docs:
        df.update(set(tokens))

    vectors = []
    for tokens in docs:
        tf = Counter(tokens)
        vectors.append({
            # log-scaled frequency x inverse document frequency
            word: (1 + math.log(count)) * (math.log((1 + n) / (1 + df[word])) + 1)
            for word, count in tf.items()
        })
    return vectors


def _cosine(a: dict[str, float], b: dict[str, float]) -> float:
    if not a or not b:
        return 0.0
    if len(a) > len(b):
        a, b = b, a
    dot = sum(value * b.get(word, 0.0) for word, value in a.items())
    norm_a = math.sqrt(sum(v * v for v in a.values()))
    norm_b = math.sqrt(sum(v * v for v in b.values()))
    return dot / (norm_a * norm_b) if norm_a and norm_b else 0.0


def similarities(query: str, documents: list[str]) -> list[float]:
    """Cosine similarity (0..1) between the query and each document."""
    docs = [tokenize(query)] + [tokenize(d) for d in documents]
    vectors = _tfidf_vectors(docs)
    return [_cosine(vectors[0], v) for v in vectors[1:]]
