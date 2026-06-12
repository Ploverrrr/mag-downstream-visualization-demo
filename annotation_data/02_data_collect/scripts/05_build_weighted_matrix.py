#!/usr/bin/env python3
# -*- coding: utf-8 -*-

"""
Calculate weighted functional potential from a raw count matrix and toy abundance table.

Formula:
weighted_abundance(feature, sample)
= sum_over_MAG [ feature_count(MAG, feature) × abundance(MAG, sample) ]
"""

from __future__ import annotations

import argparse
from pathlib import Path
import pandas as pd


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Build weighted feature abundance matrices.")
    parser.add_argument("--raw-counts", required=True, help="Raw count matrix: mag_id + feature columns.")
    parser.add_argument("--abundance", required=True, help="MAG abundance table: mag_id + sample columns.")
    parser.add_argument("--design", required=True, help="Design table: sample_id, group.")
    parser.add_argument("--output-dir", required=True, help="Output directory.")
    parser.add_argument("--prefix", required=True, help="Output prefix, e.g. kegg, cazy, cog.")
    return parser.parse_args()


def validate_inputs(raw: pd.DataFrame, abundance: pd.DataFrame, design: pd.DataFrame) -> None:
    if "mag_id" not in raw.columns:
        raise ValueError("Raw count table must contain column: mag_id")
    if "mag_id" not in abundance.columns:
        raise ValueError("Abundance table must contain column: mag_id")
    if not {"sample_id", "group"}.issubset(design.columns):
        raise ValueError("Design table must contain columns: sample_id, group")

    sample_cols = [c for c in abundance.columns if c != "mag_id"]
    design_samples = set(design["sample_id"].astype(str))
    missing_in_design = sorted(set(sample_cols) - design_samples)

    if missing_in_design:
        raise ValueError(
            "These abundance sample columns are missing from design table: "
            + ", ".join(missing_in_design)
        )

    missing_abundance_mag = sorted(set(raw["mag_id"].astype(str)) - set(abundance["mag_id"].astype(str)))
    if missing_abundance_mag:
        raise ValueError(
            "These MAG IDs are in raw counts but missing from abundance table: "
            + ", ".join(missing_abundance_mag)
        )


def build_weighted(raw: pd.DataFrame, abundance: pd.DataFrame) -> pd.DataFrame:
    raw = raw.copy()
    abundance = abundance.copy()

    raw["mag_id"] = raw["mag_id"].astype(str)
    abundance["mag_id"] = abundance["mag_id"].astype(str)

    raw = raw.set_index("mag_id")
    abundance = abundance.set_index("mag_id")

    common_mags = raw.index.intersection(abundance.index)
    raw = raw.loc[common_mags]
    abundance = abundance.loc[common_mags]

    raw = raw.apply(pd.to_numeric, errors="coerce").fillna(0)
    abundance = abundance.apply(pd.to_numeric, errors="coerce").fillna(0)

    weighted = raw.T.dot(abundance)
    weighted.index.name = "feature_id"
    return weighted.reset_index()


def build_group_mean(weighted: pd.DataFrame, design: pd.DataFrame) -> pd.DataFrame:
    design = design.copy()
    design["sample_id"] = design["sample_id"].astype(str)
    design["group"] = design["group"].astype(str)

    sample_cols = [c for c in weighted.columns if c != "feature_id"]

    long_df = weighted.melt(
        id_vars="feature_id",
        value_vars=sample_cols,
        var_name="sample_id",
        value_name="weighted_abundance",
    )

    long_df = long_df.merge(design[["sample_id", "group"]], on="sample_id", how="left")

    group_df = (
        long_df.groupby(["feature_id", "group"], as_index=False)["weighted_abundance"]
        .mean()
    )

    wide_group = (
        group_df.pivot(index="feature_id", columns="group", values="weighted_abundance")
        .fillna(0)
        .reset_index()
    )

    return long_df, wide_group


def main() -> None:
    args = parse_args()

    raw_path = Path(args.raw_counts)
    abundance_path = Path(args.abundance)
    design_path = Path(args.design)
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    raw = pd.read_csv(raw_path)
    abundance = pd.read_csv(abundance_path)
    design = pd.read_csv(design_path)

    if raw.empty or raw.shape[1] <= 1:
        print(f"Warning: {raw_path} has no feature columns. Skipped.")
        return

    validate_inputs(raw, abundance, design)

    weighted = build_weighted(raw, abundance)
    long_df, group_df = build_group_mean(weighted, design)

    weighted.to_csv(output_dir / f"{args.prefix}_weighted_by_sample.csv", index=False)
    group_df.to_csv(output_dir / f"{args.prefix}_weighted_by_group.csv", index=False)
    long_df.to_csv(output_dir / f"{args.prefix}_weighted_long.csv", index=False)

    print(f"{args.prefix} weighted matrix completed.")
    print(f"Features: {weighted.shape[0]}")
    print(f"Samples: {weighted.shape[1] - 1}")
    print(f"Output directory: {output_dir}")


if __name__ == "__main__":
    main()
