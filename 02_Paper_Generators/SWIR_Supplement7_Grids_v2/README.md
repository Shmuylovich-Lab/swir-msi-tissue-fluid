# Supplemental Figure 7 — original compact grids, current run

This package restores the supplied **two-panel layout**, using the fresh corrected run's saved images:

`pure_v1_20261206_040628_b716861c`

Each panel has **12 rows × 4 columns**, with no titles, axes, ROI outlines, text overlays or outer border. Add the group titles and column labels in BioRender.

| Column | Current saved image | Acquisition index |
|---|---|---:|
| 1 — 0 min / before | Encoded, display-stretched SWIR, `pre` | 1 |
| 2 — 1 min | Encoded, display-stretched SWIR, `one_min` | 2 |
| 3 — 5 min | Encoded, display-stretched SWIR, `five_min` | 6 |
| 4 — iPhone | Five-minute registered iPhone RGB | 6 |

The darker panel uses ITA < 10°; the lighter panel uses ITA ≥ 10°. Rows run from lower to higher ITA within each group. All ordering and group membership are read from the selected run's frozen metadata.

## Run in MATLAB

In the extracted release, set the MATLAB Current Folder to `02_Paper_Generators/SWIR_Supplement7_Grids_v2`. Set `projectRoot` to the populated `SWIR_MSI_Project` containing the locked study run, or select it when the launcher prompts. The same launcher also works when the generator folder is installed beside a populated project.

Run the grid launcher.

```matlab
RUN_SUPPLEMENT7_GRIDS
```

The launcher reuses `projectRoot` when it is valid; otherwise it asks you to select the existing `SWIR_MSI_Project` folder. It explicitly selects the fresh run shown above.

Alternatively, if `projectRoot` is already defined:

```matlab
runID = "pure_v1_20261206_040628_b716861c";

R = build_supplement_wheal_grids_v2(projectRoot, runID);

disp(R.DarkerPNG)
disp(R.LighterPNG)
disp(R.RowKey)
```

The run must already be locked, as required for the Figure 7 exporter. If its normal lock step has not yet been completed after the successful cohort comparison, run `run_05_lock(projectRoot, runID)` once before exporting. The grid exporter does not start or modify a processing/analysis run.

## Outputs

Each export creates a new timestamped folder under:

`SWIR_MSI_Project/figures/<runID>/Figure_S07_Compact_v2/`

The main files are:

- `Wheal_grids_darker_4x12.png`
- `Wheal_grids_lighter_4x12.png`
- Matching lossless TIFF and editable MATLAB FIG versions.
- `Wheal_grids_row_key.csv`: group, row from top, subject, ITA, crop, source images, ROI/review identity, coverage and any display shift.
- `native_tiles/`: the 96 separate crops before resizing for the grid.
- `Early_display_shifts.csv`: the final one-minute display offsets, bound to this run and its source MAT hashes; the default offsets are all zero.
- `source_data/`: exact tile-placement table, image fingerprints, consumed source hashes, copied frozen metadata, rendering code and optional landmark-review records.
- `export_manifest.json`: status, selected run, settings and output paths.

The editable FIG retains one tagged image object per tile. The PNG and TIFF are built **directly from a pixel array**, so screen size and MATLAB's automatic subplot spacing cannot make the images tiny or introduce large gaps.

## Original spacing and crop

Defaults match the supplied code:

- Tile: **320 × 320 pixels**.
- Interior white gutter: **6 pixels**.
- No outer margin.
- Each complete panel: **1298 × 3906 pixels**.

One square crop is centered on each participant's current reviewed five-minute wheal mask. Its side is 2.5 times the larger lesion bounding-box dimension, limited to the native image dimensions. The same rectangle is used for all four images in that row. The scored wheal must fit within the crop.

The crop is applied to the already processed image. Encoding, min–max normalization and display stretch are not repeated after cropping. The source SWIR condition is `Encoded_SWIR_historicalStretch`; the source photograph is the saved `iPhone_RGB` used by the new pipeline.

As in the old compact-grid exporter, **all finite RGB pixels remain visible**, including areas excluded from the quantitative analysis. The reviewed masks provide the crop reference and audit. They do not create holes in these overview images. Blank pixels occur only where an optional display translation leaves no image sample.

To adjust spacing or export resolution:

```matlab
% Even narrower gaps, if desired:
R = build_supplement_wheal_grids_v2(projectRoot, runID, ...
    'GutterPixels', 2);

% Larger output tiles with the original proportional gap:
R = build_supplement_wheal_grids_v2(projectRoot, runID, ...
    'TilePixels', 640, 'GutterPixels', 12);

% Export only one group:
R = build_supplement_wheal_grids_v2(projectRoot, runID, ...
    'Group', 'lighter');
```

Resizing uses the old exporter's bilinear method. Increasing tile size changes presentation dimensions, not the underlying imaging resolution.

## Optional one-minute alignment review

The default is the current run's saved aligned grid, with **zero additional display shifts**. No legacy baseline warp is reapplied.

Specify subjects explicitly if an early display needs alignment review. The exporter records the chosen shift with the hashes of the source images.

If inspection of the new grid shows a residual mismatch in a one-minute view, review that participant explicitly:

```matlab
R = build_supplement_wheal_grids_v2(projectRoot, runID, ...
    'ReviewEarlySubjects', "subj_08");
```

The control-point window shows the one-minute crop on the left and the five-minute reference on the right. Match at least two stable hair/skin landmarks, then close the window. Align stable texture, rather than the changing wheal brightness. Closing without matched points retains the starting position.

The accepted adjustment is an integer translation of the display image. It does not change saved images, analysis registration, ROIs, measurements or statistics. The exported row key records it, and newly uncovered pixels are white. Landmark coordinates are saved separately for traceability.

To replay the exact chosen adjustments without opening the review windows:

```matlab
savedShiftCSV = R.EarlyShifts;

R = build_supplement_wheal_grids_v2(projectRoot, runID, ...
    'EarlyShiftsCSV', savedShiftCSV);
```

Use the CSV from this exporter. Its `RunID`, `EarlyMAT_SHA256` and `FiveMinuteMAT_SHA256` columns bind each offset to the current source images. A three-column legacy shift CSV is not sufficient to establish that association.

## Validation and requirements

The five MATLAB files were checked against the existing consolidated image/ROI readers, current corrected Pair schema, frozen subject metadata and acquisition declarations. The crop and spacing follow the supplied code. A separate geometry check confirmed the 48 tile locations, six-pixel gutters and zero outer margin in a 1298 × 3906 raster.

The exporter checks each consumed locked source, canonical RGB fingerprints, current ROI/review identity, acquisition indices, shared-grid declarations and group counts. It verifies that the written PNG/TIFF pixels equal the assembled raster.

Use MATLAB R2023b and Image Processing Toolbox for `imresize` and the optional `cpselect` alignment review. The exporter records source hashes with the generated grids.
