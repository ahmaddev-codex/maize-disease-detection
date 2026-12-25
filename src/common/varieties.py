"""The maize varieties OCR matches against, read from one file.

The list used to be hand-copied into `extractor.py` and `diseases.dart`, where
the two could drift apart silently. `data/reference/maize_varieties.csv` is now
the source (ADR-006); the Dart copy is generated from it by
`scripts/sync_varieties.py` and checked by a test in both languages.

Rows marked `verified=yes` are in NACGRAB's catalogue of released varieties.
Nothing in the app or the papers may describe the others as registered, or
attach a susceptibility claim to any of them (T53).
"""
from __future__ import annotations

import csv
from pathlib import Path
from typing import Dict, List

VARIETIES_CSV = Path(__file__).resolve().parents[2] / "data" / "reference" / "maize_varieties.csv"


def _rows(path: Path = VARIETIES_CSV) -> List[Dict[str, str]]:
    with path.open(newline="") as handle:
        # The file carries a comment header explaining its provenance.
        lines = [line for line in handle if not line.lstrip().startswith("#")]
    return list(csv.DictReader(lines))


def load_varieties(path: Path = VARIETIES_CSV) -> List[str]:
    """Variety names, in file order."""
    return [row["name"].strip() for row in _rows(path) if row.get("name", "").strip()]


def load_variety_records(path: Path = VARIETIES_CSV) -> List[Dict[str, str]]:
    """Full rows, including whether each name has been verified and against what."""
    return _rows(path)


def unverified_varieties(path: Path = VARIETIES_CSV) -> List[str]:
    """Names with no citable source yet."""
    return [r["name"].strip() for r in _rows(path) if r.get("verified", "").strip().lower() != "yes"]


KNOWN_VARIETIES: List[str] = load_varieties()

# The original list. The fusion model's input size and the synthetic tags behind
# the reported OCR figures depend on it, so it does not grow with the catalogue.
ORIGINAL_VARIETIES: List[str] = KNOWN_VARIETIES[:13]
