#!/usr/bin/env python3
"""Render corrected human Figure S11 panels and templates with reserved model rows.

Reads already computed plot tables. No inference, model values, confidence
intervals, normalization or image processing are recomputed by this renderer.
Panel D uses participant-specific glyphs and ranges only: no line or ribbon
joins different participants. Positions are ordinal, sorted by measured ITA.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from PIL import Image, ImageOps

READERS = ["reader01", "reader02", "reader03", "reader04"]
LABELS = ["Reader 1", "Reader 2", "Reader 3", "Reader 4"]
MODEL_LABELS = ["SAM 2.1 (unencoded)", "SAM 2.1 (encoded)",
                "MedSAM (unencoded)", "MedSAM (encoded)"]
HUMAN = "#7E2F8E"
WHEAL = "#008373"
BACKGROUND = "#B56F16"
READER_COLORS = ["#2A7FB0", "#B56F16", "#16836B", "#A75B8F"]
READER_MARKERS = ["o", "^", "s", "+"]
READER_OFFSETS = [-.24, -.08, .08, .24]
RANGE_COLOR = "#909090"
HUMAN_FILL = "#F3F0F8"
MODEL_FILL = "#EEF4F8"
ROW_PITCH_IN = .36
FOREST_PLOT_WIDTH_IN = 2.312
FOREST_BOTTOM_MARGIN_IN = .56
FOREST_TOP_MARGIN_IN = .26

plt.rcParams.update({
    "font.family": "DejaVu Sans", "font.size": 11,
    "axes.labelsize": 11.5, "axes.labelweight": "bold",
    "axes.linewidth": 1.15, "xtick.labelsize": 10.5,
    "ytick.labelsize": 11, "xtick.major.size": 4,
    "ytick.major.size": 0, "xtick.major.width": 1,
    "pdf.fonttype": 42, "ps.fonttype": 42, "svg.fonttype": "none",
    "savefig.facecolor": "white", "figure.facecolor": "white",
    "axes.unicode_minus": True,
})


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require_data(source: Path):
    q = pd.read_csv(source / "Figure_S11_summary.csv")
    d = pd.read_csv(source / "Figure_S11_participant_gain.csv")
    order = pd.read_csv(source / "participant_order.csv")
    assert set(q.Method) == set(READERS) and len(q) == 4
    q = q.set_index("Method").loc[READERS].reset_index()
    assert (q.Kind == "Human").all() and (q.N == 24).all()
    for mid, lo, hi in [("Gain", "GainLo", "GainHi"),
                        ("Slope", "SlopeLo", "SlopeHi")]:
        v = q[[lo, mid, hi]].to_numpy()
        assert np.isfinite(v).all()
        assert (v[:, 0] <= v[:, 1]).all() and (v[:, 1] <= v[:, 2]).all()
    for mid in ["DiceWheal", "DiceBackground"]:
        v = q.loc[1:, [mid + "Lo", mid, mid + "Hi"]].to_numpy()
        assert np.isfinite(v).all(), "Corrected Dice summary is required."
        assert (v >= 0).all() and (v <= 1).all()
        assert (v[:, 0] <= v[:, 1]).all() and (v[:, 1] <= v[:, 2]).all()
    assert len(d) == 96 and d[["Subject", "Method"]].duplicated().sum() == 0
    assert set(d.Method) == set(READERS)
    assert set(d.Subject) == {f"subj_{i:02d}" for i in range(7, 31)}
    assert np.isfinite(d[["ITA", "Gain", "HumanMin", "HumanMax"]]).all().all()
    assert np.allclose(d.Gain, d.SWIRDeltaE - d.PhotoDeltaE, atol=1e-10, rtol=0)
    order = order.sort_values("ParticipantOrder").reset_index(drop=True)
    assert order.ParticipantOrder.tolist() == list(range(1, 25))
    assert order.ITA.is_monotonic_increasing
    assert (order.ITA < 10).sum() == (order.ITA >= 10).sum() == 12
    pivot = d.pivot(index="Subject", columns="Method", values="Gain").loc[order.Subject, READERS]
    low = pivot.min(axis=1).to_numpy()
    high = pivot.max(axis=1).to_numpy()
    ref = d[d.Method == "reader01"].set_index("Subject").loc[order.Subject]
    assert np.allclose(low, ref.HumanMin, atol=1e-10, rtol=0)
    assert np.allclose(high, ref.HumanMax, atol=1e-10, rtol=0)
    return q, d, order, pivot, low, high


def style_axes(ax):
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.spines["left"].set_color("#333333")
    ax.spines["bottom"].set_color("#333333")
    ax.tick_params(axis="both", colors="#222222")
    ax.set_axisbelow(True)


def save_panel(fig, ax, stem: Path, registry: list, panel: str,
               pending: bool, plotted_count: int, relative_root: Path):
    stem.parent.mkdir(parents=True, exist_ok=True)
    xlabel_bounds = None
    if panel in "ABC":
        fig.canvas.draw()
        xlabel_bounds = ax.xaxis.label.get_window_extent(fig.canvas.get_renderer()).transformed(fig.dpi_scale_trans.inverted())
        assert xlabel_bounds.x0 >= 0 and xlabel_bounds.x1 <= fig.get_size_inches()[0]
        assert xlabel_bounds.y0 >= .01, "The x-axis label must remain fully inside the figure."
    for fmt in ["png", "pdf", "svg"]:
        fig.savefig(stem.with_suffix("." + fmt), dpi=600, bbox_inches=None,
                    metadata={"Creator": "SWIR Figure S11 reproducible panel renderer"}
                    if fmt in ["pdf", "svg"] else None)
    with Image.open(stem.with_suffix(".png")) as im:
        size = list(im.size)
        dpi = list(im.info.get("dpi", ()))
    fig_width, fig_height = fig.get_size_inches()
    ax_left, ax_bottom, ax_width, ax_height = ax.get_position().bounds
    row_pitch = ax_height * fig_height / abs(np.diff(ax.get_ylim())[0]) if panel in "ABC" else None
    if panel in "ABC":
        assert np.isclose(row_pitch, ROW_PITCH_IN, atol=1e-12)
        assert np.isclose(ax_width * fig_width, FOREST_PLOT_WIDTH_IN, atol=1e-12)
    registry.append({
        "Panel": panel, "PendingSAMLayout": pending,
        "FilenameStem": stem.relative_to(relative_root).as_posix(),
        "PNGSizePixels": size, "DPI": dpi,
        "FigureInches": fig.get_size_inches().tolist(),
        "AxesPositionNormalized": list(ax.get_position().bounds),
        "AxesPositionInches": [ax_left * fig_width, ax_bottom * fig_height,
                               ax_width * fig_width, ax_height * fig_height],
        "RowPitchInches": row_pitch,
        "XLabelBoundsInches": list(xlabel_bounds.bounds) if xlabel_bounds is not None else None,
        "PhysicalRowPitchMatchesMainAndPending": bool(np.isclose(row_pitch, ROW_PITCH_IN)) if row_pitch is not None else None,
        "XLimits": list(ax.get_xlim()), "YLimits": list(ax.get_ylim()),
        "XTickValues": list(ax.get_xticks()), "YTickValues": list(ax.get_yticks()),
        "PlottedHumanEstimates": plotted_count, "PlottedModelEstimates": 0,
        "Legends": len(fig.legends) + int(ax.get_legend() is not None),
        "SHA256": {fmt: sha(stem.with_suffix("." + fmt)) for fmt in ["png", "pdf", "svg"]},
    })
    plt.close(fig)


def draw_forest(panel: str, q: pd.DataFrame, out: Path, pending: bool,
                registry: list, points: list):
    if pending:
        fig_width, plot_height = 4.4, 9.2 * ROW_PITCH_IN
        fig_height = FOREST_BOTTOM_MARGIN_IN + plot_height + FOREST_TOP_MARGIN_IN
        fig = plt.figure(figsize=(fig_width, fig_height))
        ax = fig.add_axes([1.952 / fig_width, FOREST_BOTTOM_MARGIN_IN / fig_height,
                           FOREST_PLOT_WIDTH_IN / fig_width, plot_height / fig_height])
        ax.set_ylim(9.6, .4)
        ax.set_yticks([1, 2, 3, 4, 6, 7, 8, 9], LABELS + MODEL_LABELS)
        ax.axhspan(.5, 4.5, facecolor=HUMAN_FILL, edgecolor="none", zorder=0)
        ax.axhspan(5.5, 9.5, facecolor=MODEL_FILL, edgecolor="none", zorder=0)
        ax.text(.5, 7.5, "Model rows\nreserved", ha="center", va="center",
                transform=ax.get_yaxis_transform(), color="#536675", fontsize=11,
                fontstyle="italic", bbox={"facecolor": MODEL_FILL, "edgecolor": "none", "pad": 3})
        stem = out / "SAM_pending_templates" / f"Figure_S11{panel}_SAM_pending"
        letter_pos = (.025, .99)
    else:
        fig_width, plot_height = 3.4, 4 * ROW_PITCH_IN
        fig_height = FOREST_BOTTOM_MARGIN_IN + plot_height + FOREST_TOP_MARGIN_IN
        fig = plt.figure(figsize=(fig_width, fig_height))
        ax = fig.add_axes([.952 / fig_width, FOREST_BOTTOM_MARGIN_IN / fig_height,
                           FOREST_PLOT_WIDTH_IN / fig_width, plot_height / fig_height])
        ax.set_ylim(4.5, .5)
        ax.set_yticks([1, 2, 3, 4], LABELS)
        ax.axhspan(.5, 4.5, facecolor=HUMAN_FILL, edgecolor="none", zorder=0)
        stem = out / f"Figure_S11{panel}"
        letter_pos = (.025, .99)
    style_axes(ax)
    ax.grid(axis="x", color="#E2E2E5", linewidth=.7)
    fig.text(*letter_pos, panel, ha="left", va="top", weight="bold", fontsize=17)
    if panel == "A":
        ax.set_xlim(0, 50)
        ax.set_xticks(np.arange(0, 51, 10))
        ax.set_xlabel("SWIR − photography ΔE", labelpad=9)
        fields = [("Gain", "GainLo", "GainHi", HUMAN, "o", 0., "Mean paired gain", "Bootstrap 95% CI")]
    elif panel == "B":
        ax.set_xlim(-3, 3)
        ax.set_xticks([-2, 0, 2])
        ax.set_xlabel("SWIR ΔE per 10° ITA", labelpad=9)
        ax.axvline(0, color="#777777", linestyle=(0, (3, 3)), linewidth=.9, zorder=1)
        fields = [("Slope", "SlopeLo", "SlopeHi", HUMAN, "o", 0., "SWIR slope per 10 degrees ITA", "HC3 95% CI")]
    else:
        ax.set_xlim(0, 1)
        ax.set_xticks([0, .25, .5, .75, 1], ["0", "0.25", "0.5", "0.75", "1"])
        ax.set_xlabel("Dice vs Reader 1", labelpad=9)
        ax.text(.52, 1, "Reference mask", fontsize=10, color="#555555",
                ha="center", va="center")
        fields = [("DiceWheal", "DiceWhealLo", "DiceWhealHi", WHEAL, "o", -.20, "Wheal median Dice", "Interquartile range"),
                  ("DiceBackground", "DiceBackgroundLo", "DiceBackgroundHi", BACKGROUND, "D", .20, "Background median Dice", "Interquartile range")]
    n = 0
    for idx, row in q.iterrows():
        if panel == "C" and row.Method == "reader01":
            continue
        for mid, lo, hi, color, marker, yoff, metric, interval in fields:
            m, l, h = float(row[mid]), float(row[lo]), float(row[hi])
            y = idx + 1 + yoff
            ax.errorbar(m, y, xerr=np.array([[m-l], [h-m]]), fmt=marker,
                        linestyle="none", color=color, mfc=color, mec=color,
                        markersize=7.2, elinewidth=1.6, capsize=3.5, capthick=1.5,
                        zorder=3)
            n += 1
            points.append({"Panel": panel, "PendingSAMLayout": pending,
                           "ReaderID": row.Method, "Subject": "", "Metric": metric,
                           "Estimate": m, "Lower": l, "Upper": h, "IntervalType": interval,
                           "X": m, "Y": y, "Marker": marker, "Color": color})
    save_panel(fig, ax, stem, registry, panel, pending, n, out.parent)


def draw_d(d: pd.DataFrame, order: pd.DataFrame, pivot: pd.DataFrame,
           low: np.ndarray, high: np.ndarray, out: Path, registry: list, points: list):
    fig = plt.figure(figsize=(9.5, 3.2))
    ax = fig.add_axes([.08, .27, .90, .64])
    style_axes(ax)
    x = np.arange(1, 25)
    ax.set_xlim(.4, 24.6)
    ax.set_ylim(-5, 90)
    ax.set_yticks([0, 20, 40, 60, 80])
    labels = [f"{ita:+.1f}°".replace("-", "−") for ita in order.ITA]
    ax.set_xticks(x, labels, rotation=55, ha="right", rotation_mode="anchor")
    ax.tick_params(axis="x", labelsize=9.8, pad=4)
    ax.grid(axis="y", color="#E3E3E3", linewidth=.7)
    ax.axhline(0, color="#858585", linewidth=.9, linestyle=(0, (4, 4)), zorder=1)
    ax.axvline(12.5, color="#D6D6D6", linewidth=1, linestyle=(0, (4, 4)), zorder=1)
    # One separate range per participant: there are no inter-participant lines.
    ax.vlines(x, low, high, color=RANGE_COLOR, linewidth=1.45, zorder=2)
    ax.hlines(low, x-.055, x+.055, color=RANGE_COLOR, linewidth=1.05, zorder=2)
    ax.hlines(high, x-.055, x+.055, color=RANGE_COLOR, linewidth=1.05, zorder=2)
    for r, (reader, color, marker, offset) in enumerate(zip(READERS, READER_COLORS, READER_MARKERS, READER_OFFSETS)):
        y = pivot[reader].to_numpy()
        ax.plot(x+offset, y, linestyle="none", marker=marker, color=color,
                markerfacecolor=color, markeredgecolor=color,
                markeredgewidth=1.6 if marker == "+" else .7,
                markersize=7.6 if marker == "+" else 6.1, zorder=4)
        for j, subject in enumerate(order.Subject):
            points.append({"Panel": "D", "PendingSAMLayout": False,
                           "ReaderID": reader, "Subject": subject,
                           "Metric": "Within-participant SWIR minus photography DeltaE",
                           "Estimate": float(y[j]), "Lower": float(low[j]),
                           "Upper": float(high[j]), "IntervalType": "Four-human min-max range",
                           "X": float(x[j]+offset), "Y": float(y[j]),
                           "Marker": marker, "Color": color})
    ax.text(.25, 1.035, "Darker cohort (ITA < 10°)", transform=ax.transAxes,
            ha="center", va="bottom", fontsize=11.8)
    ax.text(.75, 1.035, "Lighter cohort (ITA ≥ 10°)", transform=ax.transAxes,
            ha="center", va="bottom", fontsize=11.8)
    ax.set_ylabel("SWIR − photography ΔE", labelpad=6)
    ax.set_xlabel("Participants ordered by individual typology angle (ITA)", labelpad=5)
    fig.text(.015, .99, "D", ha="left", va="top", weight="bold", fontsize=17)
    # Exact artist-level guarantee: only no-line markers can span participant x values.
    assert all(line.get_linestyle() == "None" for line in ax.lines if len(line.get_xdata()) == 24)
    save_panel(fig, ax, out / "Figure_S11D", registry, "D", False, 96, out.parent)


def preview(out: Path):
    # A compact layout for review only; the numbered files are the deliverables.
    top = [Image.open(out / f"Figure_S11{p}.png").convert("RGB") for p in "ABC"]
    widths = [460, 460, 460]
    resized = [im.resize((w, round(im.height*w/im.width)), Image.Resampling.LANCZOS)
               for im, w in zip(top, widths)]
    gap = 14
    canvas_w = sum(im.width for im in resized) + 2*gap
    top_h = max(im.height for im in resized)
    dim = Image.open(out / "Figure_S11D.png").convert("RGB")
    dim = dim.resize((canvas_w, round(dim.height*canvas_w/dim.width)), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (canvas_w, top_h + gap + dim.height), "white")
    x = 0
    for im in resized:
        canvas.paste(im, (x, 0)); x += im.width + gap
    canvas.paste(dim, (0, top_h + gap))
    canvas.save(out / "Figure_S11_human_preview.png")
    ptop = [Image.open(out / "SAM_pending_templates" / f"Figure_S11{p}_SAM_pending.png").convert("RGB") for p in "ABC"]
    ptop = [im.resize((480, round(im.height*480/im.width)), Image.Resampling.LANCZOS) for im in ptop]
    pc = Image.new("RGB", (3*480+2*gap, max(im.height for im in ptop)), "white")
    for i, im in enumerate(ptop): pc.paste(im, (i*(480+gap), 0))
    pc.save(out / "SAM_pending_templates" / "Figure_S11_pending_preview.png")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    script_root = Path(__file__).resolve().parent
    source_default = script_root / "source_data"
    if not (source_default / "Figure_S11_summary.csv").is_file():
        source_default = script_root.parent / "source_data"
    parser.add_argument("--source", type=Path, default=source_default)
    parser.add_argument("--output", type=Path, default=Path(__file__).resolve().parent / "panels")
    a = parser.parse_args()
    q, d, order, pivot, low, high = require_data(a.source)
    a.output.mkdir(parents=True, exist_ok=True)
    registry, points = [], []
    for panel in "ABC":
        draw_forest(panel, q, a.output, False, registry, points)
        draw_forest(panel, q, a.output, True, registry, points)
    draw_d(d, order, pivot, low, high, a.output, registry, points)
    preview(a.output)
    metaout = a.output.parent / "source_data"
    metaout.mkdir(exist_ok=True)
    pd.DataFrame(points).to_csv(metaout / "plotted_points.csv", index=False)
    legend = []
    for reader, label, color, marker, offset in zip(READERS, LABELS, READER_COLORS, READER_MARKERS, READER_OFFSETS):
        legend.append({"Panel": "D", "Item": label, "ReaderID": reader,
                       "ColorHex": color, "Marker": marker, "LineStyle": "none",
                       "HorizontalOffset": offset, "Meaning": "One participant's paired DeltaE gain"})
    legend += [{"Panel": "D", "Item": "Reader range", "ReaderID": "", "ColorHex": RANGE_COLOR,
                "Marker": "vertical line", "LineStyle": "within participant only", "HorizontalOffset": 0,
                "Meaning": "Minimum to maximum of the four human-reader gains; not a confidence interval"},
               {"Panel": "C", "Item": "Wheal", "ReaderID": "", "ColorHex": WHEAL,
                "Marker": "o", "LineStyle": "horizontal IQR", "HorizontalOffset": 0,
                "Meaning": "Median Dice with interquartile range"},
               {"Panel": "C", "Item": "Background", "ReaderID": "", "ColorHex": BACKGROUND,
                "Marker": "D", "LineStyle": "horizontal IQR", "HorizontalOffset": 0,
                "Meaning": "Median Dice with interquartile range"}]
    pd.DataFrame(legend).to_csv(metaout / "legend_key.csv", index=False)
    validation = {
        "HumanSourceRunIDs": sorted(q.SourceRunID.unique().tolist()),
        "TargetFreshRunID": "pure_v1_20261206_040628_b716861c",
        "SourceProvenance": "Human-reader tables supplied via --source; source run IDs and file hashes recorded here.",
        "SourceSHA256": {n: sha(a.source/n) for n in ["Figure_S11_summary.csv", "Figure_S11_participant_gain.csv", "participant_order.csv"]},
        "MainPanels": 4, "DraftPendingSAMLayouts": 3,
        "HumanSubjectsPerReader": 24, "HumanReaders": 4, "ModelResultsPlotted": 0,
        "PanelAInterval": "Stored pointwise participant-bootstrap 95% confidence interval",
        "PanelBInterval": "Stored HC3 t-based 95% confidence interval; slope per 10 degrees ITA",
        "PanelCInterval": "Interquartile range around median Dice; not a confidence interval",
        "PanelDRange": "Four human-reader minimum and maximum at each participant; not a confidence interval",
        "PanelDBetweenParticipantLines": 0, "PanelDBetweenParticipantRibbons": 0,
        "ForestRowPitchInches": ROW_PITCH_IN,
        "ForestPlotWidthInches": FOREST_PLOT_WIDTH_IN,
        "ForestMarginsInches": {"Bottom": FOREST_BOTTOM_MARGIN_IN, "Top": FOREST_TOP_MARGIN_IN},
        "ForestFontAndMarkerSizesUnchanged": True,
        "PanelCRegionYOffsetRows": .20,
        "PanelCRegionSeparationInches": .40 * ROW_PITCH_IN,
        "PanelDHorizontalPositions": "Equally spaced participant ranks sorted by actual ITA; ticks show actual ITA values",
        "DarkerSubjects": 12, "LighterSubjects": 12,
        "Plots": registry,
        "MATLABExecuted": False,
        "VisualReview": "Requires inspection of the exported panels.",
    }
    (metaout/"render_validation.json").write_text(json.dumps(validation, indent=2, default=lambda v: v.item())+"\n")
    print(f"Rendered 4 human panels and 3 templates with reserved model rows to {a.output}")


if __name__ == "__main__":
    main()
