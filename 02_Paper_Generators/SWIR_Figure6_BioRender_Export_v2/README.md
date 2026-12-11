# Figure 6: separate BioRender images and compact shaded plots

This package exports nine clean Figure 6A images and separate compact B/C plots from the corrected pipeline's saved products. Assemble those assets in BioRender using the same encoding-group colors as the original figure.

## 1. Select the generator and project

In the extracted release, set the MATLAB Current Folder to `02_Paper_Generators/SWIR_Figure6_BioRender_Export_v2`. Set `projectRoot` to the populated `SWIR_MSI_Project` containing the locked study run, or select it when the launcher prompts. The same launcher also works when the generator folder is installed beside a populated project.

## 2. Prepare the completed run and export

In MATLAB, set **Current Folder** to the extracted `SWIR_Figure6_BioRender_Export_v2` folder. Run this block. The folder picker selects `SWIR_MSI_Project`, not the dataset or the helper folder.

```matlab
selectedProject = uigetdir(fileparts(pwd), 'Select SWIR_MSI_Project');
assert(~isequal(selectedProject, 0), 'No project selected.');
projectRoot = string(selectedProject);
addpath(char(projectRoot));
projectRoot = startup_swir(projectRoot);

% The fresh cohort run that passed the complete comparison.
figure6RunID = "pure_v1_20261206_040628_b716861c";

% Run the normal lock step once, only if this completed run is not yet locked.
% This validates and freezes existing results; it does not rerun processing.
if ~isfile(fullfile(projectRoot, 'tables', 'locked', figure6RunID, 'LOCK.json'))
    run_05_lock(projectRoot, figure6RunID);
end

RUN_FIGURE6_BIORENDER_EXPORT
```

If the run is already locked and `projectRoot` is defined, just run:

```matlab
RUN_FIGURE6_BIORENDER_EXPORT
```

The launcher uses an explicit `figure6RunID`; it does not depend on a stale `runID` variable or assume a `Run.RunID` field. The pipeline's run structure uses `Run.ID`.

Each execution makes a new timestamped output directory, prints its location, and returns it in `Figure6.OutputFolder`.

## 3. Panel A: nine individual images

The verified historical example is **subject 24, one minute**, acquisition index **2**. The MATLAB exporter reads that acquisition's nine saved RGB arrays from the selected run.

The default crop is the original shared Figure 6 portrait crop:

```matlab
CropBox = [51 21 380 460];  % inclusive [x1 y1 x2 y2]
cropped = RGB(21:460, 51:380, :);
```

That produces **330 pixels wide by 440 pixels high**. It is not an `imcrop` `[x y width height]` rectangle. The same pixel coordinates are used for all nine images.

The original `make_16_shared_panel_A.m` supplies this rectangle. Exact agreement with the final assembled manuscript crop has yet to be checked.

Import the files in `A_cropped_png8` into BioRender in this order:

| Order | File | Condition |
|---|---|---|
| 1 | `01_Photo.png` | Registered photograph |
| 2 | `02_VISNIR_unencoded_no_stretch.png` | Unencoded VIS/NIR, stretch − |
| 3 | `03_VISNIR_unencoded_stretched.png` | Unencoded VIS/NIR, stretch + |
| 4 | `04_SWIR_unencoded_no_stretch.png` | Unencoded SWIR, stretch − |
| 5 | `05_SWIR_unencoded_stretched.png` | Unencoded SWIR, stretch + |
| 6 | `06_VISNIR_encoded_no_stretch.png` | Encoded VIS/NIR, stretch − |
| 7 | `07_VISNIR_encoded_stretched.png` | Encoded VIS/NIR, stretch + |
| 8 | `08_SWIR_encoded_no_stretch.png` | Encoded SWIR, stretch − |
| 9 | `09_SWIR_encoded_stretched.png` | Encoded SWIR, stretch + |

The images have no titles, arrows, axes, or frames. Add the blood/wheal/vein annotations in BioRender after checking their positions on the exported images.

### Adjust the crop while checking the key features

Click **Run** in `RUN_FIGURE6_BIORENDER_EXPORT.m` to open the crop picker initialized to the source rectangle. Drag or resize the rectangle in the rightmost view while checking the blood spot, wheal and vein across the three views. Double-click inside the rectangle to accept. Closing the window cancels the export.

For a scripted export that retains the source rectangle, use

```matlab
figure6RunID = "pure_v1_20261206_040628_b716861c";
Figure6 = export_figure6_biorender_v2(projectRoot, figure6RunID, ...
    'CropBox', [51 21 380 460], 'ChooseCrop', false);
```

### Image intensity handling

Normalization, RGB composition, and the requested historical display stretch have already occurred on the full preprocessed image grid. This package crops the **saved final RGB arrays**. It does not re-normalize within the smaller crop or apply another stretch. The encoding validation checks pure subtraction and full-grid per-band min–max against the saved intermediate arrays.

For BioRender, 8-bit PNG values are `round(255*RGB)`. The corresponding 16-bit PNG values are `round(65535*RGB)`. Exact cropped double arrays are also saved in `source_data/A_cropped_numeric.mat`. Unsupported pixels, if present, have transparent PNG alpha and a separately saved support mask. Exported PNGs are read back and checked against their expected integer pixel values.

## 4. Panels B and C: compact layout with matching shading

The plots use **Reader 1, all 24 subjects, five-minute measurements**. This differs intentionally from the **one-minute qualitative example in A**, as in the original figure. Keep that distinction in the figure legend.

| Panel | Plotted statistic | Saved confidence limits | Markers |
|---|---|---|---|
| B | Mean displayed ΔE₇₆ | `BootstrapMeanCIL`, `BootstrapMeanCIU` | 9 |
| C | Median Bhattacharyya distance | `MedianCIL`, `MedianCIU` | 21 |

The exporter reads the exact estimates and participant-bootstrap 95% confidence limits from the selected run's locked `condition_summary.csv`. It does not recompute confidence intervals. The B and C plotting canvases use the legacy compact proportions, 61 × 61 mm and 119 × 61 mm, respectively.

In `B_C_compact`, use:

- `B_DeltaE_compact.png` and `C_BD_compact.png` for raster import (600 dpi by default).
- The corresponding `.pdf` or `.svg` files for vector artwork.
- The `.fig` files if you want to adjust a plot in MATLAB.
- `BC_locked_plot_values.csv` for the exact 30 source rows, keys, estimates, bounds, and plot coordinates.

The visual encoding is consistent across panels:

- **Green background:** unencoded VIS/NIR and SWIR conditions together.
- **Blue background:** encoded VIS/NIR and SWIR conditions together.
- **Orange squares:** VIS/NIR.
- **Purple circles:** SWIR.
- **Gray triangle:** photograph.
- **Open markers:** unencoded. **Filled markers:** encoded.
- **− / +:** without / with display stretch.

Panel C shows component R/G/B and joint RGB values. `RGB+` is the joint RGB value after display stretch. Only the joint RGB → RGB+ pairs are connected.

### BioRender colors

These are the recovered original figure colors. The header tints are a little stronger than the chart-background tints, as in the original.

| Use | Hex |
|---|---|
| Unencoded strip in A | `#DEECDF` |
| Encoded strip in A | `#DEEBF8` |
| Unencoded plot band in B/C | `#EDF4ED` |
| Encoded plot band in B/C | `#ECF3FA` |
| SWIR outlines, markers, and lines | `#7B3294` |
| VIS/NIR outlines, markers, and lines | `#D47710` |
| Photograph marker | `#6D7580` |
| Photograph header fill | `#EDF0F2` |

The same palette is saved as `BioRender_palette.csv` and `.json` with each export.

## 5. Output location and provenance

Outputs are placed under:

```
SWIR_MSI_Project/figures/<runID>/Figure_06_BioRender_v2/<timestamp_id>/
```

| Folder/file | Purpose |
|---|---|
| `A_cropped_png8/` | The nine clean images for BioRender |
| `A_cropped_png16/` | Matching 16-bit images |
| `A_full_field_png8/` | Uncropped full-field images (default on) |
| `A_contact_sheet_3x3.png` | Quick inspection of all nine crops, in row-major order |
| `B_C_compact/` | Separate compact plots and their exact source values |
| `source_data/` | Crop coordinates, support, numeric arrays, source hashes, encoding checks, consumed summary table, export code |
| `export_manifest.json` | Run identity, input hashes, settings, status, output paths |

Only exports with `Status: "complete"` in `export_manifest.json` should be used. An exception records `Status: "failed"` and its message; a rerun writes a separate output directory.

The pipeline's processed images, analysis tables, ROI masks, and prior figure outputs are retained. These helpers do not need to replace an existing pipeline file. The normal lock step in section 2 is separate and is skipped if the lock already exists.

## 6. Optional Python style preview

From this generator folder, supply the historical corrected reference `condition_summary.csv` to the Matplotlib preview script for panels B and C.

```bash
python3 preview/make_style_preview.py --source-csv /path/to/reference/condition_summary.csv --output-dir /path/to/preview_output
```

Use the reference run `pure_v1_20261205_001438_738e3f5e` for this preview. The script writes the preview plots, selected rows and provenance. The MATLAB exporter reads its selected lock and also generates the panel A image assets.

Relevant MATLAB documentation:

- [`imwrite`: writing integer RGB image arrays and PNG alpha](https://www.mathworks.com/help/matlab/ref/imwrite.html)
- [`exportgraphics`: plot export and vector PDF](https://www.mathworks.com/help/matlab/ref/exportgraphics.html)
- [`drawrectangle`: interactive shared crop selector](https://www.mathworks.com/help/images/ref/drawrectangle.html)

## Package files

- `RUN_FIGURE6_BIORENDER_EXPORT.m`: launcher with explicit fresh run ID and crop preference.
- `export_figure6_biorender_v2.m`: saved-image export, crop, source checks, metadata, and plot orchestration.
- `f6b_choose_crop.m`: optional linked crop-review GUI.
- `f6b_plot_compact.m`: separate compact B/C builders using the locked summary table.
- `preview/`: Python source for the B/C preview.

