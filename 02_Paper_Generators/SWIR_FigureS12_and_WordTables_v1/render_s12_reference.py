#!/usr/bin/env python3
"""Render S12 reference panels from a separately supplied saved diagnostic bundle.

This optional Python renderer does not execute MATLAB. It provides independent
PNG/PDF/SVG reference outputs matching the requested earlier S12 style. The
MATLAB exporter supplied alongside it is the primary pipeline-facing code.

Usage:
    python render_s12_reference.py --source-dir /path/to/s12 --output-dir Figure_S12_reference

Dependencies: numpy, matplotlib. The source directory must include source_manifest.json and its files.
No regression or hypothesis test is refitted or rerun by this renderer.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
from pathlib import Path
from statistics import NormalDist

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
from matplotlib.ticker import MultipleLocator
import numpy as np


HERE = Path(__file__).resolve().parent
DEFAULT_SOURCE = HERE / "source_data" / "s12"
PURPLE = np.array([120, 57, 149]) / 255
REFERENCE_GRAY = np.array([117, 128, 140]) / 255
GRID_GRAY = np.array([231, 234, 238]) / 255
TITLES = ["SWIR − photo gain", "SWIR–ITA residuals", "Residuals vs fitted"]
XLABELS = ["Normal quantile", "Normal quantile", "Fitted SWIR ΔE"]
YLABELS = ["Paired difference (ΔE)", "SWIR residual (ΔE)", "SWIR residual (ΔE)"]
COMBINED_POSITIONS = [
    [.079, .225, .235, .58],
    [.415, .225, .235, .58],
    [.750, .225, .235, .58],
]


def read_rows(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as stream:
        return list(csv.DictReader(stream))


def numbers(rows: list[dict[str, str]], column: str) -> np.ndarray:
    return np.array([float(row[column]) for row in rows])


def load_sources(source: Path) -> tuple[list[dict[str, str]], dict]:
    manifest = json.loads((source / "source_manifest.json").read_text())
    for item in manifest["Files"]:
        path = source / item["Path"]
        actual = hashlib.sha256(path.read_bytes()).hexdigest()
        if actual != item["SHA256"]:
            raise ValueError(f"Source hash mismatch: {path.name}")
    rows = read_rows(source / "S12_current_reader01_diagnostics.csv")
    rows.sort(key=lambda row: row["Subject"])
    expected = [f"subj_{i:02d}" for i in range(7, 31)]
    if [row["Subject"] for row in rows] != expected:
        raise ValueError("Expected exactly subjects 07–30, one diagnostic row each.")
    if any(row["ReaderID"] != "reader01" for row in rows):
        raise ValueError("S12 requires Reader 1.")
    if any(row["SourceRunID"] != manifest["DatasetRunID"] for row in rows):
        raise ValueError("Mixed source run IDs.")
    human = [row for row in read_rows(source / "human_gain_reference.csv")
             if row["ReaderID"] == "reader01"]
    human.sort(key=lambda row: row["Subject"])
    regression = [row for row in read_rows(source / "human_ita_regression_selected.csv")
                  if row["ReaderID"] == "reader01" and
                  row["ConditionName"] == "Encoded_SWIR_historicalStretch" and
                  row["Metric"] == "DeltaE_CIE76"]
    if len(human) != 24 or len(regression) != 1:
        raise ValueError("Current-run source selection is incomplete or ambiguous.")
    if [row["Subject"] for row in human] != expected:
        raise ValueError("Human source subject identities differ.")
    fit = float(regression[0]["Intercept"]) + float(regression[0]["SlopePer10ITA"]) * numbers(rows, "ITA") / 10
    tests = [
        (numbers(rows, "SWIRDeltaE"), numbers(human, "SWIRDeltaE")),
        (numbers(rows, "PhotoDeltaE"), numbers(human, "PhotoDeltaE")),
        (numbers(rows, "ITA"), numbers(human, "ITA")),
        (numbers(rows, "Gain"), numbers(rows, "SWIRDeltaE") - numbers(rows, "PhotoDeltaE")),
        (numbers(rows, "Fitted"), fit),
        (numbers(rows, "Residual"), numbers(rows, "SWIRDeltaE") - fit),
    ]
    for actual, expected_values in tests:
        if not np.all(np.isfinite(actual)) or not np.allclose(actual, expected_values, atol=1e-10, rtol=1e-10):
            raise ValueError("Saved diagnostic values disagree with current human sources.")
    return rows, manifest


def padded_limits(values: np.ndarray, fraction: float) -> tuple[float, float]:
    low, high = float(np.min(values)), float(np.max(values))
    pad = fraction * (high - low)
    if pad == 0:
        pad = fraction * max(1, abs(low))
    return low - pad, high + pad


def choose_font() -> str:
    for name in ("Arial", "Liberation Sans", "DejaVu Sans"):
        try:
            font_manager.findfont(name, fallback_to_default=False)
            return name
        except ValueError:
            continue
    return "sans-serif"


def coordinates(rows: list[dict[str, str]]) -> tuple[list[np.ndarray], list[np.ndarray], list[np.ndarray]]:
    n = len(rows)
    z = np.array([NormalDist().inv_cdf((i + .5) / n) for i in range(n)])
    gain = np.sort(numbers(rows, "Gain"))
    residual = np.sort(numbers(rows, "Residual"))
    x = [z, z, numbers(rows, "Fitted")]
    y = [gain, residual, numbers(rows, "Residual")]
    ref = [gain.mean() + gain.std(ddof=1) * z,
           residual.mean() + residual.std(ddof=1) * z,
           np.zeros(n)]
    return x, y, ref


def draw_panel(ax, panel: int, x: np.ndarray, y: np.ndarray, reference: np.ndarray) -> None:
    # Put grids and reference guides behind the observations.
    ax.set_axisbelow(True)
    ax.yaxis.grid(True, color=GRID_GRAY, alpha=1, linewidth=.8)
    ax.xaxis.grid(False)
    for name in ("top", "right"):
        ax.spines[name].set_visible(False)
    for name in ("bottom", "left"):
        ax.spines[name].set_linewidth(1.2)
    ax.tick_params(direction="out", width=1.2, length=3, labelsize=13)
    if panel < 2:
        ax.plot(x, reference, ":", color=REFERENCE_GRAY, linewidth=1.6, zorder=1)
        ax.set_xlim(-2.25, 2.25)
        ax.set_xticks(np.arange(-2, 3))
    else:
        bounds = padded_limits(x, .05)
        ax.plot(bounds, [0, 0], ":", color=REFERENCE_GRAY, linewidth=1.6, zorder=1)
        ax.set_xlim(bounds)
    ax.scatter(x, y, s=35, c=[PURPLE], edgecolors="white", linewidths=.5, zorder=3)
    ax.set_ylim(padded_limits(np.r_[y, reference], .055))
    ax.yaxis.set_major_locator(MultipleLocator(10))
    ax.set_xlabel(XLABELS[panel], fontsize=14)
    ax.set_ylabel(YLABELS[panel], fontsize=14)
    ax.set_title(TITLES[panel], fontsize=16, fontweight="bold", pad=6)
    ax.text(-.22, 1.14, chr(ord("A") + panel), transform=ax.transAxes,
            fontsize=19, fontweight="bold", clip_on=False)


def save_figure(fig, stem: Path, dpi: int) -> list[str]:
    files = []
    for extension in ("png", "pdf", "svg"):
        path = stem.with_suffix("." + extension)
        fig.savefig(path, dpi=dpi, facecolor="white", bbox_inches="tight", pad_inches=.04)
        files.append(str(path))
    plt.close(fig)
    return files


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--output-dir", type=Path, default=HERE / "Figure_S12_reference")
    parser.add_argument("--dpi", type=int, default=600)
    args = parser.parse_args()
    if args.dpi < 300:
        raise ValueError("Use at least 300 dpi; 600 is the manuscript default.")
    args.output_dir.mkdir(parents=True, exist_ok=True)
    rows, manifest = load_sources(args.source_dir)
    font = choose_font()
    plt.rcParams.update({"font.family": font, "pdf.fonttype": 42, "ps.fonttype": 42,
                         "svg.fonttype": "none", "axes.unicode_minus": True,
                         "axes.edgecolor": "#303030", "axes.labelcolor": "#202020",
                         "xtick.color": "#202020", "ytick.color": "#202020"})
    x, y, ref = coordinates(rows)
    figure = plt.figure(figsize=(12, 4.13), facecolor="white")
    for panel, position in enumerate(COMBINED_POSITIONS):
        draw_panel(figure.add_axes(position), panel, x[panel], y[panel], ref[panel])
    files = save_figure(figure, args.output_dir / "Figure_S12_Combined", args.dpi)
    for panel in range(3):
        figure = plt.figure(figsize=(4, 4.13), facecolor="white")
        draw_panel(figure.add_axes([.24, .225, .705, .58]), panel, x[panel], y[panel], ref[panel])
        files.extend(save_figure(figure, args.output_dir / f"Figure_S12{chr(ord('A') + panel)}", args.dpi))
    report = {"Renderer": "Independent Python/matplotlib reference; not MATLAB execution",
              "SourceRunID": manifest["DatasetRunID"], "ReaderID": "reader01", "N": len(rows),
              "Font": font, "PNGResolutionDPI": args.dpi,
              "RegressionRefitted": False, "QQReference": "Sample mean + sample SD × normal quantile",
              "GridBehindData": True, "Files": [Path(path).name for path in files]}
    (args.output_dir / "render_report.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
