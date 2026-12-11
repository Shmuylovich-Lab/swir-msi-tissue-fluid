# SWIR MSI cohort analysis

The active MATLAB pipeline measures lesion-to-background contrast and pre/post change from six cropped, co-registered MSI bands and a registered conventional photograph. The code is distributed separately from the participant data, study metadata, annotations and completed runs.

## Run a check with the code alone

Use MATLAB R2023b with the JVM, Image Processing Toolbox and Statistics and Machine Learning Toolbox. Set the MATLAB Current Folder to this directory. Use the project startup function to keep the core statistical and rendering helpers ahead of the historical GUI helpers on the search path.

```matlab
projectRoot = startup_swir();
results = runtests(fullfile(projectRoot,'tests','test_startup_swir.m'));
assertSuccess(results)
```

The startup test creates temporary project directories and checks both cases, with and without the optional figure and GUI folders. The tests under `tests/` also include checks from earlier pipeline revisions. Some require external study configuration or reference images, and some exercise superseded ROI policies. The selected test above runs without those inputs.

## Inputs for a study run

Supply the complete study `metadata/` directory in a writable copy of this project. The analysis reads the following inputs.

| Input | Purpose |
|---|---|
| `metadata/study_config.json`, `metadata/paths.json` | Analysis settings, subjects, readers, conditions and local data roots. `configure_swir` edits the supplied paths file. |
| `metadata/acquisitions.csv` and referenced data | Six cropped bands (540, 650, 850, 1200, 1300 and 1600 nm), the registered iPhone image on the same grid and any declared support mask. The study selects acquisition indices 1, 2 and 6 for baseline, one minute and five minutes. |
| `metadata/subjects.csv` | Participant ID, individual typology angle (ITA) and pigmentation group. |
| `metadata/roi_sources.csv` and referenced annotations | Final approved lesion and background geometry, revision identities and ROI variants for the study readers. |
| `metadata/approved_coverage_reviews/` | Each subject's accepted pre/post coverage review and matching context MAT files. Paired measurements intersect each reader's own accepted ROI with the common image coverage approved by reader 1. |

## Process and lock a new cohort run

With the separate inputs in place, set the two paths below to their local folders. Indexing writes the acquisition selections to this project. Processing creates a new run ID. The lock records hashes for its tables and referenced numerical products.

```matlab
projectRoot = startup_swir();
configure_swir(projectRoot, ...
    'DatasetRoot', '/path/to/Saline Dorsal Injections', ...
    'AnnotationRoot', '/path/to/accepted/annotations');
index_swir_inputs(projectRoot, 'InspectArrays', true);
if ~isfolder(fullfile(projectRoot,'tables','locked'))
    mkdir(fullfile(projectRoot,'tables','locked'));
end
Run = run_pipeline(projectRoot, 'MakeFigures', false);
```

`run_pipeline` calls preflight, image processing, ROI import, measurement, statistical analysis and locking in order. To inspect stages individually, use `run_00_preflight` through `run_05_lock` and pass the ID from `run_01_process` to each subsequent stage. Run-specific image arrays and masks are written to `processed/<runID>/`. Measurement and summary tables go under `tables/working/<runID>/` and `tables/locked/<runID>/`.

For each of five target bands, `swir.encode_subtraction` computes the signed difference between the measured 850 nm reference and the target, then applies min–max normalization across the full cropped band. The VIS/NIR composite uses the measured 850 nm image as its blue channel. Historical display stretch is applied separately. The analysis measures the resulting full-precision RGB arrays.

## Figure generation and optional tools

Use the individual manuscript exporters and their input instructions in [the paper generators directory](../../02_Paper_Generators/). The generic `run_06_figures` dispatcher in the broader lab project requires its separate `code/figures/` builders. The historical comparison in `run_07_compare_archive` requires a separately supplied table. The example in `run_encoding_example` requires the six subject 07 baseline bands under `reference/validation_inputs/`.

The optional `launch_roi_gui` entry point requires the separate `guis/swir_roi_review.m` helper from the working project. The included [ROI06 acquisition annotation GUI](code/roi_gui/roi06/README.md) provides its own launch command and a synthetic demo. Neither GUI is needed to analyze approved annotations.
