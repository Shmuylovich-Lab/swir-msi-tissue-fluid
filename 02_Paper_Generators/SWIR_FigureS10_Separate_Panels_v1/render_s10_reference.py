#!/usr/bin/env python3
"""Render separate Figure S10 A-D from saved corrected Bhattacharyya ROC data.

Usage:
    python3 render_s10_reference.py
    python3 render_s10_reference.py --source-dir /path/to/source_data
    python3 render_s10_reference.py --panel-letters false

The source tables retain their approved-reference identity. The associated
MATLAB exporter reads the fresh locked run directly. This script only renders
saved ROC vertices; it does not refit, smooth, reverse, or resample them.
Legends and AUC values are deliberately absent from the plots. See the
accompanying legend_values.csv when assembling the figure in BioRender.

Requires Python 3.9+, NumPy and Matplotlib. Outputs separate 600-dpi PNG,
vector PDF/SVG, a two-by-two preview, and numerical validation JSON.
"""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path
import xml.etree.ElementTree as ET

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib import font_manager


READER = "reader01"
GROUP = "All"
FIGSIZE = (3.8, 3.65)
ROC_POSITION = (0.205, 0.165, 0.725, 0.75479452055)
AXIS = "#353535"
GRID = "#E6E6E6"
LIGHT = "#C8C8C8"
DASH_PATTERN = (4.0, 3.0)
COLORS = {"BhattacharyyaRGB": "#7E2F8E", "BD_R": "#B1524E",
          "BD_G": "#008373", "BD_B": "#246AA5"}
PHOTO_COLOR = "#74787F"
METRICS = ("BhattacharyyaRGB", "BD_R", "BD_G", "BD_B")
PANEL_INFO = {
    "A": ("SWIR", "noStretch", "SWIR, no display stretch"),
    "B": ("SWIR", "historicalStretch", "SWIR, with display stretch"),
    "C": ("VISNIR", "noStretch", "VIS/NIR, no display stretch"),
    "D": ("VISNIR", "historicalStretch", "VIS/NIR, with display stretch"),
}


def read_csv(path):
    with Path(path).open(newline="", encoding="utf-8-sig") as handle:
        return list(csv.DictReader(handle))


def select_one(rows, **keys):
    selected = [r for r in rows if all(r.get(k) == v for k, v in keys.items())]
    if len(selected) != 1:
        raise ValueError(f"Expected exactly one row for {keys}; found {len(selected)}")
    return selected[0]


def apply_style():
    fonts = {entry.name for entry in font_manager.fontManager.ttflist}
    font = next((f for f in ("Arial", "Liberation Sans", "DejaVu Sans") if f in fonts), "DejaVu Sans")
    plt.rcParams.update({
        "font.family": font, "font.size": 11,
        "axes.labelsize": 12, "axes.labelweight": "bold",
        "axes.titlesize": 11.5, "axes.titleweight": "bold",
        "axes.linewidth": 1.2, "axes.edgecolor": AXIS,
        "xtick.color": AXIS, "ytick.color": AXIS, "text.color": AXIS,
        "pdf.fonttype": 42, "ps.fonttype": 42, "svg.fonttype": "none",
        "savefig.facecolor": "white", "axes.unicode_minus": True,
        "lines.scale_dashes": False,
    })
    return font


def source_curve(curves, summaries, condition, metric):
    key = dict(ReaderID=READER, ConditionName=condition, Metric=metric, Group=GROUP)
    summary = select_one(summaries, **key)
    assert summary["Status"] == "complete"
    assert summary["MeasurementSet"] == "matched_pre_five_min_support"
    assert int(summary["NSubjects"]) == int(summary["NPre"]) == int(summary["NPost"]) == 24
    selected = [r for r in curves if all(r.get(k) == v for k, v in key.items())]
    selected.sort(key=lambda r: int(r["PointOrder"]))
    orders = [int(r["PointOrder"]) for r in selected]
    assert len(orders) >= 2 and len(orders) == len(set(orders))
    x = np.array([float(r["FPR"]) for r in selected])
    y = np.array([float(r["TPR"]) for r in selected])
    assert np.all(np.isfinite(x)) and np.all(np.isfinite(y))
    assert np.all((0 <= x) & (x <= 1)) and np.all((0 <= y) & (y <= 1))
    assert np.all(np.diff(x) >= -1e-12) and np.all(np.diff(y) >= -1e-12)
    assert np.allclose([x[0], y[0], x[-1], y[-1]], [0, 0, 1, 1], atol=1e-12, rtol=0)
    auc = float(summary["AUC"])
    area = float(np.sum(np.diff(x) * (y[1:] + y[:-1]) / 2))
    assert abs(area - auc) < 1e-12
    return x, y, {**key, "Rows": len(selected), "NSubjects": 24,
                  "AUC": auc, "AUCFromVertices": area}


def panel_specs(letter):
    """Draw reference first, components next, joint curves last."""
    modality, suffix, _ = PANEL_INFO[letter]
    specs = [("iPhone_RGB", "BhattacharyyaRGB", PHOTO_COLOR, "solid", 1.8)]
    for encoding in ("Raw", "Encoded"):
        condition = f"{encoding}_{modality}_{suffix}"
        for metric in ("BD_R", "BD_G", "BD_B"):
            if modality == "VISNIR" and encoding == "Encoded" and metric == "BD_B":
                continue  # Identical 850-nm reference appears once, as raw BD_B.
            specs.append((condition, metric, COLORS[metric],
                          "dashed" if encoding == "Raw" else "solid", 2.2))
    for encoding in ("Raw", "Encoded"):
        specs.append((f"{encoding}_{modality}_{suffix}", "BhattacharyyaRGB",
                      COLORS["BhattacharyyaRGB"],
                      "dashed" if encoding == "Raw" else "solid", 2.5))
    return specs


def validate_registry(registry):
    """Cross-check any supplied plot registry without relying on its order."""
    checks = []
    for letter in PANEL_INFO:
        rows = [r for r in registry if r["Panel"] == letter]
        expected = panel_specs(letter)
        assert len(rows) == len(expected), (letter, len(rows), len(expected))
        for condition, metric, color, linestyle, _ in expected:
            row = select_one(rows, ConditionName=condition, Metric=metric)
            if "ColorHex" in row:
                assert row["ColorHex"].upper() == color.upper()
            if "LineStyle" in row:
                assert row["LineStyle"].lower() == linestyle
        checks.append({"Panel": letter, "PlottedSeries": len(rows)})
    return checks


def export(fig, stem):
    for ext in ("png", "pdf", "svg"):
        fig.savefig(stem.with_suffix("." + ext), dpi=600, facecolor="white")


def draw_panel(curves, summaries, registry, letter, destination, panel_letters):
    fig = plt.figure(figsize=FIGSIZE, facecolor="white")
    ax = fig.add_axes(ROC_POSITION)
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.tick_params(direction="out", length=4, width=1.1, pad=3)
    ax.set(xlim=(0, 1), ylim=(0, 1), xticks=[0, 0.5, 1], yticks=[0, 0.5, 1])
    ax.set_xticklabels(["0", "0.5", "1"])
    ax.set_yticklabels(["0", "0.5", "1"])
    ax.minorticks_off()
    ax.set_axisbelow(True)
    ax.grid(True, which="major", color=GRID, linewidth=0.65)
    ax.plot([0, 1], [0, 1], color=LIGHT, linewidth=0.9,
            linestyle=(0, (1.2, 3)), zorder=1)
    checks = []
    panel_rows = [r for r in registry if r["Panel"] == letter]
    panel_rows.sort(key=lambda r: int(r["PlotOrder"]))
    for order, row in enumerate(panel_rows):
        condition, metric = row["ConditionName"], row["Metric"]
        color, linestyle = row["ColorHex"], row["LineStyle"]
        width = float(row["LineWidth"])
        x, y, check = source_curve(curves, summaries, condition, metric)
        # Exact consecutive ROC vertices preserve the empirical path, including
        # any tied-score diagonals. No offsets are applied to coincident curves.
        ax.plot(x, y, color=color, linewidth=width,
                linestyle="-" if linestyle == "solid" else (0, DASH_PATTERN),
                solid_capstyle="butt", dash_capstyle="butt",
                solid_joinstyle="miter", dash_joinstyle="miter",
                clip_on=False, zorder=order+2)
        checks.append({"Panel": letter, **check, "Color": color,
                       "LineStyle": linestyle, "LineWidthPt": width})
    ax.set_xlabel("False-positive rate", labelpad=7)
    ax.set_ylabel("Sensitivity", labelpad=5)
    ax.set_title(PANEL_INFO[letter][2], pad=9)
    if panel_letters:
        fig.text(0.035, 0.985, letter, fontsize=17, weight="bold", va="top", color="black")
    assert ax.get_legend() is None
    export(fig, destination / f"Figure_S10{letter}")
    return fig, checks


def compare_paths(curves, summaries, first, second, metric):
    xa, ya, ca = source_curve(curves, summaries, first, metric)
    xb, yb, cb = source_curve(curves, summaries, second, metric)
    same = np.array_equal(xa, xb) and np.array_equal(ya, yb)
    return {"FirstCondition": first, "SecondCondition": second, "Metric": metric,
            "FPRAndTPRIdentical": bool(same), "FirstAUC": ca["AUC"], "SecondAUC": cb["AUC"]}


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
    registry = read_csv(args.source_dir / "plot_registry.csv")
    registry_checks = validate_registry(registry)
    font = apply_style()
    figures, checks = [], []
    for letter in PANEL_INFO:
        fig, panel_checks = draw_panel(curves, summaries, registry, letter, args.output_dir, args.panel_letters)
        figures.append(fig)
        checks.extend(panel_checks)
    # The unchanged reference is plotted once only after verifying its equality.
    reference_checks = []
    for suffix in ("noStretch", "historicalStretch"):
        item = compare_paths(curves, summaries, f"Raw_VISNIR_{suffix}",
                             f"Encoded_VISNIR_{suffix}", "BD_B")
        assert item["FPRAndTPRIdentical"]
        reference_checks.append(item)
    joint_check = compare_paths(curves, summaries, "Raw_VISNIR_noStretch",
                               "Encoded_VISNIR_noStretch", "BhattacharyyaRGB")
    # A changed future run may separate the joint curves; it is never forced to
    # overlap. The equality is recorded for the supplied corrected reference.
    photo = [c for c in checks if c["ConditionName"] == "iPhone_RGB"]
    assert len(photo) == 4 and len({c["AUC"] for c in photo}) == 1
    canvases = []
    for fig in figures:
        fig.set_dpi(180)
        fig.canvas.draw()
        canvases.append(np.asarray(fig.canvas.buffer_rgba()).copy())
    preview = np.concatenate([np.concatenate(canvases[:2], axis=1),
                              np.concatenate(canvases[2:], axis=1)], axis=0)
    plt.imsave(args.output_dir / "Figure_S10_preview.png", preview, dpi=180)
    text_checks = []
    for letter in PANEL_INFO:
        svg = ET.parse(args.output_dir / f"Figure_S10{letter}.svg").getroot()
        texts = ["".join(n.itertext()) for n in svg.findall('.//{http://www.w3.org/2000/svg}text')]
        assert not any(any(word in text for word in ("AUC", "Joint RGB", "Photography", "Encoded", "Unencoded")) for text in texts)
        text_checks.append({"Panel": letter, "TextNodes": texts, "NoLegendOrAUCText": True})
    validation = {
        "Renderer": "render_s10_reference.py", "SourceDir": str(args.source_dir),
        "FigureSizeInches": FIGSIZE, "PNGResolutionDPI": 600,
        "PNGSizePixels": [2280, 2190], "Font": font,
        "ROCAxesPosition": ROC_POSITION,
        "PhysicalAxesWidthInches": FIGSIZE[0] * ROC_POSITION[2],
        "PhysicalAxesHeightInches": FIGSIZE[1] * ROC_POSITION[3],
        "AxesTicks": [0, 0.5, 1], "MajorGridOnly": True,
        "LegendDrawn": False, "AUCAnnotationsDrawn": False,
        "PanelLetters": args.panel_letters, "DashPatternPt": DASH_PATTERN,
        "RegistryChecks": registry_checks, "Checks": checks,
        "VIS850ReferenceChecks": reference_checks,
        "PanelCJointCurveComparison": joint_check,
        "PhotographyIdenticalAcrossPanels": True,
        "SVGTextChecks": text_checks,
        "SourcePolicy": "Saved FPR/TPR in PointOrder; no refitting, smoothing, flipping or bootstrapping.",
        "Status": "pass",
    }
    (args.output_dir / "render_validation.json").write_text(json.dumps(validation, indent=2) + "\n")
    plt.close("all")
    print(json.dumps({"Status": "pass", "PlottedSeries": len(checks),
                      "Panels": list(PANEL_INFO), "PanelCJointCurveComparison": joint_check}, indent=2))


if __name__ == "__main__":
    main()
