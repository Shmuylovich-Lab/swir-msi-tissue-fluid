#!/usr/bin/env python3
"""Render separate S8 panels from the accompanying selected evidence tables.

These are plot exports, not a new statistical analysis. The source_data files
retain their original provenance; see SOURCE_PROVENANCE.json. The MATLAB
exporter in this package reads the user's current locked run directly.

Usage:
    python3 render_s8_reference.py
    python3 render_s8_reference.py --source-dir /path/to/source_data

Requires Python 3.9+, NumPy, and Matplotlib. Output: 600-dpi PNG, editable vector
PDF/SVG for each panel, a combined review preview, and numerical validation JSON.
"""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib import font_manager


PURPLE = "#7E2F8E"
GRAY = "#74787F"
AXIS = "#353535"
LIGHT = "#C8C8C8"
CONDITION_SWIR = "Encoded_SWIR_historicalStretch"
CONDITION_PHOTO = "iPhone_RGB"
READER = "reader01"
METRIC = "DeltaE_CIE76"
FIGSIZE = (3.8, 3.65)
ROC_POSITION = (0.205, 0.165, 0.725, 0.75479452055)
C_POSITION = (0.095, 0.165, 0.865, 0.75479452055)


def read_csv(path: Path) -> list[dict]:
    with path.open(newline="", encoding="utf-8-sig") as handle:
        return list(csv.DictReader(handle))


def select_one(rows: list[dict], **keys: str) -> dict:
    selected = [row for row in rows if all(row.get(k) == v for k, v in keys.items())]
    if len(selected) != 1:
        raise ValueError(f"Expected exactly one row for {keys}; found {len(selected)}")
    return selected[0]


def apply_style() -> str:
    available = {entry.name for entry in font_manager.fontManager.ttflist}
    font = next((f for f in ("Arial", "Liberation Sans", "DejaVu Sans") if f in available), "DejaVu Sans")
    plt.rcParams.update({
        "font.family": font,
        "font.size": 11,
        "axes.labelsize": 12,
        "axes.labelweight": "bold",
        "axes.titleweight": "bold",
        "axes.titlesize": 11.5,
        "axes.linewidth": 1.2,
        "axes.edgecolor": AXIS,
        "xtick.color": AXIS,
        "ytick.color": AXIS,
        "text.color": AXIS,
        "pdf.fonttype": 42,
        "ps.fonttype": 42,
        "svg.fonttype": "none",
        "savefig.facecolor": "white",
        "axes.unicode_minus": True,
    })
    return font


def export(fig, stem: Path) -> None:
    # Fixed figure bounds preserve matching dimensions between the three files.
    for suffix in ("png", "pdf", "svg"):
        fig.savefig(stem.with_suffix("." + suffix), dpi=600, facecolor="white")


def base_axes(fig, position):
    ax = fig.add_axes(position)
    ax.spines["right"].set_visible(False)
    ax.spines["top"].set_visible(False)
    ax.tick_params(direction="out", length=4, width=1.1, pad=3)
    ax.grid(False)
    return ax


def roc_panel(curves, summaries, group, letter, destination):
    fig = plt.figure(figsize=FIGSIZE, facecolor="white")
    ax = base_axes(fig, ROC_POSITION)
    ax.plot([0, 1], [0, 1], color=LIGHT, linewidth=0.9,
            linestyle=(0, (1.2, 3)), zorder=0)
    checks = []
    aucs = []
    for condition, color, width in ((CONDITION_SWIR, PURPLE, 2.5),
                                     (CONDITION_PHOTO, GRAY, 2.15)):
        key = dict(ReaderID=READER, ConditionName=condition, Metric=METRIC, Group=group)
        summary = select_one(summaries, **key)
        assert summary["Status"] == "complete"
        assert int(summary["NSubjects"]) == 12
        assert int(summary["NPre"]) == 12 and int(summary["NPost"]) == 12
        selected = [r for r in curves if all(r.get(k) == v for k, v in key.items())]
        selected.sort(key=lambda r: int(r["PointOrder"]))
        x = np.array([float(r["FPR"]) for r in selected])
        y = np.array([float(r["TPR"]) for r in selected])
        assert len(x) >= 2 and np.all(np.isfinite(x)) and np.all(np.isfinite(y))
        assert np.all((x >= 0) & (x <= 1)) and np.all((y >= 0) & (y <= 1))
        assert np.all(np.diff(x) >= -1e-12) and np.all(np.diff(y) >= -1e-12)
        assert np.allclose((x[0], y[0], x[-1], y[-1]), (0, 0, 1, 1))
        auc = float(summary["AUC"])
        trap = float(np.sum(np.diff(x) * (y[:-1] + y[1:]) / 2))
        assert abs(trap - auc) < 1e-12
        # These are the saved ROC vertices. Connecting consecutive vertices
        # preserves the exact empirical curve, including vertical/horizontal steps.
        ax.plot(x, y, color=color, linewidth=width, solid_capstyle="butt",
                solid_joinstyle="miter", clip_on=False, zorder=3)
        aucs.append(auc)
        checks.append({**key, "Rows": len(selected), "AUC": auc,
                       "AUCFromVertices": trap, "NSubjects": 12})
    ax.set(xlim=(0, 1), ylim=(0, 1), xticks=[0, 0.5, 1], yticks=[0, 0.5, 1])
    ax.set_xticklabels(["0", "0.5", "1"])
    ax.set_yticklabels(["0", "0.5", "1"])
    ax.set_xlabel("False-positive rate", labelpad=7)
    ax.set_ylabel("Sensitivity", labelpad=5)
    title = "ITA < 10° (n = 12, Darker)" if group == "DPS" else "ITA ≥ 10° (n = 12, Lighter)"
    ax.set_title(title, pad=9)
    fig.text(0.035, 0.985, letter, weight="bold", size=17, va="top", color="black")
    # A small, aligned in-panel legend follows the original S8 design.
    ax.text(0.93, 0.245, "AUC", transform=ax.transAxes, ha="right", va="center",
            size=10.5, weight="bold")
    ax.plot([0.785, 0.93], [0.222, 0.222], transform=ax.transAxes,
            color=AXIS, linewidth=0.7, clip_on=False)
    for yy, label, color, value in ((0.164, "Encoded SWIR", PURPLE, aucs[0]),
                                    (0.077, "Photography", GRAY, aucs[1])):
        ax.plot([0.245, 0.31], [yy, yy], transform=ax.transAxes,
                color=color, linewidth=2.5, solid_capstyle="butt")
        ax.text(0.325, yy, label, transform=ax.transAxes, ha="left", va="center", size=10.0)
        ax.text(0.93, yy, f"{value:.3f}", transform=ax.transAxes, ha="right", va="center", size=10.0)
    export(fig, destination / f"Figure_S8{letter}")
    return fig, checks


def contrast_panel(pigmentation, destination):
    fig = plt.figure(figsize=FIGSIZE, facecolor="white")
    ax = base_axes(fig, C_POSITION)
    ax.spines["left"].set_visible(False)
    ax.tick_params(axis="y", left=False)
    ax.set(xlim=(-20, 10), ylim=(-0.12, 1.6), xticks=[-20, -10, 0, 10], yticks=[])
    ax.axvline(0, color=LIGHT, linewidth=0.9, linestyle=(0, (1.2, 3)), zorder=0)
    conditions = [CONDITION_SWIR, CONDITION_SWIR + "_minus_iPhone_RGB"]
    labels = [r"$\overline{\Delta E}_{\mathrm{SWIR,darker}} - \overline{\Delta E}_{\mathrm{SWIR,lighter}}$",
              r"$\overline{\Delta E}_{\mathrm{SWIR-photo,darker}} - \overline{\Delta E}_{\mathrm{SWIR-photo,lighter}}$"]
    results = []
    for condition, label, y, color in zip(conditions, labels, [1.2, 0.4], [PURPLE, GRAY]):
        row = select_one(pigmentation, ReaderID=READER, ConditionName=condition, Metric=METRIC)
        assert row["Direction"] == "LPS minus DPS"
        assert row["GroupA"] == "LPS" and row["GroupB"] == "DPS"
        assert row["Status"] == "complete"
        assert int(row["N_A"]) == 12 and int(row["N_B"]) == 12
        estimate = -float(row["MeanDifference_AminusB"])
        lower = -float(row["CIU"])
        upper = -float(row["CIL"])
        assert lower < estimate < upper
        ax.errorbar(estimate, y, xerr=[[estimate-lower], [upper-estimate]],
                    fmt="o", color=color, markerfacecolor=color, markeredgecolor=color,
                    markersize=4.5, linewidth=1.8, capsize=4, capthick=1.2, zorder=3)
        ax.text(-19.2, y + 0.17, label, fontsize=10.1, va="center")
        annotation = f"{estimate:.2f} [{lower:.2f}, {upper:.2f}]".replace("-", "−")
        ax.text(-19.2, y - 0.17, annotation, fontsize=11.0, va="center")
        results.append({"ConditionName": condition, "ReaderID": READER, "Metric": METRIC,
                        "Direction": "Darker minus lighter", "Estimate": estimate,
                        "WelchCIL": lower, "WelchCIU": upper,
                        "N_Darker": 12, "N_Lighter": 12})
    ax.set_xlabel("Darker − lighter (ΔE)", labelpad=7)
    fig.text(0.035, 0.985, "C", weight="bold", size=17, va="top", color="black")
    export(fig, destination / "Figure_S8C")
    return fig, results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    base = Path(__file__).resolve().parent
    parser.add_argument("--source-dir", type=Path, default=base / "source_data")
    parser.add_argument("--output-dir", type=Path, default=base / "panels")
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    curves = read_csv(args.source_dir / "roc_curves.csv")
    summaries = read_csv(args.source_dir / "roc_summary.csv")
    pigmentation = read_csv(args.source_dir / "pigmentation_groups.csv")
    font = apply_style()
    fa, ca = roc_panel(curves, summaries, "DPS", "A", args.output_dir)
    fb, cb = roc_panel(curves, summaries, "LPS", "B", args.output_dir)
    fc, cc = contrast_panel(pigmentation, args.output_dir)
    # A low-resolution overview is for quick review; individual exports are
    # the publication components and retain the full 600-dpi pixel dimensions.
    canvases = []
    for fig in (fa, fb, fc):
        fig.set_dpi(180)
        fig.canvas.draw()
        canvases.append(np.asarray(fig.canvas.buffer_rgba()).copy())
    preview = np.concatenate(canvases, axis=1)
    plt.imsave(args.output_dir / "Figure_S8_preview.png", preview, dpi=180)
    validation = {"Renderer": "render_s8_reference.py", "SourceDir": str(args.source_dir),
                  "FigureSizeInches": FIGSIZE, "PNGResolutionDPI": 600,
                  "PNGSizePixels": [int(FIGSIZE[0]*600), int(FIGSIZE[1]*600)],
                  "Font": font, "ROCAxesPosition": ROC_POSITION, "CAxesPosition": C_POSITION,
                  "ROCLineWidths": {"SWIR": 2.5, "Photography": 2.15},
                  "ROCTicks": [0, 0.5, 1], "CTicks": [-20, -10, 0, 10],
                  "ROCChecks": ca+cb, "ContrastChecks": cc,
                  "SourcePolicy": "Saved table values; no refitting or bootstrapping.",
                  "Status": "pass"}
    (args.output_dir / "render_validation.json").write_text(json.dumps(validation, indent=2)+"\n")
    plt.close("all")
    print(json.dumps(validation, indent=2))


if __name__ == "__main__":
    main()
