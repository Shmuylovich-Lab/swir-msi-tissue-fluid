# Compact Figure 6B — corrected results

This package restores the layout of the old Figure 6B while reading the corrected results from the locked analysis. Nine conditions share five x-axis positions: Photo, unencoded −/+, and encoded −/+. The −/+ labels indicate display stretch.

## Run in MATLAB

1. In the extracted release, set the MATLAB Current Folder to `02_Paper_Generators/SWIR_Figure6B_Compact_v1`. Set `projectRoot` to the populated `SWIR_MSI_Project` containing the locked study run, or select it when the launcher prompts. The same launcher also works when the generator folder is installed beside a populated project.
2. Open `RUN_FIGURE6B_COMPACT.m` and click **Run**. If requested, select the existing `SWIR_MSI_Project` folder.
3. MATLAB prints the export folder. Use the PDF for a vector panel, the 300 dpi PNG for a raster panel, or the FIG to inspect it in MATLAB.

The script selects the fresh, locked run `pure_v1_20261206_040628_b716861c`. It uses the existing project's `startup_swir`, `swir.figure_context`, and `swir.figure_export` functions. Run it after the normal lock step has completed. You do not need to change the current MATLAB folder, replace an existing file, or repeat image processing, ROI import, measurement, or statistics.

If this folder is already on the MATLAB path and `projectRoot` is defined, the direct call is:

```matlab
R = make_figure_06B_compact_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c");
disp(R.OutputFolder)
```

## What the panel shows

| Visual | Meaning |
|---|---|
| Purple circles | SWIR |
| Orange squares | VIS/NIR |
| Gray open triangle | Photography |
| Open circles/squares | Unencoded |
| Filled circles/squares | Encoded |
| − / + | Without / with the historical display stretch |
| Point | Condition mean across 24 participants for the frozen primary reader |
| Error bar | Participant-bootstrap 95% confidence interval for that condition mean |

The points use `Mean`, and the error bars use `BootstrapMeanCIL` and `BootstrapMeanCIU` from `condition_summary.csv`. The `MeanCIL`/`MeanCIU` columns are not used. These intervals describe condition means, not the paired difference between processing steps. No intervals or measurements are recomputed.

Lines connect only the two stretch states within a modality and encoding group. They do not cross from the unencoded block to the encoded block and do not connect the photograph to either block. The horizontal positions are categorical, not a continuous processing or time scale.

## Outputs and provenance

Each MATLAB call creates a new timestamped folder under this run's figure directory:

```text
Figure_06B_compact_v1/<UTC_timestamp>_<unique_suffix>/
```

The existing exporter writes PNG, vector PDF, editable FIG, `export_manifest.json`, and `source_data/`. Source data include the full-precision nine selected rows, plotted coordinates, source table copies, and a file SHA256 manifest. The helper and wrapper are included as hashed source files. The export manifest's `FigureCodeHash` describes the installed project code tree; the added rendering files' individual hashes are recorded in `source_data/source_files_sha256.csv`.

This package leaves the original locked tables and previous figure exports intact. `run_06_figures` is not replaced; call the new entry point above to generate the compact version.

## Optional: export a full Figure 6

```matlab
R = make_figure_06_compact_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c");
disp(R.OutputFolder)
```

This separate wrapper uses the retrieved original Figure 6 builder's nine image panels and panel C logic, replacing panel B with the compact helper. It requires the processed image sources used by panel A. It writes a separate `Figure_06_compact_v1` output folder. For updating only panel B in an assembled manuscript figure, use the standalone entry point.

## Optional Python preview

`preview/render_preview.py` uses a byte-verified reference table. To reproduce the historical preview, place the script and the separately supplied `condition_summary_reference.csv` from run `pure_v1_20261205_001438_738e3f5e` in the same writable directory. Run `python3 render_preview.py` in that directory with Matplotlib installed. The script verifies the table’s SHA-256 and writes the plots and supporting files there. The MATLAB exporter above reads the selected locked run directly.

The preview uses Reader 1, five-minute measurements, and the nine condition means below:

| Condition | Mean ΔE76 | Bootstrap 95% CI |
|---|---:|---:|
| Photography | 1.824327386 | 1.411515798–2.274851826 |
| VIS/NIR, unencoded, no stretch | 8.753491304 | 6.979293811–10.488021099 |
| VIS/NIR, unencoded, stretch | 21.073028810 | 16.945458864–25.234146585 |
| SWIR, unencoded, no stretch | 13.116860341 | 10.930736868–15.366687150 |
| SWIR, unencoded, stretch | 33.912401148 | 28.525866572–39.272887399 |
| VIS/NIR, encoded, no stretch | 13.531041583 | 10.222270418–16.856849009 |
| VIS/NIR, encoded, stretch | 22.803437698 | 17.491848041–28.046429522 |
| SWIR, encoded, no stretch | 16.498661590 | 13.466279814–19.423501590 |
| SWIR, encoded, stretch | 41.520921280 | 36.892843906–46.886976132 |

The exporter records full-precision estimates and intervals in its output CSV.

## Caption language

> **B,** Displayed ΔE76 across processing conditions for the primary reader (n = 24 participants). Points show condition means and error bars show participant-bootstrap 95% confidence intervals. SWIR and VIS/NIR are shown as purple circles and orange squares, respectively; photography is shown as a gray triangle. Open and filled circles/squares denote unencoded and encoded composites, respectively. Minus and plus signs indicate absence or presence of the historical display stretch. Lines connect the two stretch conditions within each modality and encoding group.

