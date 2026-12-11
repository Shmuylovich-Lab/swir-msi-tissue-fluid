# Figure 4: export from the corrected pure-subtraction run

## Run in MATLAB

In the extracted release, set the MATLAB Current Folder to `02_Paper_Generators/SWIR_Figure4_Pure_Export_v1`. Set `projectRoot` to the populated `SWIR_MSI_Project` containing the locked study run, or select it when the launcher prompts. The same launcher also works when the generator folder is installed beside a populated project.

Run `RUN_FIGURE4_PURE_EXPORT` for study run `pure_v1_20261206_040628_b716861c`.

The Command Window prints the output location when finished. The output is under this run's figure directory in **Figure_04_components_pure_v1**, with a new timestamp/unique suffix. Each subject has its own folder.

## What this exports

- Subject 19: one minute, display crop [140 120 280 280].
- Subject 08: one minute, display crop [140 200 280 280].

The subjects and crops come from the older Milestone13 Figure 4 exporter. ITA and acquisition identity are checked against the selected frozen run. These MATLAB crop rectangles produce 281-by-281 pixel images. They are figure crops, not analysis ROIs.

For each subject there are 15 individual 16-bit PNG files: the photograph, six raw-band grayscale previews, three pure-encoded grayscale previews, the normalized SWIR RGB image, the stretched SWIR RGB image, and three exact final RGB component images. A MAT file preserves the full floating-point source arrays. A contact sheet is also exported as PNG, PDF, and editable FIG.

Use these files to replace the relevant components in the existing Figure 4 layout:

- `*_encoded_850_minus_1200nm_gray.png` (and 1300/1600)
- `*_encoded_SWIR_no_stretch.png`
- `*_encoded_SWIR_historical_stretch.png`

## Processing and provenance

This exporter reads the current pipeline's hash-verified saved `P` arrays. It does not load the older `spec_encoded_set`, rerun the cohort, refit statistics, or import/modify ROIs. It leaves locked metadata and previous figures intact. It does not require changing the blank historical `ExampleSubjects` field: the recovered selection is documented explicitly in this new export's `Selections.csv`.

Raw grayscale previews use full-input-grid min-max display normalization. Encoded grayscale previews use the saved normalized subtraction bands. Both RGB stages use their saved canonical arrays without additional adjustment. The smaller figure crop is applied last. The final historical display stretch retains its existing outlier handling and percentile stretching; this exporter does not recompute it.

`source_data/` contains source image identities and hashes, ITA/crop selections, checks that the saved subtraction/min-max arrays match the declared arithmetic, display limits, and output-asset hashes. Numeric calculations used for checks do not replace the saved displayed images.

The new MATLAB wrapper and launcher are hashed as source files. `FigureCodeHash` in the existing exporter describes the installed project code tree; the added wrapper/launcher hashes are listed separately in `source_files_sha256.csv`.

## Direct MATLAB call

With this folder on the MATLAB path:

```matlab
R = export_figure4_pure_v1(projectRoot, ...
    "pure_v1_20261206_040628_b716861c");
disp(R.OutputFolder)
```

The run must already have completed its normal lock step. A source-hash mismatch, wrong processing recipe, wrong subject ITA, or out-of-bounds crop stops the export rather than silently substituting data.
