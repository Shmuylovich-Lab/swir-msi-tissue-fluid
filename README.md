# SWIR MSI manuscript: analysis and figure-generation code

This repository contains the MATLAB and supporting Python source code for the manuscript's multispectral short-wave infrared (SWIR) imaging analysis and its selected figure and supplemental-table generators.

## Code development

The authors used GPT 6.2 Astra Ultra to assist with code development and manually verified the resulting code.

## What is included

- `01_Core_Pipeline/SWIR_MSI_Project`: dataset discovery and indexing, image processing, ROI import and review, five-minute contrast and paired-time measurements, statistical analyses, validation and results locking.
- `02_Paper_Generators`: figure- and table-specific MATLAB packages, including the Figure 2 video workflow, Figure 3 colorimetry, locked-run Figure 5 assets, Figure 4/6/7, and supplemental Figures S7–S12 and Tables S1–S3. Some panels and schematic elements are assembled separately from generated assets.

This is a **code-only release**. The documentation records selected summary results, and the Figure 2 tracker includes the manually chosen landmarks and time windows for the study video. Running the study analyses requires separately supplied data, including the original images or video, cohort ROI masks and review records, spectral measurements and locked tables. The SAM integration uses separately supplied model masks and scoring records.

## Software environment

The MATLAB pipeline was developed and evaluated in MATLAB R2023b on macOS. The core pipeline uses Image Processing Toolbox and Statistics and Machine Learning Toolbox. From the extracted repository root, run `report = check_release_paths` in MATLAB to check startup, entry-point resolution, and statically detected source dependencies without study data. The SAM/MedSAM integration scores masks generated separately.

## Reproduction workflow

1. Supply the study dataset, the study configuration and manifests under `metadata/`, and the accepted ROI annotations and associated review records described in the [core README](01_Core_Pipeline/SWIR_MSI_Project/README.md).
2. Configure the `SWIR_MSI_Project` root and index the inputs.
3. Run image processing and ROI import, then `run_03_measure` and `run_04_analyze` with a **new run ID**. Existing locked results are immutable; the pipeline enforces source and code hashes.
4. Validate and lock a complete analysis with `run_05_lock`, subject to its completeness and provenance checks.
5. Use the dedicated exporters under `02_Paper_Generators`. When using the core pipeline’s convenience entry point, specify `run_pipeline(projectRoot,'MakeFigures',false)` and generate the manuscript panels from the locked run afterward.

| Output | Entry point and required inputs |
| --- | --- |
| Figure 2 | Original video, tracking records, and study-specific configuration for remeasurement, or exported measurements for replotting. See the [Figure 2 README](02_Paper_Generators/Figure02_Video/README.md). |
| Figure 3 | Konica measurements and frozen participant ITA values. See the [Figure 3 README](02_Paper_Generators/Figure03_Colorimetry/README.md). |
| Figure S11 | `export_figure_s11_complete_v2` combines the four human readers and four model conditions using the locked human results and completed model scores. The separate `export_figure_s11_panels_v1` produces the human-only panels. See the [complete S11 workflow](02_Paper_Generators/SWIR_SAM_Rerun_Integration_v1/README.md). |
| Figure S12 and Tables S1–S3 | Run `RUN_S12_AND_WORD_TABLES` and select the locked run and its completed SAM scoring folder. Figure S12 alone uses the locked regression and paired-gain diagnostics. The no-argument functions require separately supplied source manifests and numeric bundles. See the [S12 and table instructions](02_Paper_Generators/SWIR_FigureS12_and_WordTables_v1/README.md). |

**Do not pass the published run ID as a mutable run in a newly configured project.** Run identifiers and saved source hashes are tied to their original source acquisition and review context.

## Prior MATLAB validation of the study analysis

- Six core MATLAB pipeline entry points were checked for static MATLAB source dependencies; no source-code dependencies outside the curated release were detected after correcting MATLAB search-path precedence.
- Seventeen synthetic/unit tests completed successfully.
- In an isolated working environment, all 24 participant measurement cases were processed from the final approved source arrays and ROI records. This yielded 864 nominal, 1,728 paired-time and 134,910 ROI-policy rows.
- Ten regenerated measurement/statistical CSV tables agreed with the final working tables within the comparison tolerance (no differing values reported): nominal and paired-time measurements, condition summary, ablation, ITA regression, pigmentation groups, ROC summary and differences, reader agreement, and ROI sensitivity.
- Release figure exporters were exercised for Figures 4, 6, 7, S7–S12 and Tables S1–S3 (including the combined four-reader plus four-model Figure S11). The locked-run Figure 5 asset exporter was exercised on two test subjects. Figure 2 video and Figure 3 colorimetry generator inclusion were reviewed, but full execution was not independently revalidated during this release audit.

These results come from the prior MATLAB validation with approved inputs. On the original study video, the three public Python tracking scripts reproduced the 866-row trajectory CSV and the needle-exclusion PNG byte-for-byte. The Python reference renderers reproduced the nine archived Figure S8–S10 panel PNGs pixel-for-pixel, and the Python Word exporter reproduced all 290 cells across the eight sections of Tables S1–S3 from the archived table specification. The panel and Word comparisons exercise rendering from saved results. The MATLAB startup, native exporters and subject 09 Figure 5 panel still require a fresh run on this archive.

## Figure 5

The manuscript's Figure 5 uses **subject 09**, the saved `pre`, `one_min`, and `five_min` acquisitions from the already cropped/registered image field, with no additional figure-specific crop. The preferred implementation is `02_Paper_Generators/Figure05_Narrowband/export_figure5_locked_assets.m`, which reads the final saved wavelength, encoded and display products rather than reconstructing an earlier rendering pipeline. See that folder's README.

## Data availability and rights

Access to the original images, videos, cohort masks and study records is handled separately from access to this code. 

## License

Copyright © 2026 Washington University in St. Louis.

This software is made publicly available for non-commercial
use under the terms of the Washington University User Agreement.

Commercial use or sale of this software is prohibited under
this agreement. No rights to other intellectual property,
including patents, are granted.

Please see the [LICENSE](LICENSE.MD) file for the complete terms
and conditions of use.