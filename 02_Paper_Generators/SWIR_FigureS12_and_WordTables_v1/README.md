# Figure S12 and supplemental Tables S1–S3

The MATLAB exporters read a locked SWIR analysis run. Figure S12 uses saved paired gains and regression diagnostics. Tables S1–S3 also require the **completed SAM/MedSAM scoring results for that same lock** to populate Table S2B. Obtain these analysis inputs separately or generate them with the core pipeline and [SAM scoring integration](../SWIR_SAM_Rerun_Integration_v1/README.md).

## Run both exports

Open `RUN_S12_AND_WORD_TABLES.m` in MATLAB and click **Run**. Choose the run folder under `SWIR_MSI_Project/tables/locked` and then the completed SAM scoring folder. For a scripted export, start MATLAB in the repository root and set the three input paths and identifiers below.

```matlab
addpath(fullfile(pwd, '02_Paper_Generators', 'SWIR_FigureS12_and_WordTables_v1'))
projectRoot = '/path/to/SWIR_MSI_Project';
runID = "pure_v1_20261206_040628_b716861c";  % Replace with your locked run ID.
modelResultsFolder = '/path/to/completed/SAM/scoring/results';

Report = export_s12_and_tables_v1(projectRoot, runID, ...
    'ModelResultsFolder', modelResultsFolder);
disp(Report.OutputFolder)
```

`projectRoot` must contain `startup_swir.m` and the populated `tables/locked/<runID>` directory, including the lock, frozen run manifest, figures and subjects manifests, and the CSVs below. The exporters verify the hashes of the tables they consume. The scoring folder must contain `model_table_s2b.csv`, `provenance.json`, and `output_file_hashes.csv`. The exporter checks the run ID, completion status, lock hash, and model-table hash. A folder of inference masks still needs to go through the scoring integration.

| Export | Source CSVs from the locked run |
| --- | --- |
| Figure S12 | `paired_gain_diagnostics.csv`, `ita_diagnostics.csv` |
| Tables S1–S3 | `roc_summary.csv`, `roc_differences.csv`, `reader_agreement.csv`, `roi_sensitivity_summary.csv`, `paired_ablation.csv`, `ita_regression.csv`, `pigmentation_groups.csv` |

To run either export independently, use the same paths. Only the Word tables require SAM scores.

```matlab
FigureReport = export_figure_s12_classic_v1(projectRoot, runID);
TableReport = export_supplement_tables_word_v1(projectRoot, runID, ...
    'ModelResultsFolder', modelResultsFolder);
```

Each export accepts an optional `'OutputFolder'` naming a new or empty directory. The combined export defaults to a new timestamped directory under this package's `exports` folder. The zero-argument API is available for installations with the separately supplied, hash-verified numeric bundles. The code-only distribution uses the project calls above.

## Figure S12

| Panel | X axis | Y axis |
| --- | --- | --- |
| A | Normal quantile | Paired SWIR minus photograph difference (ΔE) |
| B | Normal quantile | SWIR–ITA residual (ΔE) |
| C | Fitted SWIR ΔE | SWIR–ITA residual (ΔE) |

The Q–Q panels use plotting positions `(rank − 0.5)/n` and reference lines based on the sample mean and standard deviation. The regression panels use the saved fitted values and residuals. The combined export writes a combined figure and individual panels to `Figure_S12` in PNG (600 dpi by default), PDF, SVG and editable MATLAB FIG formats, with full-precision diagnostic CSVs and provenance.

## Supplemental tables

| Table | Contents |
| --- | --- |
| S1 | Primary-reader known-site ROC comparisons across photography and all eight MSI conditions. |
| S2A–C | Four-reader absolute-agreement ICCs, reader and model ROC and pigmentation-group comparisons, and geometric/background sensitivity across complete policies. |
| S3A–D | Paired ablation contrasts, SWIR ΔE–ITA regression, pigmentation-group differences, and comparisons in which the Holm-adjusted paired-t and signed-rank tests fall on opposite sides of 0.05. |

The combined export writes individual and combined editable DOCX files to `Word_Tables`, alongside section CSVs, full-precision source CSVs, the formatted table specification (`Word_Tables/table_specifications.json`), and provenance. The MATLAB writer generates native Word tables directly. Run `check_swir_word_writer_v1` to exercise the writer with a temporary fixture.

The optional Python Word renderer accepts a formatted table specification via `--spec` and an output directory via `--output-dir`. The optional Python S12 renderer accepts a separately supplied diagnostic snapshot via `--source-dir`, with `source_manifest.json`, `S12_current_reader01_diagnostics.csv`, `human_gain_reference.csv`, `human_ita_regression_selected.csv`, and any other files named in that manifest. It requires NumPy and Matplotlib. Both Python scripts provide `--help`.
