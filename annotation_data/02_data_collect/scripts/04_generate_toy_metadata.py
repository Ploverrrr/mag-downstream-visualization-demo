#!/usr/bin/env python3
# -*- coding: utf-8 -*-

"""
Generate public-safe toy metadata from MAG IDs in raw count tables.

Outputs:
1. abundance_demo.csv
2. design_demo.csv
3. taxonomy_demo.csv

Notes:
- abundance contains simulated values for demonstrating weighted matrix calculations.
- taxonomy contains toy labels and does not represent real MAG classification.
- design is a simple example with six samples and two groups by default.
"""

from __future__ import annotations

import argparse
from pathlib import Path
import numpy as np
import pandas as pd


TOY_TAXA = [
    ("Bacteria", "Pseudomonadota", "Gammaproteobacteria", "Burkholderiales", "Comamonadaceae", "Toygenus_A", "sp."),
    ("Bacteria", "Pseudomonadota", "Alphaproteobacteria", "Rhizobiales", "Rhizobiaceae", "Toygenus_B", "sp."),
    ("Bacteria", "Bacillota", "Bacilli", "Bacillales", "Bacillaceae", "Toygenus_C", "sp."),
    ("Bacteria", "Actinomycetota", "Actinomycetia", "Micrococcales", "Micrococcaceae", "Toygenus_D", "sp."),
    ("Bacteria", "Bacteroidota", "Bacteroidia", "Flavobacteriales", "Flavobacteriaceae", "Toygenus_E", "sp."),
    ("Bacteria", "Acidobacteriota", "Acidobacteriae", "Acidobacteriales", "Acidobacteriaceae", "Toygenus_F", "sp."),
    ("Bacteria", "Chloroflexota", "Anaerolineae", "Anaerolineales", "Anaerolineaceae", "Toygenus_G", "sp."),
    ("Bacteria", "Planctomycetota", "Planctomycetia", "Pirellulales", "Pirellulaceae", "Toygenus_H", "sp."),
    ("Bacteria", "Verrucomicrobiota", "Verrucomicrobiae", "Verrucomicrobiales", "Verrucomicrobiaceae", "Toygenus_I", "sp."),
    ("Bacteria", "Nitrospirota", "Nitrospiria", "Nitrospirales", "Nitrospiraceae", "Toygenus_J", "sp."),
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Generate public-safe toy metadata.")
    parser.add_argument("--data-dir", required=True, help="Directory containing raw count tables.")
    parser.add_argument("--samples", type=int, default=6, help="Number of toy samples.")
    parser.add_argument("--groups", type=int, default=2, help="Number of toy groups.")
    parser.add_argument("--seed", type=int, default=42, help="Random seed.")
    return parser.parse_args()


def collect_mag_ids(data_dir: Path) -> list[str]:
    mag_ids = set()

    for filename in ["kegg_raw_counts.csv", "cazy_raw_counts.csv", "cog_raw_counts.csv"]:
        path = data_dir / filename
        if path.exists():
            df = pd.read_csv(path)
            if "mag_id" in df.columns:
                mag_ids.update(df["mag_id"].astype(str).tolist())

    if not mag_ids:
        raise ValueError("No MAG IDs found from raw count tables.")

    return sorted(mag_ids, key=lambda x: [int(t) if t.isdigit() else t for t in x.replace(".", ".").split(".")])


def make_design(sample_ids: list[str], group_count: int) -> pd.DataFrame:
    group_names = [f"group_{chr(ord('a') + i)}" for i in range(group_count)]

    rows = []
    for i, sample_id in enumerate(sample_ids):
        group_index = min(i * group_count // len(sample_ids), group_count - 1)
        rows.append({
            "sample_id": sample_id,
            "group": group_names[group_index],
        })

    return pd.DataFrame(rows)


def make_abundance(mag_ids: list[str], sample_ids: list[str], seed: int) -> pd.DataFrame:
    rng = np.random.default_rng(seed)

    # Normalize toy abundance values within each sample to sum to 1.
    matrix = rng.gamma(shape=2.0, scale=1.0, size=(len(mag_ids), len(sample_ids)))
    matrix = matrix / matrix.sum(axis=0, keepdims=True)

    df = pd.DataFrame(matrix, columns=sample_ids)
    df.insert(0, "mag_id", mag_ids)

    return df.round(6)


def make_taxonomy(mag_ids: list[str]) -> pd.DataFrame:
    rows = []

    for i, mag_id in enumerate(mag_ids):
        domain, phylum, class_name, order, family, genus, species = TOY_TAXA[i % len(TOY_TAXA)]
        rows.append({
            "mag_id": mag_id,
            "domain": domain,
            "phylum": phylum,
            "class": class_name,
            "order": order,
            "family": family,
            "genus": genus,
            "species": species,
        })

    return pd.DataFrame(rows)


def main() -> None:
    args = parse_args()
    data_dir = Path(args.data_dir)
    data_dir.mkdir(parents=True, exist_ok=True)

    if args.samples < 2:
        raise ValueError("--samples must be at least 2.")
    if args.groups < 1:
        raise ValueError("--groups must be at least 1.")
    if args.groups > args.samples:
        raise ValueError("--groups cannot exceed --samples.")

    mag_ids = collect_mag_ids(data_dir)
    sample_ids = [f"sample_{i:02d}" for i in range(1, args.samples + 1)]

    abundance = make_abundance(mag_ids, sample_ids, args.seed)
    design = make_design(sample_ids, args.groups)
    taxonomy = make_taxonomy(mag_ids)

    abundance.to_csv(data_dir / "abundance_demo.csv", index=False)
    design.to_csv(data_dir / "design_demo.csv", index=False)
    taxonomy.to_csv(data_dir / "taxonomy_demo.csv", index=False)

    print("Toy metadata generated.")
    print(f"MAGs: {len(mag_ids)}")
    print(f"Samples: {len(sample_ids)}")
    print(f"Groups: {args.groups}")
    print(f"Output directory: {data_dir}")


if __name__ == "__main__":
    main()
