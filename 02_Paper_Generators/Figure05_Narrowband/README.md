# Figure 5 narrowband and SWIR image assets

Figure 5 uses the three acquisitions of subject 09 from run `pure_v1_20261206_040628_b716861c`. The exporter reads the saved, cropped and registered 601 × 601 image fields. Final panel assembly and annotation take place separately.

## Required inputs

Supply the completed analysis project separately. The exporter uses the following files relative to that project's root.

```text
metadata/study_config.json
tables/locked/<runID>/LOCK.json
tables/locked/<runID>/run_manifest.json
processed/<runID>/images_index.csv
processed/<runID>/images/subj_09/pre.mat
processed/<runID>/images/subj_09/one_min.mat
processed/<runID>/images/subj_09/five_min.mat
```

Each acquisition MAT file supplies the saved `P` structure. The exporter verifies the frozen run manifest and the image index against the SHA-256 hashes in `LOCK.json`. For each requested acquisition, it checks the MAT file against its indexed hash and confirms the subject, timepoint and run identifiers in `P`.

## Run the manuscript export

Start MATLAB in the extracted `SWIR_MSI_Paper_Code` directory. Set the two example paths to the completed analysis project and a writable results directory outside that project.

```matlab
addpath(fullfile(pwd,'02_Paper_Generators','Figure05_Narrowband'));
projectRoot = "/path/to/completed/SWIR_MSI_Project";
outputFolder = "/path/to/figure_exports";
runID = "pure_v1_20261206_040628_b716861c";

opt = struct();
opt.SubjectNumbers = [9; 9; 9];
opt.Timepoints = ["pre"; "one_min"; "five_min"];
opt.PNGPixelScale = 1;
opt.ShowContactSheet = false;

R5 = export_figure5_locked_assets(projectRoot, runID, outputFolder, opt);
assert(height(R5.Manifest) == 36 && all(isfile(string(R5.Manifest.ExportPath))));
```

The manuscript uses the full image field at each timepoint. The example uses each subject/timepoint pair once and omits `CropRects`. A timestamped output directory contains one subdirectory per acquisition, an asset manifest and a provenance record. Each acquisition contributes 12 component PNGs, a separate contact sheet and a MAT file of native numerical data.

| Component assets per acquisition | Source |
|---|---|
| Conventional photograph | Saved `iPhone_RGB` |
| Six raw grayscale previews at 540, 650, 850, 1200, 1300 and 1600 nm | `P.RawMSI(:,:,1:6)`, displayed using each band's minimum and maximum across finite, supported pixels in the full field |
| Three encoded SWIR grayscale previews | Individual RGB planes of saved `Encoded_SWIR_noStretch` |
| Two encoded SWIR composites | Saved `Encoded_SWIR_noStretch` and `Encoded_SWIR_historicalStretch` |

The encoded red, green and blue components derive from 850 − 1200 nm, 850 − 1300 nm and 850 − 1600 nm, respectively. Subtraction, normalization and display stretching were performed upstream. The export preserves the saved component displays.

## Validation status

The data-free test in `tests/test_figure5_index.m` exercises the documented three-time-point request, rejection of repeated subject/time-point pairs, and rejection of a changed acquisition index before image export. Run it from the repository root with `check_release_paths`.

An earlier run of the exporter produced 24 component PNGs for subjects 08 and 19 at one minute. The three-timepoint subject 09 output has yet to be compared with the assembled manuscript panel.
