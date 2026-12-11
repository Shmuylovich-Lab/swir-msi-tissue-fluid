# Human-reader panel inputs and outputs

The human-reader exporter reads the populated run’s frozen project records and the locked tables `subjects.csv`, `paired_ablation.csv`, `ita_regression.csv`, `mask_overlap_summary.csv` and `nominal_measurements.csv`. Run it from this folder with the matching project as described in the [human-reader instructions](README.md).

| Panel | Human-reader result |
|---|---|
| A | Mean within-participant final SWIR minus photography ΔE and its participant-bootstrap 95% confidence interval |
| B | Final SWIR ΔE slope per 10° ITA and its HC3 95% confidence interval |
| C | Median wheal and background Dice versus Reader 1, with interquartile ranges |
| D | Each reader’s within-participant SWIR minus photography ΔE and the four-reader range for that participant |

The exporter writes 600-dpi PNG, vector PDF/SVG and editable MATLAB FIG files, selected source tables, participant ordering, a legend registry and output hashes to a new folder under the run’s figures directory. Use `'Resolution'` to set the export resolution and `'PanelLetters'` to toggle panel letters. Set `'ReserveSAMRows',false` to skip the additional templates that reserve space for model rows.
