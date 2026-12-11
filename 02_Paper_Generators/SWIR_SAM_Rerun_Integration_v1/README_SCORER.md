# SAM and MedSAM mask scoring

For the complete figure and table workflow, see the [Figure S11 instructions](README.md).

## Inputs

- A populated, locked study project containing the four-reader human results for participants `subj_07` through `subj_30`. The scorer reads the pre-injection and five-minute processed image records, Reader 1 ROI records, and reviewed Reader 1 common coverage masks for paired measurements. It verifies these inputs against the run’s source records.
- The separately supplied `v2_Run.zip`, its extracted folder, or its immediate parent. The `v2_Run` folder contains `sam_v2_one_click_box_run_v2` and `medsam_one_click_box_run_v2`. Each contains raw and encoded input masks for all 24 participants. Each MAT file has a binary, nonempty `roi_mask` and `background_mask` on the original image grid. The two regions must be disjoint.
- The matching 96-row `rerun_mask_inventory.csv`. The scorer checks file identities and mask-array fingerprints against the independent inventory. A completed score directory also retains its copy in `audit/rerun_mask_inventory.csv`.

From this generator folder, call the scorer alone with the populated project, locked run ID, masks and inventory

```matlab
ModelReport = run_sam_rerun_integration_v1(projectRoot,runID,maskInput, ...
    'InventoryFile',inventory);
```

## Measurements and checks

Five-minute scores compare final SWIR and photography on single-acquisition support. Paired ROC scores use each model’s ROI geometry at both time points on the reviewed common Reader 1 coverage. Reader 1 overlap uses the original lesion and background masks. Validation includes 48 nominal and 96 paired Reader 1 measurement checks and parity with the locked Reader 1 statistical summaries.

Each run writes four model summary rows, 96 participant–model gain rows, 192 nominal scores, 384 paired scores, mask overlap and ROC tables, and the audits under `tables/sam_reruns`. Figure S11A uses participant-bootstrap confidence intervals, S11B uses HC3 intervals, and S11C uses Dice medians and interquartile ranges. The model results also supply the paired ROC and pigmentation-group estimates for Table S2B.

## Optional mask comparison

`mask_audit/audit_sam_v2_masks.py` compares previous and rerun model masks. It requires Python, NumPy and SciPy, and three separately supplied ZIPs. From this generator folder, run

```sh
python3 mask_audit/audit_sam_v2_masks.py --new /path/to/v2_Run.zip \
    --old /path/to/SAM_Model.zip --human /path/to/human_cohort_results.zip \
    --output /path/to/mask_audit_results
```

The old/new comparisons measure agreement between model runs. Figure S11C uses agreement with Reader 1. The scorer requires the audited inventory described above.
