# Figure 2B, Figure 2C and Figure S6 from the injection video

The MATLAB source in this directory measures the original synchronized SWIR/iPhone composite (3840 × 2160 pixels at 30 fps, including the two opening black frames). Supply the original MP4 and these six external auxiliary files. The study copy of `Figure_2_MATLAB_ROI_Regeneration.zip` contains the six auxiliary files. Keep them in a separate input directory. The MATLAB code in this release performs the analysis.

| External auxiliary file | Used for |
| --- | --- |
| `formed_center_trajectory.csv` | One tracked center per modality per regular analysis frame |
| `figure_2_frame_selection.csv` | Independently reviewed coordinates for both modalities at source frames 2, 302 and 1202 (elapsed 0, 10 and 40 s) |
| `fixed_needle_overlap_mask.png` | The 185 × 185 pixel, center-relative needle exclusion for projected area (nonzero pixels are excluded) |
| `measurement_config.json` | Core and annular geometry, excluded time intervals and baseline window |
| `area_provenance.json` | Area thresholds, search and seed radii, smoothing and component-size settings |
| `tracking_metadata.json` | Reference SHA-256 for the original composite, checked when MATLAB runs with a JVM |

Run from the repository root. Projected area measurement uses Image Processing Toolbox.

```matlab
addpath(fullfile(pwd,"02_Paper_Generators","Figure02_Video"),"-begin")
inputFolder = "/path/to/figure2_auxiliary_files";
videoPath = "/path/to/SWIR1300_VIS_NSInjectionAnalyze.mp4";
outFolder = "/path/to/figure2_exports";
R = regenerate_figure2_from_rois(videoPath,outFolder,InputFolder=inputFolder);
```

| Output stem in `panels/` | Manuscript panel |
| --- | --- |
| `B_synchronized_frames` | Figure 2B, matched video frames |
| `D_center_contrast` | Figure 2C, signed contrast change relative to baseline |
| `C_darkened_area` | Figure S6, projected area of SWIR darkening |

Each stem has a PDF, PNG and editable FIG file. A completed measurement run also writes a frame cache and all inputs for redrawing the plots. Call `export_figure2_from_saved_run("",outFolder)` with the run folder containing `darkened_area_by_frame.csv`, `figure_2_marker_metrics.csv`, `regeneration_provenance.json`, `figure_2_frame_selection.csv` and a matching `panel_b_frame_cache/`. If the cache is missing, pass the original `videoPath` as the first argument. For label-free quantitative plots alone, call `export_figure2_from_saved_run("",outFolder,IncludeFrames=false,CleanPlots=true)`. Those plots require only the first three files.

To regenerate the trajectory and needle mask from the source composite, see the [video tracking instructions](video_tracking/README.md). The exact-frame ROI selection is a separate study input.
