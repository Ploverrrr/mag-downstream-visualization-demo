#!/usr/bin/env python3
# -*- coding: utf-8 -*-

"""
Collect KEGG/KOfamScan annotation results into:
1. kegg_annotation_long.csv
2. kegg_raw_counts.csv

Design notes:
- Do not rely on a fixed number of columns.
- Detect K00000-format KO identifiers line by line.
- Do not hard-code private paths, MAG counts, or KO counts.
"""

from __future__ import annotations

import argparse
from pathlib import Path
import re
import pandas as pd


KO_PATTERN = re.compile(r"\bK\d{5}\b")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Collect per-MAG KEGG annotation results into count matrices."
    )
    parser.add_argument("--kegg-dir", required=True, help="Directory containing KEGG result folders.")
    parser.add_argument("--output-dir", required=True, help="Output directory for collected tables.")
    return parser.parse_args()


def find_kegg_files(kegg_dir: Path) -> list[Path]:
    """
    Read one core KO-gene table per MAG.

    The upstream KEGG workflow can produce several file types:
    - *_kegg.txt                         <- core table to read
    - *_kegg_raw.txt                     <- raw KofamScan output; may duplicate *_kegg.txt
    - *_kegg_annotation.txt              <- KO annotation table; not used for counting
    - *_kegg_pathway*.txt                <- pathway-level results; not used for KO counting

    Therefore, this function prioritizes *_kegg.txt within each MAG directory.
    """
    selected: dict[str, Path] = {}

    # Prioritize strictly named core files such as bin.X_kegg.txt.
    for path in sorted(kegg_dir.rglob("*_kegg.txt")):
        if not path.is_file():
            continue

        name = path.name.lower()

        # Exclude non-core tables explicitly.
        if any(keyword in name for keyword in ["raw", "annotation", "pathway", "num", "level", "mapping"]):
            continue

        mag_id = infer_mag_id(path)
        selected[mag_id] = path

    # Fall back to *_kegg_raw.txt only when no *_kegg.txt files are available.
    if not selected:
        for path in sorted(kegg_dir.rglob("*_kegg_raw.txt")):
            if not path.is_file():
                continue
            mag_id = infer_mag_id(path)
            selected[mag_id] = path

    return [selected[mag_id] for mag_id in sorted(selected)]


def infer_mag_id(path: Path) -> str:
    """
    Prefer the parent directory name for paths such as result/kegg/bin.1/bin.1_kegg.txt.
    """
    parent = path.parent.name
    if parent not in {"kegg", "result", "."}:
        return parent

    name = path.stem
    for suffix in [
        "_kegg",
        "_ko",
        "_kegg_raw",
        "_kegg_result",
    ]:
        if name.endswith(suffix):
            return name.removesuffix(suffix)

    return name


def parse_line_for_record(line: str) -> tuple[str | None, str]:
    """
    Extract a KO ID from a free-form line.
    Use the first non-KO field as a fallback gene_id.
    """
    line = line.strip()
    if not line or line.startswith("#"):
        return None, ""

    ko_match = KO_PATTERN.search(line)
    if not ko_match:
        return None, ""

    ko_id = ko_match.group(0)

    # Split on tabs, spaces, or commas and use the first non-KO token as gene_id.
    parts = re.split(r"[\t,\s]+", line)
    gene_id = ""
    for part in parts:
        part = part.strip()
        if not part:
            continue
        if part == ko_id:
            continue
        if KO_PATTERN.fullmatch(part):
            continue
        gene_id = part
        break

    return ko_id, gene_id


def read_kegg_file(path: Path, mag_id: str) -> pd.DataFrame:
    rows = []

    with path.open("r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            ko_id, gene_id = parse_line_for_record(line)
            if ko_id is None:
                continue

            rows.append({
                "mag_id": mag_id,
                "ko_id": ko_id,
                "gene_id": gene_id,
                "source_file": str(path),
            })

    return pd.DataFrame(rows)


def main() -> None:
    args = parse_args()
    kegg_dir = Path(args.kegg_dir)
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    files = find_kegg_files(kegg_dir)
    if not files:
        raise FileNotFoundError(f"No KEGG annotation files found in: {kegg_dir}")

    records = []
    skipped = 0

    for path in files:
        mag_id = infer_mag_id(path)
        df = read_kegg_file(path, mag_id)
        if df.empty:
            skipped += 1
            continue
        records.append(df)

    if not records:
        raise ValueError("No valid KO annotations were parsed from candidate files.")

    long_df = pd.concat(records, ignore_index=True)

    # Avoid over-counting repeated lines within one file.
    long_df = long_df.drop_duplicates(
        subset=["mag_id", "ko_id", "gene_id", "source_file"]
    )

    count_df = (
        long_df.groupby(["mag_id", "ko_id"])
        .size()
        .reset_index(name="count")
    )

    raw_counts = (
        count_df.pivot(index="mag_id", columns="ko_id", values="count")
        .fillna(0)
        .astype(int)
        .reset_index()
    )

    long_df.to_csv(output_dir / "kegg_annotation_long.csv", index=False)
    raw_counts.to_csv(output_dir / "kegg_raw_counts.csv", index=False)

    print("KEGG collection completed.")
    print(f"Candidate files: {len(files)}")
    print(f"Skipped empty/no-KO files: {skipped}")
    print(f"MAGs: {raw_counts.shape[0]}")
    print(f"KOs: {raw_counts.shape[1] - 1}")
    print(f"Output: {output_dir / 'kegg_raw_counts.csv'}")


if __name__ == "__main__":
    main()
