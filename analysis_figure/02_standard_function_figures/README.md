# Standard Function Summary Figures

These modules are standard plotting templates for weighted functional potential summaries.

They read shared weighted matrices from:

```text
analysis_figure/data/
```

Use `annotation_data/02_data_collect/run_data_collect.sh` to build those tables from local annotation count matrices plus either public-safe demo abundance or user-provided abundance/design tables.

## Modules

| Module | Purpose |
| --- | --- |
| `01_kegg_weighted_summary/` | KEGG weighted feature summary |
| `02_cazy_weighted_summary/` | CAZy weighted family/class summary |
| `03_cog_category_summary/` | COG category weighted summary |

## Public-Safety Note

Weighted matrices and generated figures may encode private abundance patterns. They are ignored by default unless explicitly sanitized.
