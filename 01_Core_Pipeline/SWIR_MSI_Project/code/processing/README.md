# SWIR image processing

Use MATLAB R2023b or later with Image Processing Toolbox and the JVM. Keep the release directories together. The published cohort workflow starts with the original calibrated, co-registered, cropped bands and their encoded counterparts. These image stacks are separate study inputs.

## Render archived image stacks with the historical helpers

The `render_swir_study_acquisition` example below requires the matching historical release layout with `guis/roi06/helper_functions` and `analysis/shared_helpers/r12_grant_render_all.m` beside the processing directory. For the current manuscript pipeline, follow the [core cohort analysis](../../README.md), which computes encoding directly from the six preprocessed bands.

Use the original subject and acquisition folders. Each acquisition contains the folders below. Channels are 0540, 0650, 0850, 1200, 1300, and 1600 nm.

| Folder | Contents |
| --- | --- |
| `cropped_set_preprocess` | Six `swirimg_NNNN.mat` files containing corrected, registered, cropped intensities |
| `spec_encoded_set` | Six `swirimg_NNNN.mat` files containing reference-encoded intensities |
| `iphone_registered` | `iphone_registered_crop.mat` containing the registered, cropped conventional photograph |

```matlab
addpath("/path/to/release/processing");
[images, support, source] = render_swir_study_acquisition("/study/subjects", 7, 6);
```

The second argument selects the anonymized cohort number. The third selects the acquisition in the archived MATLAB `dir` ordering of timestamp directories. The study uses acquisition 1 as baseline and acquisition 6 for the five-minute measure. The `images` output contains the four ablation composites with and without display stretch and the photograph if available. The `source` output retains the loaded bands before any display manipulations.

The quantitative renderer requires `histogram_off_v1`. With display stretch, it uses nearest-value replacement of median-based outliers (threshold factor 4), followed by `stretchlim` and `imadjust` with 0.15 and 0.98 limits. The unstretched conditions use per-channel min–max scaling. The renderer retains the condition IDs used in archived results.

ROI06 retains its separate reader-display code and cached views so the original annotation interface can be reproduced. The numerical analysis renders directly from the original image stacks under its own policy. To resume an existing analysis in place, use the exact source version recorded in that batch. This release supports new batches and reading the original completed outputs.

## Reapply the reference subtraction

`export_swir_encoded_stack` computes signed double-precision `I850 - Iλ` on the corrected, cropped grid and writes an `img` variable per band when given a new output folder. The 850 nm difference image is zero for finite inputs. In the encoded VIS/NIR display, the original 850 nm array supplies the blue channel. The subtraction comes from `Final_Spectral_Encode_Subtract.m` on `natComm_pub` at commit `b619bdee7cb60be22e9d197b30af09c7f4ad87e4`. [Source snapshot](https://github.com/Shmuylovich-Lab/SWIR-Analysis-Code/tree/b619bdee7cb60be22e9d197b30af09c7f4ad87e4/Final%20codes)

```matlab
acquisition = "/study/subjects/subj_07/<timestamp>";
export_swir_encoded_stack(fullfile(acquisition, "cropped_set_preprocess"), ...
    fullfile("/study/rebuilds", "spec_encoded_set"), ...
    ArchivedFolder=fullfile(acquisition, "spec_encoded_set"));
```

The optional archive argument checks exact equality with the saved arrays before writing any new files. Use this comparison for the historical signed arrays. The current cohort pipeline computes its own full-image, per-band min–max normalization in `swir.encode_subtraction`.

## Apply the documented calibration to a new acquisition

`prepare_swir_acquisition` implements the revised Methods for one six-band acquisition with supplied raw, exposure-matched dark, and flat-field arrays. It applies the 540 nm median filter to the raw image before dark subtraction, computes the flat-field gain, and translates each corrected band to the 850 nm grid. Specify X and Y shifts in pixels, positive to the right and down. Supply paired landmark coordinates if the images also need a similarity transform to a common time-point grid. Supply the original crop rectangle if a cropped product is desired. The function returns the stages in memory and leaves the brightness values in their calibrated units. The dark-corrected flat-field values must be positive for this gain calculation.

```matlab
stages = prepare_swir_acquisition(raw, exposureMatchedDark, flatField, offsetsTo850, ...
    MovingPoints=movingByBand, FixedPoints=fixedByBand, CropPosition=positionCrop);
```

The preparation code is a portable implementation of the documented method. The archived calibration and acquisition arrays, exact registration workbooks and transforms, and saved crop definitions are necessary to verify whether it regenerates the published study stacks exactly. For the reported cohort, retain the original processed arrays and use the study rendering entry point.
