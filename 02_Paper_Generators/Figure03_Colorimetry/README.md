# Figure 3B and Figure S3

`build_figure3b_s3` plots the individual typology angle (ITA) used in the completed Paper15 run and the melanin and hemoglobin indices from the original Konica CSVs. Supply both external inputs. Image Processing Toolbox provides `lab2rgb` for the plotted color swatches.

| External study input | File layout and columns |
| --- | --- |
| Original Konica CSV directory | One CSV for each study code 07–30. The first number in the filename identifies the participant. The program also checks `Unused/sub26.csv` for code 26. Each file needs at least 14 columns and two data rows. |
| Frozen `ITA_used.csv` from Paper15 | Columns `Subject` and `ITA`, with one finite numeric ITA per participant from `subj_07` through `subj_30`. |

Run from the repository root and replace the three example paths with the locations of the two inputs and the desired output directory.

```matlab
addpath(fullfile(pwd,"02_Paper_Generators","Figure03_Colorimetry"))
konicaDir = "/path/to/Konica Data";
itaFile = "/path/to/Paper15/run/ITA_used.csv";
outputDir = "/path/to/spectrophotometry_figures";
build_figure3b_s3(konicaDir,itaFile,outputDir);
```

The exporter writes `Figure_3B_ITA.pdf` and `Figure_S3_Indices.pdf`. Both plots order participants by frozen ITA. For the skin-color swatches and index plots, the exporter uses Konica data rows 2 through the end, counting from the first data row after the header. It takes the median of columns 6 and 7 for the melanin and hemoglobin indices and the median of columns 12–14 for the L*, a*, b* swatches.
