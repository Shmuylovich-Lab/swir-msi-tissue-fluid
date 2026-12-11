# Figure 7 — separate images and conspicuous plots for BioRender

This package exports Figure 7 from the corrected consolidated SWIR pipeline. The launcher selects the fresh full-cohort run:

`pure_v1_20261206_040628_b716861c`

Your comparison reported that this fresh run reproduced the approved v2.7 references across all 30 compared tables and 16 integrity/policy checks. This package is the graphics step after that verification.

## 1. Select the generator and project

In the extracted release, set the MATLAB Current Folder to `02_Paper_Generators/SWIR_Figure7_BioRender_Export_v1`. Set `projectRoot` to the populated `SWIR_MSI_Project` containing the locked study run, or select it when the launcher prompts. The same launcher also works when the generator folder is installed beside a populated project.

## 2. Run it

If `projectRoot` is still defined and the fresh run is already locked, set MATLAB's Current Folder to the extracted export folder and run:

```matlab
RUN_FIGURE7_BIORENDER_EXPORT
```

If `projectRoot` is not defined, the launcher asks you to select `SWIR_MSI_Project`.

If you have completed the fresh-run comparison but have not yet locked that run, use this full block from the extracted export folder:

```matlab
% Select the EXISTING consolidated project.
selectedProject = uigetdir(pwd, 'Select SWIR_MSI_Project');
assert(~isequal(selectedProject, 0), 'No project folder selected.');
projectRoot = string(selectedProject);
addpath(char(projectRoot));
projectRoot = startup_swir(projectRoot);

% Use the NEW run that passed the full comparison.
figure7RunID = "pure_v1_20261206_040628_b716861c";

% The normal lock step runs only if this run has not already been locked.
if ~isfile(fullfile(projectRoot, 'tables', 'locked', ...
        figure7RunID, 'LOCK.json'))
    Run = run_05_lock(projectRoot, figure7RunID);
end

% Export the publication assets from that lock.
Figure7Export = export_figure7_biorender_v1(projectRoot, figure7RunID);
disp(Figure7Export.OutputFolder)
```

The run identifier field in the pipeline's returned run structure is `Run.ID`. The explicit identifier above avoids the earlier `Run.RunID` field-name problem and an old `runID` remaining in the workspace.

Image processing, ROI import, measurements and statistical analyses do not need to be run again for this graphics change. The exporter verifies the consumed locked inputs before rendering.

## 3. Output location and which assets to use

Each call creates a separate output folder:

`SWIR_MSI_Project/figures/<runID>/Figure_07_BioRender_v1/<timestamp_token>/`

| Folder / file | Use |
|---|---|
| `A_examples/Tiles_With_ROI` | Eight individual images with conspicuous ROI outlines, in manuscript order. PNG, PDF and editable FIG. |
| `A_examples/Tiles_Clean_PNG8` | The same eight crops without ROI overlays, at native pixel resolution. |
| `A_examples/Figure7A_labeled_preview.png` | A labeled montage for checking order, crops and ROI appearance. |
| `B_C_D_plots/B_DeltaE_vs_ITA.*` | Separate panel B, with larger points, bolder axes and the saved HC3 confidence band. |
| `B_C_D_plots/C_DeltaE_ROC.*` | Separate panel C with stronger ROC lines. |
| `B_C_D_plots/D_BD_ROC.*` | Separate panel D with stronger joint/component ROC lines. |
| `B_C_D_plots/B_legend.*` | Separate SWIR/photography symbol legend. |
| `B_C_D_plots/C_legend_current_AUC.*` | Separate modality legend with this lock's AUC values. |
| `B_C_D_plots/D_legend_current_AUC.*` | Separate unencoded/encoded component legend with this lock's AUC values. |
| `B_C_D_plots/BCD_labeled_preview.*` | Suggested assembly with legends below the plotting regions. |
| `source_data` | Consumed input hashes, frozen table copies, export code and image/ROI audit. |
| `export_manifest.json` | Export status, run identifier, settings, sources and output paths. |

The plot and legend artwork is exported as 600-dpi PNG, PDF, SVG and MATLAB FIG. The clean plot assets leave the legends and darker/lighter arrows for placement in BioRender. Use PDF/SVG where your assembly workflow supports vectors, or the high-resolution PNGs.

## Panel A: examples, ROI outlines and crops

The frozen example selection places `subj_08` on the left and `subj_19` on the right. Each example shows photography and encoded SWIR before injection and at five minutes. ITA labels come from the locked participant metadata.

The package uses the saved RGB arrays in the selected run. Encoding is pure subtraction followed by full-grid per-channel min–max normalization. The SWIR examples use the pipeline's saved `Encoded_SWIR_historicalStretch` condition. Its downstream display stretch is already part of those saved images; cropping does not cause another normalization or stretch.

The outlined regions are the **scored Reader 1 paired masks**, including the accepted common-coverage exclusions from v2.7. The exporter reads these from the run's saved paired-mask products. It also verifies their current accepted ROI revision and image fingerprints.

- **White solid:** wheal/lesion ROI.
- **Cyan dashed:** background ROI, including both boundaries of an annular region.
- **Dark underlay:** makes both contours visible over light and dark image areas.

The corrected v2.7 policy uses an already shared native grid and an identity accepted transform. The exporter draws the saved masks on that grid without another warp. Invalid common support is represented by transparency in clean PNGs and white in rendered presentation tiles; the underlying cropped arrays and support masks are also saved.

The default crop reuses the old lesion-centered 2.5× bounding-box context rule and expands it as needed to include all scored ROI outlines plus a small margin. It applies exactly one rectangle to all four views of each participant. This reproduces the old cropping *rule* on the current masks; it does not claim that the old screenshot's crop coordinates were recovered.

To supply your own crops, use inclusive image coordinates `[x1 y1 x2 y2]`, one row for subject 08 and one for subject 19:

```matlab
% Replace the variables below with your chosen integer coordinates.
cropBoxes = [x1_subject08 y1_subject08 x2_subject08 y2_subject08; ...
             x1_subject19 y1_subject19 x2_subject19 y2_subject19];

Figure7Export = export_figure7_biorender_v1(projectRoot, figure7RunID, ...
    'CropBoxes', cropBoxes);
```

A crop that removes any scored ROI pixel is rejected. The actual chosen rectangles are recorded in the image audit and export manifest.

## Panels B–D: meaning of the plotted quantities

**B** uses the primary reader's five-minute nominal wheal-to-background ΔE₇₆ observations for photography and encoded, stretched SWIR. The SWIR line and shaded band come directly from the locked `ita_fit_curves.csv`; the band is the pointwise HC3 confidence interval for the fitted mean. The export does not fit another regression.

**C** uses the saved All-subject ΔE ROC curves for photography, unencoded stretched VIS/NIR, unencoded stretched SWIR and encoded stretched SWIR. These are the reviewed pre-injection versus five-minute measurements at the known injection site.

**D** uses the corresponding joint RGB and marginal component Bhattacharyya-distance ROC curves. Dashed lines are unencoded; solid lines are encoded. For encoded components, the wavelength label refers to **850 nm minus that SWIR band**, rather than an unchanged single-band image.

The markers are larger and the plot axes/lines bolder than the consolidated pipeline's general-purpose figure. The near-square canvases keep the plotting region large. ROC axes have a small margin around 0 and 1 so line strokes at the boundaries remain visible; the saved ROC coordinates are unchanged.

Use the newly exported legend values. In particular, the old panel-D encoded component AUC labels in the supplied screenshot should not be copied into the new assembly.

## Optional Python style preview

For the historical corrected reference run, the preview script draws panels C and D using separately supplied ROC coordinates and AUC summaries. The MATLAB exporter above produces the complete set of manuscript assets. See [preview inputs and command](preview/README.md).
