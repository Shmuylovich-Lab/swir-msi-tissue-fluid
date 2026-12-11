# MATLAB wheal annotation GUI

The ROI06 reader application opens a study's co-registered spectral images and photographs on the same pixel grid. Readers draw a wheal boundary, review the generated buffer and annular background, and document any exclusions. Each reader's worklist and revisions are saved separately. Final annotation snapshots can be exported for the analysis.

This distribution uses the ROI06e single-image layout option on the ROI06d performance version. The active release manifest identifies the original application and integrity-checked helpers. The source acquisition, support-mask and annotation locations are configurable through environment variables.

## Installation prerequisites

The MATLAB source and its release manifests are included. The current installation check verifies all 16 source files listed in `release_06d.json` by SHA-256, including the compatibility helper, upgrade utility and tests from the original GUI distribution. The display and compatibility helpers also read the included `release_06b.json` and `release_06c.json`. The synthetic demo can be opened without participant data. To annotate study images, supply the acquisitions and support data described below.

## Try the application

Use a graphical MATLAB session with the JVM and Image Processing Toolbox. The original implementation targets MATLAB R2021b or later. Set MATLAB's Current Folder to this directory and enter:

```matlab
check_06d_install
test_06e_view_layout
app = demo_06_roi();
```

The layout test and demo use synthetic images. The demo stores its annotations under `roi06_demo`. The files listed in `release_06d.json` are checked byte for byte. Preserve their line endings when copying them.

## Annotate study acquisitions

The study configuration uses the sixth acquisition, corresponding to five minutes post-injection, for the 24 participant folders `subj_07` through `subj_30`. For each subject, the historical loader numbers timestamp folders in MATLAB directory order among subdirectories with a hyphen in the name. The expected folders and files for the sixth acquisition are:

| Relative path within the acquisition folder | Source |
| --- | --- |
| `cropped_set_preprocess/swirimg_NNNN.mat` | Corrected, registered reflectance images |
| `spec_encoded_set/swirimg_NNNN.mat` | Corresponding 850 nm reference-encoded images |
| `iphone_registered/iphone_registered_crop.mat` | Registered conventional photograph used during review |

Use the six channel names `0540`, `0650`, `0850`, `1200`, `1300`, and `1600` in each stack. The source MAT files contain numeric images. All channels and the photograph must share the same grid. To use a documented shared acquisition support mask, set `SWIR_ROI06_SUPPORT_ROOT` to the folder containing `subj_NN.mat` files, each with a logical `validMask` and optional `Notes`.

The study records the encoded bands as the 850 nm intensity minus the target-band intensity and retains the measured 850 nm image in the reference channel. Some labels in the archived MATLAB condition table show the opposite subtraction order. ROI06 loads the saved `spec_encoded_set` intensities, and the labels do not affect the arrays or display.

The original stretched annotation views are preserved for placing and reviewing the ROI boundaries and for opening the study's frozen display caches. The exported geometry and masks are the annotation inputs to analysis. The quantitative workflow separately renders and measures images with histogram remapping disabled.

```matlab
setenv('SWIR_SUBJECT_ROOT', '/path/to/Saline Dorsal Injections');
setenv('SWIR_ROI06_STORE_ROOT', '/path/to/writable/roi06_annotations');

prepare_06_study
app = launch_06_roi('reader01');
```

The coordinator runs `prepare_06_study` before assigning readers and checks the preparation status table for errors. Each reader uses a consistent ID. To extend a frozen study, use the original source files recorded in its rendering recipe, its existing annotation store and extension receipts, and the original study configuration and support data. ROI06 validates the full text of its display helpers when adding a view to an existing store. The default StudyID is `wheal5min_v1`.

Use **Apply** to commit a drawing, review the designated views and background, and finalize the case. To export a completed reader workspace from MATLAB, run:

```matlab
snapshotFolder = export_06_roi('reader01');
```

The separate Paper15 workflow produced the coordinator’s accepted baseline alignment and coverage reviews. The [core cohort analysis](../../../README.md) describes where to place these records for paired measurements.
