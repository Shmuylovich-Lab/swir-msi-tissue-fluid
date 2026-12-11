# Figure 7C/D style preview

Use Python, NumPy and Matplotlib with the separately supplied corrected ROC coordinate and summary tables for reference run `pure_v1_20261205_001438_738e3f5e`, correction `coverage_v27_d7297f05-923b-461e-b6e2-f6355e72727c`. The script labels its output with that historical reference. From this preview directory, run

```bash
python3 make_roc_style_preview.py --curves /path/to/roc_curves_selected_source.csv --summary /path/to/roc_summary_selected_source.csv --out /path/to/preview_output
```

The script verifies 12 saved ROC series for Reader 1 across the 24 participants, then writes a PNG, PDF, selected curve and summary rows, and their provenance. The full MATLAB exporter in the parent directory generates the panel A images, regression panel B, ROC panels and legends from its selected locked run.
