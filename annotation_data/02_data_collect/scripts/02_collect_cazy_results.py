#!/usr/bin/env python3
# -*- coding: utf-8 -*-

"""
Collect CAZy .sum results into:
1. cazy_annotation_long.csv
2. cazy_raw_counts.csv
"""

from __future__ import annotations

import argparse
from pathlib import Path
import re
import pandas as pd


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Collect per-MAG CAZy summary files into count matrices."
    )
    parser.add_argument("--cazy-dir", required=True, help="Directory containing CAZy result files.")
    parser.add_argument("--output-dir", required=True, help="Output directory.")
    return parser.parse_args()


def infer_mag_id(path: Path) -> str:
    name = path.stem
    for suffix in ["_cazy", ".cazy"]:
        if name.endswith(suffix):
            return name.removesuffix(suffix)
    return name


def parse_cazy_family(text: str) -> str | None:
    match = re.search(r"(AA\d+|CBM\d+|CE\d+|GH\d+|GT\d+|PL\d+)", str(text))
    return match.group(1) if match else None


def parse_cazy_group(family: str) -> str:
    return re.sub(r"\d+$", "", family)


def read_sum_file(path: Path) -> pd.DataFrame:
    mag_id = infer_mag_id(path)

    rows = []
    with path.open("r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue

            parts = re.split(r"\t|,", line)
            family = parse_cazy_family(parts[0])

            # Support legacy .sum rows formatted as family, group, count.
            # If count is not in the third column, use the last numeric field.
            count = None
            if len(parts) >= 3:
                try:
                    count = float(parts[2])
                except ValueError:
                    count = None

            if count is None:
                numeric = []
                for p in parts:
                    try:
                        numeric.append(float(p))
                    except ValueError:
                        pass
                if numeric:
                    count = numeric[-1]

            if family is None or count is None:
                continue

            rows.append({
                "mag_id": mag_id,
                "cazy_family": family,
                "cazy_group": parse_cazy_group(family),
                "count": count,
                "source_file": str(path),
            })

    return pd.DataFrame(rows)


def main() -> None:
    args = parse_args()
    cazy_dir = Path(args.cazy_dir)
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    files = sorted(cazy_dir.rglob("*.sum"))
    if not files:
        raise FileNotFoundError(f"No CAZy .sum files found in: {cazy_dir}")

    records = []
    for path in files:
        df = read_sum_file(path)
        if not df.empty:
            records.append(df)

    if not records:
        raise ValueError("No valid CAZy annotations were parsed.")

    long_df = pd.concat(records, ignore_index=True)

    count_df = (
        long_df.groupby(["mag_id", "cazy_family"], as_index=False)["count"]
        .sum()
    )

    raw_counts = (
        count_df.pivot(index="mag_id", columns="cazy_family", values="count")
        .fillna(0)
        .reset_index()
    )

    # Store count-like feature columns as integers after rounding.
    feature_cols = [c for c in raw_counts.columns if c != "mag_id"]
    raw_counts[feature_cols] = raw_counts[feature_cols].round().astype(int)

    long_df.to_csv(output_dir / "cazy_annotation_long.csv", index=False)
    raw_counts.to_csv(output_dir / "cazy_raw_counts.csv", index=False)

    print("CAZy collection completed.")
    print(f"Input files: {len(files)}")
    print(f"MAGs: {raw_counts.shape[0]}")
    print(f"CAZy families: {raw_counts.shape[1] - 1}")
    print(f"Output: {output_dir / 'cazy_raw_counts.csv'}")


if __name__ == "__main__":
    main()
