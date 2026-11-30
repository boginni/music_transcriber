"""Score -> engraved PNG pages (verovio + cairosvg), plus the data the app
needs to follow playback on them (where each note is drawn, and when)."""

import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path

import cairosvg
import verovio

from .engines import Timing

_SVG = "{http://www.w3.org/2000/svg}"
_XLINK_HREF = "{http://www.w3.org/1999/xlink}href"
_TRANSLATE = re.compile(r"translate\((-?[\d.]+),\s*(-?[\d.]+)\)")
_PATH_Y = re.compile(r"M\s*-?[\d.]+\s+(-?[\d.]+)")


def _layout_positions(svg: str, page: int) -> dict[str, dict]:
    """Where every note/rest sits on a rendered page, as fractions of the page
    (so they map onto the PNG at any size), plus its system's vertical extent
    for drawing the playback cursor."""
    root = ET.fromstring(svg)
    inner = root.find(f"{_SVG}svg")
    _, _, vb_w, vb_h = (float(v) for v in inner.get("viewBox").split())
    margin = inner.find(f"{_SVG}g")
    mx, my = (float(v) for v in _TRANSLATE.search(margin.get("transform")).groups())

    out: dict[str, dict] = {}
    for system in root.iter(f"{_SVG}g"):
        if system.get("class") != "system":
            continue
        staff_ys = sorted(
            float(m.group(1))
            for staff in system.iter(f"{_SVG}g")
            if staff.get("class") == "staff"
            for path in staff.findall(f"{_SVG}path")
            if (m := _PATH_Y.match(path.get("d", "")))
        )
        if not staff_ys:
            continue
        # Distance between two lines of one staff = the notehead height.
        gaps = [b - a for a, b in zip(staff_ys, staff_ys[1:]) if b - a > 1]
        spacing = min(gaps) if gaps else 180.0
        top, bottom = staff_ys[0] - spacing, staff_ys[-1] + spacing
        for el in system.iter(f"{_SVG}g"):
            cls = el.get("class")
            if cls not in ("note", "rest"):
                continue
            use = next(el.iter(f"{_SVG}use"), None)  # notehead / rest glyph
            if use is None or not (m := _TRANSLATE.search(use.get("transform", ""))):
                continue
            x, y = float(m.group(1)), float(m.group(2))
            out[el.get("id")] = {
                "page": page,
                "x": (x + mx) / vb_w,
                "y": (y + my) / vb_h,
                "w": 1.3 * spacing / vb_w,
                "h": spacing / vb_h,
                "top": (top + my) / vb_h,
                "bottom": (bottom + my) / vb_h,
                "pad": 0.4 * spacing / vb_w,
            }
    return out


def _follow_data(timemap: list[dict], layout: dict[str, dict], timing: Timing) -> dict:
    """Timing for the app to highlight sounding notes and move a cursor.

    notes:  [page, x, y, w, h, start_s, end_s]  (x/y = notehead top-left, 0..1)
    cursor: [time_s, page, x, top, bottom]      (one per rhythmic event)
    """
    sec_per_quarter = 60.0 / timing.bpm
    starts: dict[str, float] = {}
    notes, cursor = [], []
    r = lambda v: round(v, 4)  # noqa: E731
    for ev in timemap:
        # Back from score time to recording time (see Timing.lead).
        t = ev["qstamp"] * sec_per_quarter - timing.lead
        onsets = [i for i in ev.get("on", []) + ev.get("restsOn", []) if i in layout]
        if onsets:
            first = min((layout[i] for i in onsets), key=lambda p: (p["page"], p["x"]))
            cursor.append(
                [r(t), first["page"], r(first["x"] - first["pad"]), r(first["top"]), r(first["bottom"])]
            )
        for i in ev.get("on", []):
            starts[i] = t
        for i in ev.get("off", []):
            if i in starts and i in layout:
                p = layout[i]
                notes.append(
                    [p["page"], r(p["x"]), r(p["y"] - p["h"] / 2), r(p["w"]), r(p["h"]), r(starts.pop(i)), r(t)]
                )
    return {"notes": notes, "cursor": cursor}


def render_pages(
    musicxml_path: Path, out_dir: Path, timing: Timing
) -> tuple[list[str], dict]:
    """MusicXML -> page_N.png files, plus where/when every note is on them."""
    # Requests run in a worker thread, where verovio can't locate its bundled
    # fonts on its own, so point it at them explicitly.
    tk = verovio.toolkit(False)
    tk.setResourcePath(str(Path(verovio.__file__).parent / "data"))
    tk.setOptions(
        {
            "pageWidth": 2100,
            "pageHeight": 2970,
            "scale": 40,
            "adjustPageHeight": False,
            "breaks": "auto",
            "spacingSystem": 6,
            "spacingStaff": 8,
            "spacingLinear": 0.15,
            "spacingNonLinear": 0.5,
        }
    )
    if not tk.loadFile(str(musicxml_path)):
        raise RuntimeError("verovio could not load the MusicXML")
    for old in out_dir.glob("page_*.png"):
        old.unlink()
    names = []
    layout: dict[str, dict] = {}
    for page in range(1, tk.getPageCount() + 1):
        svg = tk.renderToSVG(page)
        layout.update(_layout_positions(svg, page - 1))
        name = f"page_{page}.png"
        cairosvg.svg2png(
            bytestring=svg.encode(),
            write_to=str(out_dir / name),
            background_color="white",
            output_width=1240,
        )
        names.append(name)

    timemap = tk.renderToTimemap({"includeRests": True})
    if isinstance(timemap, str):
        timemap = json.loads(timemap)
    return names, _follow_data(timemap, layout, timing)
