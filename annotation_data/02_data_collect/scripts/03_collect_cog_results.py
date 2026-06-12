#!/usr/bin/env python3
# -*- coding: utf-8 -*-

"""
Collect COG summary results into:
1. cog_annotation_long.csv
2. cog_raw_counts.csv
3. cog_category_annotation.csv

Design notes:
- Read only one-letter COG category counts from *_cog_sum.txt.
- Do not treat descriptions as matrix features.
- Add descriptions from a standard COG category map.
- Do not hard-code private paths.
"""

from __future__ import annotations

import argparse
from pathlib import Path
import re
import pandas as pd


COG_DESCRIPTION = {
    "A": "RNA processing and modification",
    "B": "Chromatin structure and dynamics",
    "C": "Energy production and conversion",
    "D": "Cell cycle control, cell division, chromosome partitioning",
    "E": "Amino acid transport and metabolism",
    "F": "Nucleotide transport and metabolism",
    "G": "Carbohydrate transport and metabolism",
    "H": "Coenzyme transport and metabolism",
    "I": "Lipid transport and metabolism",
    "J": "Translation, ribosomal structure and biogenesis",
    "K": "Transcription",
    "L": "Replication, recombination and repair",
    "M": "Cell wall/membrane/envelope biogenesis",
    "N": "Cell motility",
    "O": "Posttranslational modification, protein turnover, chaperones",
    "P": "Inorganic ion transport and metabolism",
    "Q": "Secondary metabolites biosynthesis, transport and catabolism",
    "R": "General function prediction only",
    "S": "Function unknown",
    "T": "Signal transduction mechanisms",
    "U": "Intracellular trafficking, secretion, and vesicular transport",
    "V": "Defense mechanisms",
    "W": "Extracellular structures",
    "X": "Mobilome: prophages, transposons",
    "Y": "Nuclear structure",
    "Z": "Cytoskeleton",
}

COG_CODE_PATTERN = re.compile(r"^[A-Z]$")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Collect per-MAG COG summary files.")
    parser.add_argument("--cog-dir", required=True, help="Directory containing COG result files.")
    parser.add_argument("--output-dir", required=True, help="Output directory.")
    return parser.parse_args()


def infer_mag_id(path: Path) -> str:
    name = path.stem
    for suffix in ["_cog_sum", "_cog"]:
        if name.endswith(suffix):
            return name.removesuffix(suffix)
    return path.parent.name if path.parent.name != "cog" else name


def find_cog_sum_files(cog_dir: Path) -> list[Path]:
    """
    Read only *_cog_sum.txt files.
    Do not read *_cog_sum_annotation.txt, so descriptions are not treated as features.
    """
    files = sorted(cog_dir.rglob("*_cog_sum.txt"))
    return files


def parse_count_line(line: str) -> tuple[str | None, float | None]:
    """
    Support formats such as:
    C    79
    C,79
    C    xxx    79
    """
    line = line.strip()
    if not line or line.startswith("#"):
        return None, None

    parts = re.split(r"\t|,|\s+", line)
    parts = [p.strip() for p in parts if p.strip()]

    code = None
    count = None

    for p in parts:
        if COG_CODE_PATTERN.match(p):
            code = p
            break

    # Use the last numeric field as the count.
    for p in reversed(parts):
        try:
            count = float(p)
            break
        except ValueError:
            continue

    if code is None or count is None:
        return None, None

    return code, count


def read_cog_sum_file(path: Path) -> pd.DataFrame:
    mag_id = infer_mag_id(path)
    rows = []

    with path.open("r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            code, count = parse_count_line(line)
            if code is None or count is None:
                continue

            rows.append({
                "mag_id": mag_id,
                "cog_category": code,
                "cog_description": COG_DESCRIPTION.get(code, ""),
                "count": int(round(count)),
                "source_file": str(path),
            })

    return pd.DataFrame(rows)


def main() -> None:
    args = parse_args()
    cog_dir = Path(args.cog_dir)
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    files = find_cog_sum_files(cog_dir)

    if not files:
        print(f"Warning: no *_cog_sum.txt files found in: {cog_dir}")
        pd.DataFrame(columns=["mag_id"]).to_csv(output_dir / "cog_raw_counts.csv", index=False)
        pd.DataFrame(columns=["mag_id", "cog_category", "cog_description", "count", "source_file"]).to_csv(
            output_dir / "cog_annotation_long.csv", index=False
        )
        pd.DataFrame(columns=["cog_category", "cog_description"]).to_csv(
            output_dir / "cog_category_annotation.csv", index=False
        )
        return

    records = []
    skipped = 0

    for path in files:
        df = read_cog_sum_file(path)
        if df.empty:
            skipped += 1
            continue
        records.append(df)

    if not records:
        raise ValueError("No valid COG records parsed from *_cog_sum.txt files.")

    long_df = pd.concat(records, ignore_index=True)

    count_df = (
        long_df.groupby(["mag_id", "cog_category"], as_index=False)["count"]
        .sum()
    )

    raw_counts = (
        count_df.pivot(index="mag_id", columns="cog_category", values="count")
        .fillna(0)
        .reset_index()
    )

    feature_cols = [c for c in raw_counts.columns if c != "mag_id"]
    raw_counts[feature_cols] = raw_counts[feature_cols].round().astype(int)

    raw_counts = raw_counts[["mag_id"] + sorted(feature_cols)]

    category_annotation = pd.DataFrame(
        [
            {"cog_category": code, "cog_description": desc}
            for code, desc in COG_DESCRIPTION.items()
            if code in feature_cols
        ]
    ).sort_values("cog_category")

    long_df.to_csv(output_dir / "cog_annotation_long.csv", index=False)
    raw_counts.to_csv(output_dir / "cog_raw_counts.csv", index=False)
    category_annotation.to_csv(output_dir / "cog_category_annotation.csv", index=False)

    print("COG collection completed.")
    print(f"Input files: {len(files)}")
    print(f"Skipped files: {skipped}")
    print(f"MAGs: {raw_counts.shape[0]}")
    print(f"COG categories: {raw_counts.shape[1] - 1}")
    print(f"Output: {output_dir / 'cog_raw_counts.csv'}")


if __name__ == "__main__":
    main()
