# Figure S8 — separate panels, v1

This generator renders three manuscript figure components from the locked cohort run.

## Generated panels for BioRender

Use the exported panels for assembly. The Python command below writes them to the chosen output directory.

| Panel | Content | Files |
| --- | --- | --- |
| A | ITA < 10 degrees, 12 darker-group participants | Figure_S8A.png / .pdf / .svg |
| B | ITA >= 10 degrees, 12 lighter-group participants | Figure_S8B.png / .pdf / .svg |
| C | Corrected darker-minus-lighter differences | Figure_S8C.png / .pdf / .svg |

Each individual PNG is **2280 x 2190 pixels at 600 dpi** (3.8 x 3.65 inches).
PDF and SVG contain vector curves and labels. The PNGs are the easiest direct
import; the vector files allow enlargement without raster degradation.
`Figure_S8_preview.png` is only a combined overview.

Panels A and B have exactly **0, 0.5, and 1** on both axes; purple and gray
curves; thick lines; bold axis labels; an in-panel AUC legend; a dotted chance
diagonal; and no full grid. Panel C retains a numerical difference axis
(-20 to +10), because its values are measured in Delta E rather than ROC
probabilities. All panels use Delta E without a 76 subscript, as requested.

## Render directly from the fresh locked MATLAB run

In the extracted release, set the MATLAB Current Folder to `02_Paper_Generators/SWIR_FigureS8_Separate_Panels_v1`. Set `projectRoot` to the populated `SWIR_MSI_Project` containing the locked study run, or select it when the launcher prompts. The same launcher also works when the generator folder is installed beside a populated project.

Run the figure launcher.

```matlab
RUN_FIGURE_S8_PANELS
```

The launcher uses the explicit run ID
`pure_v1_20261206_040628_b716861c` and reuses a valid `projectRoot`, finds the
sibling project, or asks you to select `SWIR_MSI_Project`. The selected run
must already be locked with the normal pipeline lock step.

The equivalent function call, when `projectRoot` is already defined, is:

```matlab
FigureS8 = export_figure_s08_panels_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c", 'Resolution', 600);
disp(FigureS8.OutputFolder)
```

MATLAB exports PNG, vector PDF/SVG, and editable FIG files for each panel into
a new directory under that run's figure folder. It also saves the selected
tables, the displayed panel C values, and an export provenance record.
The existing run's measurements, statistics, and locked tables are unchanged.

Optional settings:

```matlab
% Omit A/B/C if you want to add the panel letters in BioRender:
FigureS8 = export_figure_s08_panels_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c", 'PanelLetters', false);
```

The figure code uses the project's `swir.figure_context` to verify its three
locked input tables. It performs no new encoding, measurement, regression,
bootstrap, or statistical test. Source AUCs are checked against the saved
ROC vertices before any panel is exported.

## Values and interpretation of the source columns

| Panel | Series | Displayed value |
| --- | --- | --- |
| A | Encoded SWIR AUC | 1.000 |
| A | Photography AUC | 0.590 |
| B | Encoded SWIR AUC | 0.993 |
| B | Photography AUC | 0.618 |
| C, upper | Mean SWIR Delta E: darker minus lighter | -5.13 [-16.34, 6.08] |
| C, lower | Mean SWIR-minus-photography gain: darker minus lighter | -5.31 [-16.63, 6.01] |

Panel C uses **pointwise 95% Welch confidence intervals**, the `CIL` and
`CIU` columns of `pigmentation_groups.csv`. These are not the separate
bootstrap intervals. When the engine stores `LPS minus DPS`, the exporter
uses `estimate = -MeanDifference_AminusB`, `low = -CIU`, and `high = -CIL`.
It checks the group identities before making that conversion.

Panels A/B use Reader 1's reviewed matched pre/five-minute support and the
saved subgroup ROC vertices. C uses Reader 1's nominal five-minute group
contrasts. Those measurement sets intentionally follow the manuscript's
analysis definitions.

## Caption

**Figure S8. Exploratory comparisons by pigmentation group.** A-B) Known-site
Delta E ROC curves for final encoded, display-stretched SWIR and conventional
photography by pigmentation group (ITA < 10 degrees and ITA >= 10 degrees,
12 participants per group). C) Mean darker-minus-lighter differences in
five-minute SWIR Delta E (top) and in the paired SWIR-minus-photography gain
(bottom). Horizontal bars show pointwise 95% Welch confidence intervals,
which allow the two groups to have different variances. Table S3 reports
the corresponding sensitivity checks. All panels use Reader 1's regions.

This is the existing caption in the supplied red-edited supplement; its
statistical description remains appropriate for these panels.


## Rerender from the exported tables

Use Python 3.9 or later with NumPy and Matplotlib. Supply the `source_data` directory written by this figure’s MATLAB exporter. The Python renderer reads `roc_curves.csv`, `roc_summary.csv`, and `pigmentation_groups.csv`. Run from this generator folder and choose an output directory for the panels.

```bash
python3 render_s8_reference.py --source-dir /path/to/matlab_export/source_data --output-dir /path/to/panels
```
