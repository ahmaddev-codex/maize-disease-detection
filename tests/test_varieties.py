"""T53: one variety list, and honesty about what backs it.

The names were once hand-copied into `extractor.py` and `diseases.dart`, where
they could drift apart silently. Those marked verified are in NACGRAB's
catalogue; neither the app nor the papers may call the rest registered.
"""
import subprocess
import sys
from pathlib import Path

from src.common.varieties import (
    KNOWN_VARIETIES,
    ORIGINAL_VARIETIES,
    load_variety_records,
    load_varieties,
    unverified_varieties,
)

ROOT = Path(__file__).resolve().parents[1]


def test_the_list_is_read_from_the_reference_file():
    assert len(KNOWN_VARIETIES) == len(set(KNOWN_VARIETIES)) == 233
    assert "SAMMAZ 52" in KNOWN_VARIETIES
    assert KNOWN_VARIETIES[0] == "SAMMAZ 15"
    assert "EARLY THRIVING" in KNOWN_VARIETIES
    assert KNOWN_VARIETIES == load_varieties()


def test_every_row_records_whether_it_is_verified_and_against_what():
    for row in load_variety_records():
        assert row["name"].strip(), "a row with no name"
        assert row["verified"].strip().lower() in {"yes", "no"}
        assert row["source"].strip(), f"{row['name']} has no source column entry"


def test_unverified_names_are_not_quietly_presented_as_verified():
    unverified = unverified_varieties()
    assert set(unverified) <= set(KNOWN_VARIETIES)
    assert "OBA SUPER 2" in unverified  # sold widely, but not in the catalogue by name
    assert "SAMMAZ 15" not in unverified


def test_the_fusion_encoder_keeps_the_original_thirteen():
    from src.phase2_ocr.encoder import METADATA_DIM

    assert ORIGINAL_VARIETIES[0] == "SAMMAZ 15" and ORIGINAL_VARIETIES[12] == "EARLY THRIVING"
    assert METADATA_DIM == 17


def test_every_variety_is_read_back_as_itself():
    from src.phase2_ocr.extractor import _extract_variety

    wrong = {v: _extract_variety(v) for v in KNOWN_VARIETIES if _extract_variety(v) != v}
    assert not wrong


def test_the_extractor_uses_the_shared_list():
    from src.phase2_ocr.extractor import KNOWN_VARIETIES as extractor_list

    assert extractor_list is KNOWN_VARIETIES


def test_no_module_defines_its_own_variety_list():
    offenders = []
    for path in (ROOT / "src").rglob("*.py"):
        if "common/varieties.py" in str(path):
            continue
        for line in path.read_text().splitlines():
            stripped = line.strip()
            if stripped.startswith(("KNOWN_VARIETIES", "VARIETIES")) and "=" in stripped \
                    and "import" not in stripped:
                offenders.append(f"{path.name}: {stripped}")
    assert not offenders, "varieties are defined outside src/common:\n" + "\n".join(offenders)


def test_the_generated_dart_file_is_in_step_with_the_csv():
    result = subprocess.run(
        [sys.executable, "scripts/sync_varieties.py", "--check"],
        cwd=ROOT, capture_output=True, text=True,
    )
    assert result.returncode == 0, result.stderr
