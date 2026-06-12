#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import re
import sys
from collections import OrderedDict

if len(sys.argv) < 2:
    sys.stderr.write("Usage: python count_cazy.py <diamond_raw_file>\n")
    sys.exit(1)

cazy_counts = OrderedDict()
seen_queries = set()

for file_path in sys.argv[1:]:
    with open(file_path, "r", encoding="utf-8", errors="ignore") as infile:
        for line in infile:
            line = line.strip()
            if not line:
                continue

            fields = line.split()
            if len(fields) < 2:
                continue

            query_id = fields[0]
            subject_id = fields[1]

            if query_id in seen_queries:
                continue

            seen_queries.add(query_id)

            # Expected CAZy subject formats often contain family strings such as GH13, GT2, AA3, CE1, PL1, CBM50.
            # This parser is deliberately defensive because CAZy/DIAMOND subject IDs may differ between databases.
            match = re.search(r'(AA\d+|CBM\d+|CE\d+|GH\d+|GT\d+|PL\d+)', subject_id)

            if not match:
                continue

            cazy_family = match.group(1)

            if cazy_family not in cazy_counts:
                cazy_counts[cazy_family] = 0

            cazy_counts[cazy_family] += 1

print("entries\tgroup\tcount")

for family, count in cazy_counts.items():
    group_match = re.search(r'^\D+', family)
    group = group_match.group(0) if group_match else "Unknown"
    print(f"{family}\t{group}\t{count}")
