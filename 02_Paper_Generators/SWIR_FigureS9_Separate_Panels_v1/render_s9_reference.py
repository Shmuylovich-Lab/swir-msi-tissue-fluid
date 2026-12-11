#!/usr/bin/env python3
"""Render separate Figure S9 panels from saved corrected ROC tables.

Usage:
    python3 render_s9_reference.py
    python3 render_s9_reference.py --source-dir /path/to/source_data
    python3 render_s9_reference.py --panel-letters false

This is a figure exporter, not a statistical analysis. The curves retain their
saved threshold ordering; they are neither smoothed nor refitted. No legends
or AUC annotations are drawn. See source_data/legend_values.csv for the legend
values to add manually and SOURCE_PROVENANCE.json for the source identities.

Requires Python 3.9+, NumPy and Matplotlib. Exports separate 600-dpi PNGs,
vector PDFs/SVGs, a combined review preview and numerical validation JSON.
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
ORANGE = "#C56A0C"
GRAY = "#74787F"
AXIS = "#353535"
LIGHT = "#C8C8C8"
GRID = "#E6E6E6"
READER = "reader01"
METRIC = "DeltaE_CIE76"
GROUP = "All"
FIGSIZE = (3.8, 3.65)
ROC_POSITION = (0.205, 0.165, 0.725, 0.75479452055)
DASH_PATTERN = (4.0, 3.0)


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
        "lines.scale_dashes": False,
    })
    return font


def export(fig, stem: Path) -> None:
    # Fixed canvas bounds preserve matching individual-panel dimensions.
    for suffix in ("png", "pdf", "svg"):
        fig.savefig(stem.with_suffix("." + suffix), dpi=600, facecolor="white")


def panel_spec(letter: str):
    suffix = "noStretch" if letter == "A" else "historicalStretch"
    # Draw lower-discrimination curves first. Coincident saved curve segments
    # remain coincident; no curve is offset to make it appear different.
    return [
        ("iPhone_RGB", "Photography", GRAY, "solid", 2.2),
        ("Raw_VISNIR_" + suffix, "Unencoded VIS/NIR", ORANGE, "dashed", 2.2),
        ("Encoded_VISNIR_" + suffix, "Encoded VIS/NIR", ORANGE, "solid", 2.2),
        ("Raw_SWIR_" + suffix, "Unencoded SWIR", PURPLE, "dashed", 2.5),
        ("Encoded_SWIR_" + suffix, "Encoded SWIR", PURPLE, "solid", 2.5),
    ]


def roc_panel(curves, summaries, letter, destination, panel_letters=True):
    fig = plt.figure(figsize=FIGSIZE, facecolor="white")
    ax = fig.add_axes(ROC_POSITION)
    ax.spines["right"].set_visible(False)
    ax.spines["top"].set_visible(False)
    ax.tick_params(direction="out", length=4, width=1.1, pad=3)
    ax.set(xlim=(0, 1), ylim=(0, 1), xticks=[0, 0.5, 1], yticks=[0, 0.5, 1])
    ax.set_xticklabels(["0", "0.5", "1"])
    ax.set_yticklabels(["0", "0.5", "1"])
    ax.minorticks_off()
    ax.set_axisbelow(True)
    ax.grid(True, which="major", color=GRID, linewidth=0.65)
    ax.plot([0, 1], [0, 1], color=LIGHT, linewidth=0.9,
            linestyle=(0, (1.2, 3.0)), zorder=1)
    checks = []
    for order, (condition, label, color, line_style, width) in enumerate(panel_spec(letter)):
        key = dict(ReaderID=READER, ConditionName=condition, Metric=METRIC, Group=GROUP)
        summary = select_one(summaries, **key)
        assert summary["Status"] == "complete"
        assert summary["MeasurementSet"] == "matched_pre_five_min_support"
        assert int(summary["NSubjects"]) == 24
        assert int(summary["NPre"]) == 24 and int(summary["NPost"]) == 24
        selected = [r for r in curves if all(r.get(k) == v for k, v in key.items())]
        selected.sort(key=lambda r: int(r["PointOrder"]))
        point_order = [int(r["PointOrder"]) for r in selected]
        assert len(point_order) == len(set(point_order))
        x = np.array([float(r["FPR"]) for r in selected])
        y = np.array([float(r["TPR"]) for r in selected])
        assert len(x) >= 2 and np.all(np.isfinite(x)) and np.all(np.isfinite(y))
        assert np.all((x >= 0) & (x <= 1)) and np.all((y >= 0) & (y <= 1))
        assert np.all(np.diff(x) >= -1e-12) and np.all(np.diff(y) >= -1e-12)
        assert np.allclose((x[0], y[0], x[-1], y[-1]), (0, 0, 1, 1), atol=1e-12)
        auc = float(summary["AUC"])
        area = float(np.sum(np.diff(x) * (y[:-1] + y[1:]) / 2))
        assert abs(area - auc) < 1e-12
        # Straight joins of the original saved vertices preserve the empirical
        # ROC, including any tied-score diagonal segments; no stairs or spline.
        pattern = "-" if line_style == "solid" else (0, DASH_PATTERN)
        ax.plot(x, y, color=color, linewidth=width, linestyle=pattern,
                solid_capstyle="butt", dash_capstyle="butt",
                solid_joinstyle="miter", dash_joinstyle="miter",
                clip_on=False, zorder=order+2)
        checks.append({"Panel": letter, "DisplayLabel": label, **key,
                       "Rows": len(selected), "AUC": auc, "AUCFromVertices": area,
                       "NSubjects": 24, "Color": color, "LineStyle": line_style,
                       "LineWidthPt": width})
    ax.set_xlabel("False-positive rate", labelpad=7)
    ax.set_ylabel("Sensitivity", labelpad=5)
    title = "No display stretch" if letter == "A" else "With display stretch"
    ax.set_title(title, pad=9)
    if panel_letters:
        fig.text(0.035, 0.985, letter, weight="bold", size=17, va="top", color="black")
    assert ax.get_legend() is None
    export(fig, destination / f"Figure_S9{letter}")
    return fig, checks


def parse_bool(value):
    if isinstance(value, bool):
        return value
    if value.lower() in ("true", "1", "yes"):
        return True
    if value.lower() in ("false", "0", "no"):
        return False
    raise argparse.ArgumentTypeError("Use true or false.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    base = Path(__file__).resolve().parent
    parser.add_argument("--source-dir", type=Path, default=base / "source_data")
    parser.add_argument("--output-dir", type=Path, default=base / "panels")
    parser.add_argument("--panel-letters", type=parse_bool, default=True)
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    curves = read_csv(args.source_dir / "roc_curves.csv")
    summaries = read_csv(args.source_dir / "roc_summary.csv")
    font = apply_style()
    fa, ca = roc_panel(curves, summaries, "A", args.output_dir, args.panel_letters)
    fb, cb = roc_panel(curves, summaries, "B", args.output_dir, args.panel_letters)
    # Lower-resolution combined preview is for review only. Individual PNGs
    # retain 600 dpi and matching 2280 x 2190 pixel dimensions.
    canvases = []
    for fig in (fa, fb):
        fig.set_dpi(180)
        fig.canvas.draw()
        canvases.append(np.asarray(fig.canvas.buffer_rgba()).copy())
    plt.imsave(args.output_dir / "Figure_S9_preview.png", np.concatenate(canvases, axis=1), dpi=180)
    checks = ca + cb
    photo = [r for r in checks if r["ConditionName"] == "iPhone_RGB"]
    assert len(photo) == 2 and photo[0]["AUC"] == photo[1]["AUC"]
    validation = {
        "Renderer": "render_s9_reference.py", "SourceDir": str(args.source_dir),
        "FigureSizeInches": FIGSIZE, "PNGResolutionDPI": 600,
        "PNGSizePixels": [2280, 2190], "Font": font,
        "ROCAxesPosition": ROC_POSITION,
        "PhysicalAxesWidthInches": FIGSIZE[0]*ROC_POSITION[2],
        "PhysicalAxesHeightInches": FIGSIZE[1]*ROC_POSITION[3],
        "AxesTicks": [0, 0.5, 1], "MajorGridOnly": True,
        "LegendDrawn": False, "AUCAnnotationsDrawn": False,
        "PanelLetters": args.panel_letters, "DashPatternPt": DASH_PATTERN,
        "Checks": checks, "PhotographyIdenticalAcrossPanels": True,
        "SourcePolicy": "Saved FPR/TPR in PointOrder; no refitting, smoothing, flipping or bootstrapping.",
        "Status": "pass",
    }
    (args.output_dir / "render_validation.json").write_text(json.dumps(validation, indent=2)+"\n")
    plt.close("all")
    print(json.dumps(validation, indent=2))


if __name__ == "__main__":
    main()
