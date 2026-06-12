#!/usr/bin/env python3
# -*- coding: utf-8 -*-

"""
收集 KEGG/KOfamScan 注释结果，整理成：
1. kegg_annotation_long.csv
2. kegg_raw_counts.csv

设计原则：
- 不依赖固定列数
- 逐行识别 K00000 格式 KO
- 不写死私人路径、MAG 数量、KO 数量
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
    每个 MAG 只读取一个核心 KO-gene 表。

    当前上游 KEGG workflow 会产生多种文件：
    - *_kegg.txt                         <- 需要读取
    - *_kegg_raw.txt                     <- KofamScan raw，可能与 *_kegg.txt 重复
    - *_kegg_annotation.txt              <- KO annotation table，不用于计数
    - *_kegg_pathway*.txt                <- pathway 层级结果，不用于 KO 计数

    因此这里优先选择每个 MAG 目录下的 *_kegg.txt。
    """
    selected: dict[str, Path] = {}

    # 优先选择严格命名的核心文件：bin.X_kegg.txt
    for path in sorted(kegg_dir.rglob("*_kegg.txt")):
        if not path.is_file():
            continue

        name = path.name.lower()

        # 明确排除非核心表
        if any(keyword in name for keyword in ["raw", "annotation", "pathway", "num", "level", "mapping"]):
            continue

        mag_id = infer_mag_id(path)
        selected[mag_id] = path

    # 如果没有找到 *_kegg.txt，再兜底读取 *_kegg_raw.txt
    if not selected:
        for path in sorted(kegg_dir.rglob("*_kegg_raw.txt")):
            if not path.is_file():
                continue
            mag_id = infer_mag_id(path)
            selected[mag_id] = path

    return [selected[mag_id] for mag_id in sorted(selected)]


def infer_mag_id(path: Path) -> str:
    """
    result/kegg/bin.1/bin.1_kegg.txt 这种结构优先用父目录名。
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
    从任意一行里提取 KO ID。
    gene_id 用第一个非 KO 字段兜底。
    """
    line = line.strip()
    if not line or line.startswith("#"):
        return None, ""

    ko_match = KO_PATTERN.search(line)
    if not ko_match:
        return None, ""

    ko_id = ko_match.group(0)

    # 用 tab/空格/逗号切分，找一个不像 KO 的字段作为 gene_id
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

    # 避免同一个文件里重复行导致过度计数：同 MAG + KO + gene + source 去重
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
