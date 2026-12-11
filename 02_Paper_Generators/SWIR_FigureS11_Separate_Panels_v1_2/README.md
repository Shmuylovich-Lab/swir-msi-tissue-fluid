# Figure S11 human-reader panels

For the **complete manuscript Figure S11** with four human readers and four model configurations, use [the combined S11 exporter](../SWIR_SAM_Rerun_Integration_v1/README.md). This folder renders the human-reader subset for panels A–D from the same locked study run.

In MATLAB R2023b, set the current folder to this generator and run

```matlab
projectRoot = '/path/to/populated/SWIR_MSI_Project';
runID = 'pure_v1_20261206_040628_b716861c';
Report = export_figure_s11_panels_v1(projectRoot,runID,'ReserveSAMRows',false);
disp(Report.OutputFolder)
```

The GUI launcher `RUN_FIGURE_S11_PANELS` selects the study run and also exports templates with space for four model rows. Those templates contain only human measurements. The historical `SAM_pending_templates` folder name and `Report.SAMStatus = "pending"` apply only to the model rows in this human-only export. The combined exporter reads the completed model scores.

[Required tables, outputs and layout options](README_MATLAB.md)
