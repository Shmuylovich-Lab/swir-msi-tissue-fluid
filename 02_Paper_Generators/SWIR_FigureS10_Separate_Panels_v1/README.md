# Figure S10 — four separate panels, no legends, v1

## Generated figure components

The renderer exports Figure_S10A, B, C and D separately as **PNG,
PDF and SVG**. Each PNG is **2280 x 2190 pixels at 600 dpi**. PDF and SVG
contain vector curves and editable text. The four panels match S8/S9:

- 3.8 x 3.65-inch canvas, with a square 2.755 x 2.755-inch plotting area.
- Both axes have only 0, 0.5 and 1 ticks and faint major grid lines.
- Thicker curves, bold axis labels and a dotted chance diagonal.
- **No legends, AUC annotations or legend swatches in the plots.**
- Panel letters and titles remain outside the axes.

The two-by-two preview is for review only. Import the individual components
into BioRender and add the legends using the values below.

## Manual legend: colors and line styles

| Component | Color | Unencoded | Encoded |
| --- | --- | --- | --- |
| Joint RGB | Purple #7E2F8E | Dashed | Solid |
| 1200 nm (SWIR) / 540 nm (VIS/NIR) | Red #B1524E | Dashed | Solid |
| 1300 nm (SWIR) / 650 nm (VIS/NIR) | Green #008373 | Dashed | Solid |
| 1600 nm (SWIR) / 850 nm (VIS/NIR) | Blue #246AA5 | Dashed | Solid for encoded SWIR only |
| Photography joint RGB reference | Gray #74787F | Solid reference in every panel | Same reference |

For an encoded component, the wavelength label identifies the band subtracted
from the 850 nm reference. The 850 nm VIS/NIR component is passed through
unchanged and is shown **once**, as the dashed blue reference. Keep a dash
in its Encoded legend column, as in the original figure.

**This figure uses Bhattacharyya distance, not Delta E.** The gray photography
reference has **AUC 0.585** in every panel. The 0.590 photography value in S9
belongs to a different score and is not the value for S10.

## Corrected AUC values

Bold entries have changed from the supplied old S10 image. All unencoded
values retain their previous three-decimal labels. Full precision, old
labels, colors and line styles are in `source_data/legend_values.csv`.

### A. SWIR, no display stretch

| Component | Unencoded | Encoded |
| --- | ---: | ---: |
| Joint RGB | 0.991 | **0.986** |
| 1200 nm | 0.429 | **0.613** |
| 1300 nm | 0.821 | **0.986** |
| 1600 nm | 0.740 | **0.741** |

Encoded replacements: 0.958 -> 0.986; 0.604 -> 0.613; 0.977 -> 0.986;
0.703 -> 0.741, in the row order above.

### B. SWIR, with display stretch

| Component | Unencoded | Encoded |
| --- | ---: | ---: |
| Joint RGB | 0.995 | 0.986 |
| 1200 nm | 0.411 | **0.597** |
| 1300 nm | 0.818 | **0.965** |
| 1600 nm | 0.720 | **0.727** |

Encoded component replacements: 0.595 -> 0.597; 0.960 -> 0.965;
0.703 -> 0.727. Joint RGB remains 0.986.

### C. VIS/NIR, no display stretch

| Component | Unencoded | Encoded |
| --- | ---: | ---: |
| Joint RGB | 0.684 | **0.684** |
| 540 nm | 0.377 | **0.472** |
| 650 nm | 0.644 | **0.786** |
| 850 nm reference | 0.425 | - |

Encoded replacements: 0.646 -> 0.684; 0.438 -> 0.472; 0.766 -> 0.786.
The encoded and unencoded joint RGB curves have **identical saved FPR/TPR
coordinates** in the corrected data. The solid purple curve therefore lies
on top of the dashed purple curve. Neither curve is shifted for display.

### D. VIS/NIR, with display stretch

| Component | Unencoded | Encoded |
| --- | ---: | ---: |
| Joint RGB | 0.668 | **0.641** |
| 540 nm | 0.380 | **0.462** |
| 650 nm | 0.623 | **0.755** |
| 850 nm reference | 0.415 | - |

Encoded replacements: 0.545 -> 0.641; 0.430 -> 0.462; 0.644 -> 0.755.

## Export directly from the fresh locked MATLAB run

In the extracted release, set the MATLAB Current Folder to `02_Paper_Generators/SWIR_FigureS10_Separate_Panels_v1`. Set `projectRoot` to the populated `SWIR_MSI_Project` containing the locked study run, or select it when the launcher prompts. The same launcher also works when the generator folder is installed beside a populated project.

Run the figure launcher.

```matlab
RUN_FIGURE_S10_PANELS
```

The launcher explicitly uses `pure_v1_20261206_040628_b716861c`, avoiding
stale workspace run IDs. It reuses a valid `projectRoot`, finds the sibling
project, or asks you to select `SWIR_MSI_Project`. The run must already be
locked through the normal pipeline.

Equivalent call with `projectRoot` already defined:

```matlab
FigureS10 = export_figure_s10_panels_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c", 'Resolution', 600);
disp(FigureS10.OutputFolder)
```

The MATLAB exporter reads and verifies the current locked ROC tables, then
writes PNG, vector PDF/SVG, editable FIG, the selected source tables, manual
legend values, and source/code hashes in a new figure-export folder.
All AUC numbers are taken from the selected run; none is hard-coded into
the MATLAB renderer. No images, ROIs, measurements or statistical tests are
regenerated, and no existing locked data are changed.

To add your own panel letters in BioRender:

```matlab
FigureS10 = export_figure_s10_panels_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c", 'PanelLetters', false);
```

## Existing caption remains applicable

**Figure S10. Full Bhattacharyya distance ROC comparison.** ROC curves compare
pre-injection and five-minute images at the known site in the same
24 participants, using Reader 1's matched regions. A-B) SWIR without and with
display stretch. C-D) VIS/NIR without and with display stretch. Purple denotes
joint RGB. Red, green, and blue denote the individual component BDs,
calculated as marginals of the same regularized joint RGB fit. For unencoded
SWIR, these components are the 1200, 1300, and 1600 nm images; for encoded
SWIR, they are the normalized 850-1200, 850-1300, and 850-1600 nm differences.
For unencoded VIS/NIR, they are the 540, 650, and 850 nm images; for encoded
VIS/NIR, they are the normalized 850-540 and 850-650 nm differences and the
unchanged 850 nm reference. Solid and dashed curves denote encoded and
unencoded conditions. The unchanged VIS/NIR 850 nm component is shown once
per panel. The photography joint RGB reference appears in every panel.
Table S1 reports the AUC estimates and 95% paired bootstrap confidence
intervals.

## Source selections

All source rows use Reader 1, all 24 participants, and reviewed matched
pre/five-minute support. The 33 unique condition/metric keys comprise
32 spectral results (eight processing conditions x four BD metrics) plus
one photography joint-RGB result. All 1650 ROC-coordinate rows and 33 AUC
summary rows are written to the export’s source tables. The figure draws 34 series across four panels:
the photograph is repeated, while two unchanged encoded VIS/NIR 850-nm
duplicates are omitted after checking their full curve identity.

`source_data/plot_registry.csv` defines the 34 plotted series and draw order.
`source_data/legend_values.csv` contains 36 entries, retaining the two
omitted references and recording a dash for their displayed encoded AUCs.


## Rerender from the exported tables

Use Python 3.9 or later with NumPy and Matplotlib. Supply the `source_data` directory written by this figure’s MATLAB exporter. The Python renderer reads `roc_curves.csv`, `roc_summary.csv`, and `plot_registry.csv`. Run from this generator folder and choose an output directory for the panels.

```bash
python3 render_s10_reference.py --source-dir /path/to/matlab_export/source_data --output-dir /path/to/panels
```
