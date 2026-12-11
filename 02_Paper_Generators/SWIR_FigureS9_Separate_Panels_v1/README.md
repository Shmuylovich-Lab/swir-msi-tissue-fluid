# Figure S9 — separate panels, no legends, v1

## Generated panels

The renderer exports **Figure_S9A** (no display stretch) and
**Figure_S9B** (with display stretch), each as:

- PNG: **2280 x 2190 pixels, 600 dpi**.
- PDF: vector export.
- SVG: vector export with editable text.

Each plotting area is square (2.755 x 2.755 inches), on a matching
3.8 x 3.65-inch canvas. Both axes have ticks only at **0, 0.5 and 1**.
Only these major positions have faint grid lines; there are no quarter-unit
ticks or minor grid lines. Curves and axis labels are thicker/larger than in
the original figure. The dotted diagonal denotes chance discrimination.

**No legends, line swatches, or AUC annotations are drawn inside either
panel.** Add the manual legends in BioRender using the lookup below.
The combined PNG preview is only for review; use the individual panel files
for assembly.

## Manual legend values

| Label | Color | Line | A: no stretch | B: with stretch |
| --- | --- | --- | ---: | ---: |
| Encoded SWIR | Purple #7E2F8E | Solid | **0.988** | 0.998 |
| Unencoded SWIR | Purple #7E2F8E | Dashed | 0.976 | 0.964 |
| Encoded VIS/NIR | Orange #C56A0C | Solid | **0.710** | **0.533** |
| Unencoded VIS/NIR | Orange #C56A0C | Dashed | 0.766 | 0.776 |
| Photography | Gray #74787F | Solid | 0.590 | 0.590 |

Bold numbers change from the earlier figure:

1. A, encoded SWIR: **0.997 -> 0.988**.
2. A, encoded VIS/NIR: **0.693 -> 0.710**.
3. B, encoded VIS/NIR: **0.479 -> 0.533**.

All other displayed AUC labels remain the same. The photograph curve is
identical in A and B. Full-precision AUCs, rounded labels, color codes, line
styles, and the old labels for change tracking are in
`source_data/legend_values.csv`.

The plotted curves come from the corrected saved ROC coordinates, not from
tracing the old figure or moving points to match a rounded AUC.

## Regenerate directly from the fresh locked MATLAB run

1. Extract the entire package **beside** `SWIR_MSI_Project`, outside its
   `code` folder. Do not replace existing pipeline files.
2. Set MATLAB's Current Folder to this extracted folder.
3. Run:

```matlab
RUN_FIGURE_S9_PANELS
```

The launcher explicitly selects `pure_v1_20261206_040628_b716861c`.
It reuses a valid `projectRoot`, finds the sibling project, or asks you to
select `SWIR_MSI_Project`. That run must already be locked.

Alternatively, with `projectRoot` already defined:

```matlab
FigureS9 = export_figure_s09_panels_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c", 'Resolution', 600);
disp(FigureS9.OutputFolder)
```

The exporter verifies its locked inputs through the core pipeline, then
creates a new output folder under the run's figure directory. It writes
individual PNG/PDF/SVG/FIG files, selected source tables, a fresh AUC legend
table, and source/code hashes. The new MATLAB legend table reads its AUCs
from that run; the old screenshot values are not hard-coded into the
exporter or used to draw the curves.

This is a figure-only operation. No images, ROIs, measurements, statistical
tests, or locked tables are changed. No measurement or statistics rerun is
needed.

To omit the panel letters and add them yourself in BioRender:

```matlab
FigureS9 = export_figure_s09_panels_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c", 'PanelLetters', false);
```

## Caption after adding the manual legends

**Figure S9. Full Delta E ROC comparison.** Pre-injection and five-minute
images were compared at the known site in the same 24 participants using
Reader 1's matched regions. A) Without display stretch. B) With display
stretch. Purple denotes SWIR and orange denotes visible/near-infrared
(VIS/NIR). Solid and dashed spectral curves denote encoded and unencoded
conditions. The conventional photography curve is unchanged across panels.
The legends report AUC estimates for each imaging condition. Table S1 reports
the corresponding 95% paired bootstrap confidence intervals.

This retains the supplied supplement's caption, with "legends" replacing
"insets" for clarity. Use the manuscript's normal Delta E symbol in Word.

## Source selections

Both panels use Reader 1, all 24 participants, the DeltaE_CIE76 metric, and
the reviewed matched pre/five-minute support. A uses the four spectral
`noStretch` conditions plus iPhone_RGB. B uses the four spectral
`historicalStretch` conditions plus the same iPhone_RGB series. Direction
is higher score = post; no curve is flipped.


## Rerender from the exported tables

Use Python 3.9 or later with NumPy and Matplotlib. Supply the `source_data` directory written by this figure’s MATLAB exporter. The Python renderer reads `roc_curves.csv` and `roc_summary.csv`. Run from this generator folder and choose an output directory for the panels.

```bash
python3 render_s9_reference.py --source-dir /path/to/matlab_export/source_data --output-dir /path/to/panels
```
