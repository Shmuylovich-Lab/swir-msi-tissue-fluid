# Injection video measurement and tracking

These Python scripts recover the tracked wheal center and needle exclusion geometry from the original synchronized `SWIR1300_VIS_NSInjectionAnalyze.mp4` using the original reviewed image landmarks. This is the 3840 × 2160, 30 fps two-view composite specified by the [Figure 2 and S6 MATLAB workflow](../README.md). Synchronization, alignment and editing of the original camera recordings for Supplementary Video 1 precede this workflow.

Run from this directory with Python, NumPy, SciPy, Pillow, FFmpeg and ffprobe. Point both workflows to the exact composite and retain the checksums. The recordings and the manually reviewed exact marker ROI file are study inputs. Set `config` to `measurement_config.json` in the extracted `Figure_2_MATLAB_ROI_Regeneration.zip` companion package.

```bash
video="/path/to/SWIR1300_VIS_NSInjectionAnalyze.mp4"
out="/path/to/new/video_analysis"
config="/path/to/extracted/Figure_2_MATLAB_ROI_Regeneration/measurement_config.json"
python track_injection.py "$video" --out "$out/tracking" --cache "$out/cache"
python fit_formed_wheal_center.py "$video" --out "$out/center" --cache "$out/cache" \
  --track "$out/tracking/site_trajectory.csv" \
  --tracking-metadata "$out/tracking/tracking_metadata.json" \
  --config "$config"
python fit_swir_needle.py "$video" --cache "$out/cache" \
  --track "$out/center/formed_center_trajectory.csv" \
  --out "$out/center/registered_needle_segments.csv" \
  --center-provenance "$out/center/center_provenance.json" \
  --mask-output "$out/center/fixed_needle_overlap_mask.png"
```

The Python steps write `formed_center_trajectory.csv` and `fixed_needle_overlap_mask.png`. For the measurements and panels, pass the verified study geometry to the MATLAB figure renderer along with the original `figure_2_frame_selection.csv` for the independently reviewed 0, 10 and 40 s frames.
