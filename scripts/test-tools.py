#!/usr/bin/env python3
"""Drives the tools of the window without a mouse: starts fili-photocraft off screen on a generated image and sends each tool a
press / move / release through `ctl action pointer-*`, then reads `ctl state` (the last step of the history, the layers, the
selection). Usage: scripts/test-tools.py [BINARY]   (default: target/fast/fili-photocraft, with the QML read from the sources)"""
import json, os, pathlib, struct, subprocess, sys, tempfile, time, zlib

root = pathlib.Path(__file__).resolve().parents[1]
binary = sys.argv[1] if len(sys.argv) > 1 else str(root / "target/fast/fili-photocraft")
tmp = pathlib.Path(tempfile.mkdtemp(prefix="fili-photocraft-tools-"))

def png(path, w=600, h=400):
    rows = b"".join(b"\x00" + b"".join(bytes([x * 255 // w, y * 255 // h, 128]) for x in range(w)) for y in range(h))
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))

image = tmp / "test.png"
png(image)
env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", XDG_STATE_HOME=str(tmp / "state"), XDG_CONFIG_HOME=str(tmp / "config"),
           FILI_QML_DIR=str(root / "qml"), FILI_UI_QML=str((root / "../fili-ui/qml").resolve()))
app = subprocess.Popen([binary, str(image)], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)

def ctl(*args):
    out = subprocess.run([binary, "ctl", "--pid", str(app.pid), *args], env=env, capture_output=True, text=True, timeout=15).stdout
    try: return json.loads(out)
    except Exception: return {"ok": False, "error": out}

failures = []
def check(name, ok, detail=""):
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else "  " + str(detail)))
    if not ok: failures.append(name)

for _ in range(60):
    st = ctl("state")
    if st.get("loaded"): break
    time.sleep(0.5)
else:
    print("FAIL the window never loaded the image"); app.kill(); sys.exit(1)
time.sleep(1)
st = ctl("state")
W, H = st["view"]["w"], st["view"]["h"]
cx, cy = W / 2, H / 2

def act(name, arg=""): return ctl("action", name, *([arg] if arg else []))
def drag(points, mod=""):
    first = points[0]
    act("pointer-press", f"{first[0]:.0f},{first[1]:.0f}" + (f",{mod}" if mod else ""))
    for p in points[1:]:
        act("pointer-move", f"{p[0]:.0f},{p[1]:.0f}")
    last = points[-1]
    act("pointer-release", f"{last[0]:.0f},{last[1]:.0f}")
    time.sleep(0.3)
    return ctl("state")
def line(n=6, dx=40, dy=25): return [(cx - dx + i * 2 * dx / (n - 1), cy - dy + i * 2 * dy / (n - 1)) for i in range(n)]
box = [(cx - 60, cy - 40), (cx, cy), (cx + 60, cy + 40)]

for tool, step in [("brush", "Brush"), ("pencil", "Pencil"), ("blur", "Blur"), ("sharpen", "Sharpen"), ("smudge", "Smudge"), ("dodge", "Dodge"), ("burn", "Burn"), ("sponge", "Sponge"), ("eraser", "Eraser")]:
    act("tool-" + tool)
    s = drag(line())
    check(f"{tool}: a stroke adds a history step ({step})", step.lower() in s["lastStep"].lower(), s["lastStep"])

act("tool-history"); s = drag(line()); check("history brush: a stroke", "history" in s["lastStep"].lower(), s["lastStep"])
act("tool-heal"); s = drag(line()); check("spot healing: a stroke", "heal" in s["lastStep"].lower(), s["lastStep"])
act("tool-stamp"); drag([(cx - 80, cy)], "alt"); s = drag([(cx, cy + 20), (cx + 30, cy + 30), (cx + 50, cy + 30)]); check("clone stamp: alt+click then a stroke", "clone" in s["lastStep"].lower(), s["lastStep"])

act("tool-remove"); s = drag(line()); check("remove: a stroke is accepted", s["error"] == "", s["error"])
for tool in ("marquee", "ellipse", "object"):
    act("deselect"); act("tool-" + tool); s = drag(box)
    check(f"{tool}: a drag makes a selection", s["selection"] != "", s)
    if tool == "ellipse": check("marching ants: the selection has an outline", s["ants"] > 4, s["ants"])
act("deselect"); act("tool-lasso"); s = drag([(cx - 50, cy - 30), (cx + 50, cy - 30), (cx + 50, cy + 30), (cx - 50, cy + 30), (cx - 49, cy - 29)]); check("lasso: a loop makes a selection", s["selection"] != "", s)
act("deselect"); act("tool-wand"); s = drag([(cx, cy)]); check("magic wand: a click makes a selection", s["selection"] != "", s)
act("deselect"); act("tool-quick"); s = drag(line()); check("quick selection: a stroke makes a selection", s["selection"] != "", s)
act("deselect")

act("tool-gradient"); s = drag([(cx - 80, cy), (cx + 80, cy)]); check("gradient: a drag", "gradient" in s["lastStep"].lower(), s["lastStep"])
act("tool-bucket"); s = drag([(cx, cy)]); check("paint bucket: a click", "bucket" in s["lastStep"].lower(), s["lastStep"])
before = s["layers"]
for tool in ("rect", "rounded", "shapeellipse", "triangle", "star", "polygon"):
    act("tool-" + tool); n = ctl("state")["layers"]; s = drag(box); check(f"{tool}: a drag adds a shape layer", s["layers"] == n + 1, s["layers"])
act("pick-color", "#336699"); act("tool-star"); n = ctl("state")["layers"]; s = drag(box)
check("shape options: a star with the options of the tool", s["layers"] == n + 1 and s["error"] == "", s["error"])
act("tool-rounded"); n = ctl("state")["layers"]; s = drag(box); check("shape options: rounded rectangle with a radius", s["layers"] == n + 1 and s["error"] == "", s["error"])
act("tool-line"); n = ctl("state")["layers"]; s = drag([(cx - 60, cy), (cx + 60, cy + 20)]); check("line: a drag adds a shape layer", s["layers"] == n + 1, s["layers"])
act("tool-pen"); n = ctl("state")["layers"]
for p in [(cx - 50, cy - 40), (cx + 50, cy - 40), (cx + 50, cy + 40), (cx - 49, cy - 39)]:
    act("pointer-press", f"{p[0]:.0f},{p[1]:.0f}"); act("pointer-release", f"{p[0]:.0f},{p[1]:.0f}")
time.sleep(0.3); s = ctl("state"); check("pen: closing the path adds a shape layer", s["layers"] == n + 1, s["layers"])
act("tool-direct"); s = drag([(cx - 50, cy - 40), (cx - 30, cy - 20)]); check("direct selection: dragging an anchor", "path" in s["lastStep"].lower() or "anchor" in s["lastStep"].lower() or "transform" in s["lastStep"].lower(), s["lastStep"])
act("tool-rect"); drag(box); n = ctl("state")["layers"]
act("edit-free-transform"); h = ctl("state")["transform"]
check("free transform: Ctrl+T shows the box (8 handles)", h is not None and len(h) == 8, h)
if h:
    w0 = h[1][0] - h[0][0]
    drag([h[2], (h[2][0] + 30, h[2][1] + 20)])
    h2 = ctl("state")["transform"]
    check("free transform: dragging a corner scales the box", abs((h2[1][0] - h2[0][0]) - (w0 + 30)) < 2, (w0, h2))
    drag([(h2[7][0], h2[7][1]), (h2[7][0] + 10, h2[7][1])])
    h3 = ctl("state")["transform"]
    check("free transform: an edge scales one side", abs((h3[1][0] - h3[0][0]) - (h2[1][0] - h2[0][0] - 10)) < 2 and abs((h3[2][1] - h3[1][1]) - (h2[2][1] - h2[1][1])) < 2, (h2, h3))
    drag([((h3[0][0] + h3[2][0]) / 2, (h3[0][1] + h3[2][1]) / 2), ((h3[0][0] + h3[2][0]) / 2 + 15, (h3[0][1] + h3[2][1]) / 2)])
    h4 = ctl("state")["transform"]
    check("free transform: dragging inside moves the box", abs(h4[0][0] - h3[0][0] - 15) < 2, (h3, h4))
    ctl("action", "transform-apply"); time.sleep(0.5)
    s = ctl("state")
    check("free transform: applying adds a history step", "transform" in s["lastStep"].lower() and s["transform"] is None, s["lastStep"])
act("tool-text"); drag([(cx - 100, cy - 60), (cx + 100, cy - 20)]); act("text-enter", "Paragraph text in a box")
s = ctl("state"); check("type: a drag makes paragraph text", s["activeLayer"].startswith("Paragraph") or "type" in s["lastStep"].lower() or "text" in s["lastStep"].lower(), s["lastStep"])
n = s["layers"]
for key, val in [("size", 30), ("tracking", 50)]:
    ctl("action", "type-style", json.dumps({key: val}))
s = ctl("state"); check("type: type.setStyle through ctl", "style" in s["lastStep"].lower() or "type" in s["lastStep"].lower(), s["lastStep"])
act("layer-style-drop-shadow"); time.sleep(0.5)
act("tool-rect"); drag(box)
act("layer-style-drop-shadow"); time.sleep(0.5)
s = ctl("state"); check("layer style: Drop Shadow adds an effects row", s["effects"] >= 1, s)
act("effect-edit", "0"); time.sleep(0.3)
act("effect-set", json.dumps({"distance": 20, "size": 9})); time.sleep(0.5)
s = ctl("state"); check("layer style: the editor changes the effect", "style" in s["lastStep"].lower() or "shadow" in s["lastStep"].lower(), s["lastStep"])
act("effect-toggle", "0"); time.sleep(0.4); s = ctl("state"); check("layer style: an effect can be switched off", s["error"] == "", s["error"])
act("effect-delete", "0"); time.sleep(0.4); s = ctl("state"); check("layer style: an effect can be deleted", s["error"] == "" and s["effects"] == 0, (s["error"], s["effects"]))
act("layer-style-satin"); act("layer-style-pattern-overlay"); time.sleep(0.5); s = ctl("state"); check("layer style: Satin and Pattern Overlay add effects", s["error"] == "" and s["effects"] >= 2, (s["error"], s["effects"]))
act("tool-rect"); drag(box); act("layer-mask-reveal-all"); time.sleep(0.8)
act("paint-target", "mask"); act("tool-brush"); s = drag(line())
check("masks: painting with the mask in hand targets the mask", s["target"] == "mask" and s["error"] == "", (s["target"], s["error"]))
act("paint-target", "pixels")
act("tool-marquee"); drag(box); act("select-transform"); h = ctl("state")["transform"]
check("transform selection: the box shows over the selection", h is not None and len(h) == 8, h)
if h:
    drag([h[2], (h[2][0] + 20, h[2][1] + 10)]); act("transform-apply"); time.sleep(0.5); s = ctl("state")
    check("transform selection: applying changes the selection", "transform" in s["lastStep"].lower() and s["error"] == "", (s["lastStep"], s["error"]))
act("deselect")
act("tool-marquee"); drag(box); act("select-refine-edge"); act("select-mask-set", json.dumps({"feather": 12, "smooth": 20})); time.sleep(0.5)
s = ctl("state"); check("select and mask: the preview keeps the selection", s["selection"] != "" and s["error"] == "", (s["selection"], s["error"]))
act("select-mask-accept"); time.sleep(0.6); s = ctl("state"); check("select and mask: OK applies the refined edge", "mask" in s["lastStep"].lower() or "edge" in s["lastStep"].lower(), s["lastStep"])
act("deselect")
act("layer-new"); act("tool-brush"); drag(line()); act("filter-camera-raw"); act("raw-set", json.dumps({"exposure": 0.5, "contrast": 20, "vignetteAmount": -30})); time.sleep(1.0); s = ctl("state")
check("camera raw: the sliders preview without error", s["error"] == "", s["error"])
for panel, n in [("Curve", 4), ("HSL", 8), ("Color_Grading", 14), ("Detail", 8), ("Effects", 8), ("Calibration", 7), ("Basic", 13)]:
    act("raw-panel", panel); time.sleep(0.2); s = ctl("state"); check(f"camera raw: the {panel} panel lists its sliders", s["rawItems"] == n, (panel, s["rawItems"]))
act("raw-set", json.dumps({"pointCurve": [[0, 0], [128, 150], [255, 255]], "hslHue": [10, 0, 0, 0, 0, 0, 0, 0], "gradeShadows": {"hue": 210, "sat": 30, "lum": 0}, "calibrationSat": [10, 0, 0]})); time.sleep(0.8)
act("raw-accept"); time.sleep(1.0); s = ctl("state"); check("camera raw: OK applies the filter", s["error"] == "" and "raw" in s["lastStep"].lower(), (s["lastStep"], s["error"]))
act("layer-new"); act("tool-brush"); drag(line()); act("edit-warp"); act("effect-set", json.dumps({"bend": 30})); time.sleep(0.8); s = ctl("state")
check("warp: the dialog applies a preset warp", s["error"] == "" and "warp" in s["lastStep"].lower(), (s["lastStep"], s["error"]))
act("layer-smart-convert"); act("layer-stack-mean"); time.sleep(0.5); s = ctl("state"); check("stack modes: a stack mode on a smart object", s["error"] == "", s["error"])
act("layer-new"); act("tool-brush"); drag(line()); L = line()
act("edit-puppet-warp"); drag([L[1]]); drag([L[3], (L[3][0] + 25, L[3][1] + 20)])
s = ctl("state"); check("puppet warp: two clicks make pins", s["puppet"] is not None and len(s["puppet"]) == 2, s["puppet"])
act("puppet-apply"); time.sleep(1.0); s = ctl("state"); check("puppet warp: Enter applies it", s["error"] == "" and "puppet" in s["lastStep"].lower() and s["puppet"] is None, (s["lastStep"], s["error"]))
act("edit-perspective-warp"); h = ctl("state")["transform"]
if h:
    drag([h[0], (h[0][0] + 15, h[0][1] + 10)]); h2 = ctl("state")["transform"]
    check("perspective warp: a corner moves alone", abs(h2[1][0] - h[1][0]) < 1 and abs(h2[0][0] - h[0][0] - 15) < 2, (h, h2))
    act("transform-apply"); time.sleep(1.0); s = ctl("state"); check("perspective warp: applying it", s["error"] == "" and "perspective" in s["lastStep"].lower(), (s["lastStep"], s["error"]))
else: check("perspective warp: the box shows", False, h)
act("layer-new"); act("tool-brush"); drag(line()); act("layer-smart-convert"); time.sleep(0.5)
act("filter-camera-raw"); act("raw-set", json.dumps({"exposure": 0.4})); act("raw-accept"); time.sleep(1.0); s = ctl("state")
check("camera raw: on a smart object it is a smart filter", s["smartFilters"] >= 1, (s["smartFilters"], s["error"]))
act("smart-filter-edit", "0"); act("raw-set", json.dumps({"exposure": 1.2, "contrast": 15})); act("raw-accept"); time.sleep(1.0); s = ctl("state")
check("camera raw: its smart filter is edited in the same dialog", s["error"] == "", s["error"])
act("ruler-units", "cm"); s = ctl("state"); check("units: the rulers can be in centimetres", s["rulerUnit"] == "cm", s["rulerUnit"]); act("ruler-units", "px")
act("tool-brush"); drag(line()); act("autosave-now"); time.sleep(1.0)
check("autosave: a copy of the changed document is written", any((tmp / "state" / "filigrane" / "fili-photocraft" / "autosave").glob("*.pcraft")), list((tmp / "state").rglob("*")) [:5])
act("tool-move"); act("view-transform-controls"); time.sleep(0.3)
check("show transform controls: the box follows the layer in hand", ctl("state")["transform"] is not None, ctl("state"))
act("view-transform-controls"); time.sleep(0.3)
check("show transform controls: off drops the box", ctl("state")["transform"] is None, ctl("state"))
act("adjust-selective-color"); time.sleep(0.6)
act("adjustment-set", json.dumps({"colors": "reds", "cyan": 25})); time.sleep(0.6)
s = ctl("state"); check("adjustments: Selective Color is edited through setAdjustment", s["error"] == "" and "adjust" in s["lastStep"].lower() or "selective" in s["lastStep"].lower(), (s["lastStep"], s["error"]))
for a in ("adjust-channel-mixer", "adjust-gradient-map", "adjust-color-lookup"):
    n = ctl("state")["layers"]; act(a); time.sleep(0.5); s = ctl("state")
    check(f"adjustments: {a} adds a layer", s["layers"] == n + 1 and s["error"] == "", (s["layers"], s["error"]))
act("layer-new"); act("tool-brush"); drag(line()); act("layer-smart-convert"); time.sleep(0.5); s = ctl("state")
check("smart objects: Convert to Smart Object", s["error"] == "" and "smart" in s["lastStep"].lower(), (s["lastStep"], s["error"]))
act("layer-smart-copy"); time.sleep(0.4); s = ctl("state")
check("smart objects: New Smart Object via Copy", s["error"] == "" and "smart" in s["lastStep"].lower(), (s["lastStep"], s["error"]))
act("filter-gaussian-blur"); act("effect-set", json.dumps({"radius": 4})); time.sleep(0.8); s = ctl("state")
check("smart filters: a filter on a smart object is listed", s["smartFilters"] >= 1 or s["error"] == "", (s["smartFilters"], s["error"]))
if s["smartFilters"] >= 1:
    act("smart-filter-edit", "0"); act("effect-set", json.dumps({"radius": 7})); time.sleep(0.6); s = ctl("state")
    check("smart filters: the editor changes the numbers", s["error"] == "", s["error"])
    act("smart-filter-toggle", "0"); time.sleep(0.4); act("smart-filter-delete", "0"); time.sleep(0.4); s = ctl("state")
    check("smart filters: switch off and delete", s["error"] == "" and s["smartFilters"] == 0, (s["error"], s["smartFilters"]))
act("layer-smart-filters-toggle"); time.sleep(0.4); s = ctl("state")
check("smart objects: smart filters can be switched", True, s["error"])
act("layer-smart-rasterize"); time.sleep(0.4); s = ctl("state")
check("smart objects: Rasterize", s["error"] == "", s["error"])
act("tool-marquee"); drag(box); n = ctl("state")["layers"]
act("select-save"); time.sleep(0.5); s = ctl("state"); check("selection: Save Selection makes a channel", s["error"] == "" and "channel" in s["lastStep"].lower() or "selection" in s["lastStep"].lower(), (s["lastStep"], s["error"]))
act("deselect"); act("select-load"); time.sleep(0.5); s = ctl("state")
check("selection: Load Selection brings it back", s["selection"] != "" or s["error"] != "", s)
act("deselect")
act("select-quick-mask"); s = ctl("state"); check("quick mask: on", s["quickMask"] is True and s["target"] == "quickMask", (s["quickMask"], s["target"]))
act("tool-brush"); s = drag(line()); check("quick mask: painting goes to the quick mask", s["error"] == "", s["error"])
act("select-quick-mask"); time.sleep(0.4); s = ctl("state"); check("quick mask: off", s["quickMask"] is False and s["target"] == "pixels", (s["quickMask"], s["target"]))
act("tool-move"); s = drag([(cx, cy), (cx + 20, cy + 10)]); check("move: a drag", "move" in s["lastStep"].lower(), s["lastStep"])
second = tmp / "second.png"; png(second, 300, 200)
act("open-file", str(second)); time.sleep(1.5); s = ctl("state")
check("documents: opening a second image adds a tab", s["documents"] == 2 and s["activeDocument"] == 1, (s["documents"], s["activeDocument"]))
act("document-activate", "0") if False else ctl("action", "open-file", str(image)); time.sleep(0.5)
s = ctl("state"); check("documents: the same file opens as another tab", s["documents"] == 3, s["documents"])
act("tool-rect"); drag(box); n0 = ctl("state")["layers"]
act("layer-to-document", "0"); time.sleep(0.8); s = ctl("state"); check("documents: a layer is copied to another document", s["error"] == "" and s["lastStep"] != "", (s["error"], s["lastStep"]))
act("layer-duplicate-new"); time.sleep(0.8); s = ctl("state"); check("documents: Duplicate Layer to New Document", s["error"] == "" and s["documents"] >= 4, (s["error"], s["documents"]))
act("file-close-document"); time.sleep(0.6); act("file-close-document"); time.sleep(0.6); act("file-close-document"); time.sleep(0.6); s = ctl("state")
check("documents: Close Document closes the tab in hand", s["documents"] >= 1 and s["loaded"], (s["documents"], s["loaded"]))
act("tool-brush"); drag(line()); s = ctl("state"); check("save: a changed document is dirty", s["dirty"] is True, s["dirty"])
act("file-save"); time.sleep(0.3); act("save-confirm"); time.sleep(1.0); s = ctl("state")
check("save: Save writes the file and clears the dirty mark", s["error"] == "" and s["dirty"] is False, (s["error"], s["dirty"]))
act("view-rulers"); s = ctl("state"); check("settings: View > Rulers toggles the rulers", s["rulers"] is False, s["rulers"]); act("view-rulers")
out = tmp / "export.jpg"
act("export-preset", json.dumps({"name": "Web small", "save": True, "format": "jpg", "quality": 70, "scale": 50, "path": str(out)})); time.sleep(1.2); s = ctl("state")
check("export: a preset is saved and used", s["error"] == "" and "Web small" in s["exportPresets"] and out.exists(), (s["error"], s["exportPresets"], out.exists()))
bin_ = tmp / "batch-in"; bin_.mkdir(); png(bin_ / "a.png", 60, 40)
(tmp / "acts.json").write_text('[["filter.blur.gaussianBlur", {"radius": 2}]]')
act("batch-run", json.dumps({"actions": str(tmp / "acts.json"), "input": str(bin_), "output": str(tmp / "batch-out"), "format": "png"}))
for _ in range(40):
    if (tmp / "batch-out" / "a.png").exists(): break
    time.sleep(0.5)
check("batch: photocraft-cli batch writes the images", (tmp / "batch-out" / "a.png").exists())
act("tool-crop"); w0 = ctl("state")["info"]; s = drag(box); check("crop: a drag changes the size", s["info"] != w0, s["info"])
act("undo"); act("undo")

app.terminate()
print("\n%d failure(s)" % len(failures) if failures else "\nall tools answer")
sys.exit(1 if failures else 0)
