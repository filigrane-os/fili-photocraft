// Window of fili-photocraft: header, sidebar (layers, adjustments), the canvas and a footer, the anatomy of every fili-*
// window (app-window.md of the filigrane-ui skill). Every action is a command of the PhotoCraft engine.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import Fili.Photocraft
import Fili.UI

ApplicationWindow {
    id: win
    // The kit reads the theme through the application's object. Evaluated first: the tokens must be right from the first binding
    readonly property bool kitReady: { FiliHost.backend = Fili; return true; }
    FontLoader { source: "qrc:/qt/qml/Fili/Photocraft/fonts/Jost-Variable.ttf" }
    FontLoader { source: "qrc:/qt/qml/Fili/Photocraft/fonts/JetBrainsMono-Variable.ttf" }
    FontLoader { source: "qrc:/qt/qml/Fili/Photocraft/fonts/FiliIcons.ttf" }
    width: 1180
    height: 760
    minimumWidth: 720
    minimumHeight: 480
    visible: true
    color: FiliTheme.background
    title: canvas.title !== "" ? canvas.title + " · PhotoCraft" : "PhotoCraft"

    readonly property var layerList: { try { return JSON.parse(canvas.layers) || []; } catch (e) { return []; } }
    readonly property var activeLayer: layerList.find(l => l.selected) ?? null

    // The tool in hand (the tool strip), and the label of what the pointer rests on (FiliToolStrip asks the window to draw it)
    property string tool: "move"
    // Starting values from fili-photocraft.toml: [brush] size, hardness, opacity, flow (percent) and [view] rulers
    function applySettings() {
        const num = (section, key, lo, hi) => { const v = Number(String(Fili.setting(section, key)).replace(",", ".")); return String(Fili.setting(section, key)) !== "" && !isNaN(v) ? Math.max(lo, Math.min(hi, v)) : null; };
        const size = num("brush", "size", 1, 200), hard = num("brush", "hardness", 0, 100), op = num("brush", "opacity", 1, 100), flow = num("brush", "flow", 1, 100);
        if (size !== null) brushSize = size;
        if (hard !== null) brushHardness = hard / 100;
        if (op !== null) brushOpacity = op / 100;
        if (flow !== null) brushFlow = flow / 100;
        const rulers = String(Fili.setting("view", "rulers"));
        if (rulers === "true" || rulers === "false") showRulers = rulers === "true";
        const auto = num("autosave", "minutes", 0, 240);
        if (auto !== null) autosaveMinutes = Math.round(auto);
        const unit = String(Fili.setting("view", "units"));
        if (["px", "in", "cm", "mm"].indexOf(unit) >= 0) rulerUnit = unit;
    }
    Component.onCompleted: { refreshRecent(); applySettings(); }
    property int propertiesTab: 0
    property int layersTab: 0
    property int topTab: 0
    // The footer follows Settings > Appearance (fili-theme footer, --no-footer) live; it comes back for an error
    property bool showFooter: Fili.footer()
    property bool errorShown: false
    readonly property bool footerShown: showFooter || errorShown
    Connections { target: Fili; function onThemeChanged() { win.showFooter = Fili.footer(); } }
    Connections { target: canvas; function onChanged() { Qt.callLater(() => { win.errorShown = canvas.error !== ""; }); } }
    property string pathName: ""
    property var snapshotId: -1
    // The Layers panel filter: by name and by kind (Pixel, Adjustment, Type, Shape); an empty filter shows everything
    // Brush presets of the engine: picking one sets the size and the hardness and makes it the engine's current brush
    property string brushPreset: "Hard Round"
    readonly property var brushPresets: { canvas.layers; try { return JSON.parse(canvas.ask("brush.presets.list", "{}")).presets; } catch (e) { return []; } }
    function pickBrushPreset(name) {
        const p = brushPresets.find(x => x.name === name);
        if (!p) return;
        brushPreset = name;
        brushSize = Math.max(1, Math.min(200, p.size));
        brushHardness = p.hardness;
        canvas.ask("brush.presets.setCurrent", JSON.stringify({ name: name }));
    }
    property string layerFilterName: ""
    property var layerFilterKinds: []
    readonly property var filteredLayers: layerList.filter(l => (layerFilterName === "" || l.name.toLowerCase().indexOf(layerFilterName.toLowerCase()) >= 0) && (layerFilterKinds.length === 0 || layerFilterKinds.indexOf(l.kind) >= 0))
    // The Curves adjustment of the selected layer: its channel (the composite is "points"), the points and the curve to draw
    property string curveChannel: "points"
    readonly property var adjustment: activeLayer && activeLayer.adjustment ? activeLayer.adjustment : null
    readonly property bool curvesShown: adjustment !== null && adjustment.kind === "curves" && adjustment.params.pencil !== true && adjustment.params.points !== undefined
    readonly property var curvePoints: curvesShown ? (adjustment.params[curveChannel] ?? [[0, 0], [255, 255]]) : [[0, 0], [255, 255]]
    property var curveSamples: []
    onCurvePointsChanged: curveSamples = JSON.parse(canvas.curveSamples(JSON.stringify(curvePoints)))
    readonly property var channelColors: ({ points: FiliTheme.text, red: "#e0605a", green: "#5cc06a", blue: "#5a8fe0" })
    // Brush and Eraser: the stroke being drawn (document points), its size, hardness and colour
    // Every tool (icon, name, key) and the groups the strip shows: one button per group, a click on the tool in hand goes to the next one
    readonly property var toolInfo: ({
        move: { icon: "move", tip: "Move", hint: "V" }, eyedropper: { icon: "pipette", tip: "Eyedropper", hint: "I" },
        bucket: { icon: "paint-bucket", tip: "Paint Bucket", hint: "G" }, gradient: { icon: "gradient", tip: "Gradient", hint: "G" },
        rect: { icon: "square", tip: "Rectangle", hint: "U" },
        rounded: { icon: "square", tip: "Rounded Rectangle", hint: "U" },
        shapeellipse: { icon: "circle", tip: "Ellipse", hint: "U" },
        triangle: { icon: "triangle", tip: "Triangle", hint: "U" },
        star: { icon: "star", tip: "Star", hint: "U" },
        polygon: { icon: "hexagon", tip: "Polygon", hint: "U" },
        line: { icon: "minus", tip: "Line", hint: "U" },
        pen: { icon: "pen-tool", tip: "Pen", hint: "P" },
        direct: { icon: "pointer", tip: "Direct Selection", hint: "A" },
        quick: { icon: "sparkles", tip: "Quick Selection", hint: "W" }, object: { icon: "scan", tip: "Object Selection", hint: "W" },
        remove: { icon: "x", tip: "Remove", hint: "J" },
        text: { icon: "type", tip: "Text", hint: "T" },
        hand: { icon: "hand", tip: "Hand", hint: "H" }, zoom: { icon: "zoom-in", tip: "Zoom", hint: "Z" },
        marquee: { icon: "square-dashed", tip: "Rectangular Marquee", hint: "M" }, ellipse: { icon: "circle", tip: "Elliptical Marquee", hint: "M" },
        lasso: { icon: "lasso", tip: "Lasso", hint: "L" }, wand: { icon: "wand", tip: "Magic Wand", hint: "W" }, crop: { icon: "crop", tip: "Crop", hint: "C" },
        brush: { icon: "brush", tip: "Brush", hint: "B" }, pencil: { icon: "pencil", tip: "Pencil", hint: "B" },
        eraser: { icon: "eraser", tip: "Eraser", hint: "E" },
        blur: { icon: "droplet", tip: "Blur", hint: "R" }, sharpen: { icon: "triangle", tip: "Sharpen", hint: "R" }, smudge: { icon: "pointer", tip: "Smudge", hint: "R" },
        dodge: { icon: "sun", tip: "Dodge", hint: "O" }, burn: { icon: "moon", tip: "Burn", hint: "O" }, sponge: { icon: "sponge", tip: "Sponge", hint: "O" },
        heal: { icon: "bandage", tip: "Spot Healing Brush", hint: "J" }, history: { icon: "history", tip: "History Brush", hint: "Y" }, stamp: { icon: "stamp", tip: "Clone Stamp", hint: "S" }
    })
    readonly property var toolGroups: [
        ["move"], ["marquee", "ellipse"], ["lasso"], ["wand", "quick", "object"], ["crop"], ["eyedropper"], ["brush", "pencil"], ["stamp", "history", "heal", "remove"], ["gradient", "bucket"], ["pen"], ["direct"], ["text"], ["rect", "rounded", "shapeellipse", "triangle", "star", "polygon", "line"], ["eraser"], ["blur", "sharpen", "smudge"], ["dodge", "burn", "sponge"], ["hand"], ["zoom"]
    ]
    property var groupPick: ({})
    readonly property var toolModel: {
        const out = [];
        toolGroups.forEach((g, i) => {
            const id = g.indexOf(tool) >= 0 ? tool : (groupPick[i] ?? g[0]);
            const t = toolInfo[id];
            if (i === 1 || i === 6 || i === 16) out.push({ sep: true });
            out.push({ id: id, icon: t.icon, tip: Fili.tr(t.tip), hint: t.hint, variants: g.length > 1 });
        });
        return out;
    }
    // On-screen Free Transform (Ctrl+T): a box with handles over the layer; corners and edges scale (Shift keeps the ratio), a drag inside
    // moves, a drag just outside a corner rotates. Enter applies `edit.transform` with the `quad`, Escape drops the box.
    // xform = { rect: [x0, y0, x1, y1] (the frame in document pixels), quad: [[x, y] x4] (TL, TR, BR, BL), drag: null | { mode, quad, from, ... } }
    property var xform: null
    // What the command of the box takes: the frame and where its corners go, or (Perspective Warp) a plane from the frame to the corners
    function xformParams(r, quad, command) {
        if (command.indexOf("perspectiveWarp") >= 0) return { planes: [{ src: [[r[0], r[1]], [r[2], r[1]], [r[2], r[3]], [r[0], r[3]]], dst: quad }] };
        return { rect: r, quad: quad };
    }
    function startTransform(onSelection, perspective) {
        let r = null;
        if (onSelection === true && marquee) r = [marquee.x, marquee.y, marquee.x + marquee.w, marquee.y + marquee.h];
        else if (activeLayer && activeLayer.bounds) { const b = activeLayer.bounds; r = [b[0], b[1], b[0] + b[2], b[1] + b[3]]; }
        if (!r || r[2] <= r[0] || r[3] <= r[1]) return;
        xform = { rect: r, quad: [[r[0], r[1]], [r[2], r[1]], [r[2], r[3]], [r[0], r[3]]], drag: null, layer: activeLayer ? activeLayer.id : 0, command: onSelection === true ? "select.transformSelection" : perspective === true ? (activeLayer && activeLayer.smartFilters !== null && activeLayer.smartFilters !== undefined ? "layer.smartObjects.perspectiveWarp" : "edit.perspectiveWarp") : "edit.transform", distort: perspective === true };
    }
    // Move > Show Transform Controls: the box follows the layer in hand while the Move tool is in hand
    property bool showControls: false
    property bool xformAuto: false
    function syncControls() {
        const want = showControls && tool === "move" && activeLayer !== null && activeLayer.bounds !== undefined;
        if (xform && xformAuto && (!want || (!xform.drag && xform.layer !== activeLayer.id))) { canvas.endPreview(); xform = null; xformAuto = false; }
        if (want && !xform) { startTransform(); xformAuto = xform !== null; }
    }
    onToolChanged: syncControls()
    onShowControlsChanged: syncControls()
    onActiveLayerChanged: syncControls()
    function xformCancel() { canvas.endPreview(); xform = null; xformAuto = false; }
    function xformApply() {
        if (!xform) return;
        const x = xform; canvas.endPreview(); xform = null;
        canvas.run(x.command, JSON.stringify(xformParams(x.rect, x.quad, x.command)));
        xformAuto = false;
        syncControls();
    }
    function xformItemQuad() { return xform.quad.map(q => JSON.parse(canvas.toItem(q[0], q[1]))); }
    // The handles in canvas coordinates: 0-3 corners, 4-7 the middle of top, right, bottom, left
    function xformHandles() {
        const q = xformItemQuad(), m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
        return q.concat([m(q[0], q[1]), m(q[1], q[2]), m(q[2], q[3]), m(q[3], q[0])]);
    }
    function xformInside(q, p) {
        let sign = 0;
        for (let i = 0; i < 4; i++) {
            const a = q[i], b = q[(i + 1) % 4], c = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]);
            if (c !== 0) { if (sign !== 0 && (c > 0) !== (sign > 0)) return false; sign = c; }
        }
        return true;
    }
    function xformPress(e) {
        const h = xformHandles(), p = [e.x, e.y];
        let mode = null, best = 9;
        h.forEach((q, i) => { const d = Math.hypot(q[0] - p[0], q[1] - p[1]); if (d < best) { best = d; mode = i; } });
        if (mode === null) {
            if (xformInside(h.slice(0, 4), p)) mode = "move";
            else if (h.slice(0, 4).some(q => Math.hypot(q[0] - p[0], q[1] - p[1]) < 36)) mode = "rotate";
        }
        if (mode === null) return;
        const d = JSON.parse(canvas.toDoc(e.x, e.y));
        xform = Object.assign({}, xform, { drag: { mode: mode, quad: xform.quad, from: d } });
    }
    function xformMove(e) {
        const dr = xform.drag;
        if (!dr) return;
        const p = JSON.parse(canvas.toDoc(e.x, e.y)), q = dr.quad, from = dr.from;
        let out = q;
        const O = q[0], u = [q[1][0] - O[0], q[1][1] - O[1]], v = [q[3][0] - O[0], q[3][1] - O[1]];
        const lu = Math.hypot(u[0], u[1]), lv = Math.hypot(v[0], v[1]);
        const uh = [u[0] / lu, u[1] / lu], vh = [v[0] / lv, v[1] / lv];
        const along = (a, b, w) => (a[0] - b[0]) * w[0] + (a[1] - b[1]) * w[1];
        if (dr.mode === "move") {
            const dx = p[0] - from[0], dy = p[1] - from[1];
            out = q.map(c => [c[0] + dx, c[1] + dy]);
        } else if (dr.mode === "rotate") {
            const c = [(q[0][0] + q[2][0]) / 2, (q[0][1] + q[2][1]) / 2];
            let a = Math.atan2(p[1] - c[1], p[0] - c[0]) - Math.atan2(from[1] - c[1], from[0] - c[0]);
            if (e.modifiers & Qt.ShiftModifier) a = Math.round(a / (Math.PI / 12)) * (Math.PI / 12);
            const cs = Math.cos(a), sn = Math.sin(a);
            out = q.map(k => [c[0] + (k[0] - c[0]) * cs - (k[1] - c[1]) * sn, c[1] + (k[0] - c[0]) * sn + (k[1] - c[1]) * cs]);
        } else {
            // Scale in the frame of the box: the handle opposite to the one dragged stays where it is
            const i = dr.mode, corner = i < 4;
            const mid = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
            const pivot = corner ? q[(i + 2) % 4] : [mid(q[2], q[3]), mid(q[3], q[0]), mid(q[0], q[1]), mid(q[1], q[2])][i - 4];
            let su = lu, sv = lv;
            const useU = !corner ? (i === 5 || i === 7) : true, useV = !corner ? (i === 4 || i === 6) : true;
            // Signed extents of the box from the pivot to the pointer, along u and v; the sign tells on which side the pivot is
            const dirU = corner ? ((i === 0 || i === 3) ? -1 : 1) : (i === 7 ? -1 : 1);
            const dirV = corner ? ((i === 0 || i === 1) ? -1 : 1) : (i === 4 ? -1 : 1);
            if (useU) su = Math.max(1, dirU * along(p, pivot, uh));
            if (useV) sv = Math.max(1, dirV * along(p, pivot, vh));
            if (corner && (e.modifiers & Qt.ShiftModifier)) { const s = Math.max(su / lu, sv / lv); su = lu * s; sv = lv * s; }
            const U = [uh[0] * su, uh[1] * su], V = [vh[0] * sv, vh[1] * sv];
            // The new top-left: the pivot, moved back by the extent on the sides where it is the far end
            const pu = corner ? (i === 0 || i === 3) : i === 7, pv = corner ? (i === 0 || i === 1) : i === 4;
            // Edge handles keep the box centred on the other axis
            const cu = !corner && !useU ? 0.5 : (pu ? 1 : 0), cv = !corner && !useV ? 0.5 : (pv ? 1 : 0);
            const tl = [pivot[0] - U[0] * cu - V[0] * cv, pivot[1] - U[1] * cu - V[1] * cv];
            out = [tl, [tl[0] + U[0], tl[1] + U[1]], [tl[0] + U[0] + V[0], tl[1] + U[1] + V[1]], [tl[0] + V[0], tl[1] + V[1]]];
        }
        if (xform.distort && typeof dr.mode === "number" && dr.mode < 4) out = q.map((c, k) => k === dr.mode ? p : c);
        xform = Object.assign({}, xform, { quad: out, drag: dr });
        canvas.preview(xform.command, JSON.stringify(xformParams(xform.rect, out, xform.command)));
    }
    function xformRelease() {
        if (xform && xform.drag) xform = Object.assign({}, xform, { drag: null });
    }
    // Puppet Warp: click on the layer to pin it, drag a pin to bend the layer around it; Enter applies `edit.puppetWarp`, Escape drops the pins
    property var puppet: null
    function startPuppet() {
        if (!activeLayer || !activeLayer.bounds) return;
        puppet = { pins: [], drag: -1, layer: activeLayer.id, smart: activeLayer.smartFilters !== null && activeLayer.smartFilters !== undefined };
    }
    function puppetCancel() { canvas.endPreview(); puppet = null; }
    function puppetApply() {
        if (!puppet) return;
        const pu = puppet; canvas.endPreview(); puppet = null;
        if (pu.pins.some(p => p.src[0] !== p.dst[0] || p.src[1] !== p.dst[1])) canvas.run(pu.smart ? "layer.smartObjects.puppetWarp" : "edit.puppetWarp", JSON.stringify({ pins: pu.pins.map(p => ({ src: p.src, dst: p.dst })), mode: "normal", layer: pu.layer }));
    }
    function puppetPress(e) {
        const d = JSON.parse(canvas.toDoc(e.x, e.y));
        let hit = -1, best = 10;
        puppet.pins.forEach((p, i) => { const q = JSON.parse(canvas.toItem(p.dst[0], p.dst[1])), dist = Math.hypot(q[0] - e.x, q[1] - e.y); if (dist < best) { best = dist; hit = i; } });
        if (hit >= 0) { puppet = Object.assign({}, puppet, { drag: hit }); return; }
        const b = activeLayer.bounds;
        if (d[0] < b[0] || d[1] < b[1] || d[0] > b[0] + b[2] || d[1] > b[1] + b[3]) return;
        puppet = Object.assign({}, puppet, { pins: puppet.pins.concat([{ src: d, dst: d }]), drag: puppet.pins.length });
    }
    function puppetMove(e) {
        if (puppet.drag < 0) return;
        const d = JSON.parse(canvas.toDoc(e.x, e.y));
        const pins = puppet.pins.map((p, i) => i === puppet.drag ? { src: p.src, dst: d } : p);
        puppet = Object.assign({}, puppet, { pins: pins });
        if (pins.length >= 1) canvas.preview(puppet.smart ? "layer.smartObjects.puppetWarp" : "edit.puppetWarp", JSON.stringify({ pins: pins.map(p => ({ src: p.src, dst: p.dst })), mode: "normal", layer: puppet.layer }));
    }
    function puppetRelease() { if (puppet) puppet = Object.assign({}, puppet, { drag: -1 }); }
    // Pen: clicks add the corners of a path, Enter or a double click (or a click on the first point) closes it into a shape layer
    // Fill and outline of a new shape: the foreground colour fills it, the background colour outlines it
    function shapeParams(p) {
        // Live shape: the radius of a rounded rectangle, the sides of a polygon or star, the inner ratio of a star
        if (p.kind === "roundedRect") p.radius = shapeCornerRadius;
        if (p.kind === "polygon" || p.kind === "star") p.sides = shapeSides;
        if (p.kind === "star") p.starRatio = shapeStarRatio / 100;
        p.fill = shapeFill ? brushColor : null;
        p.stroke = shapeStroke ? { color: bgColor, width: shapeStrokeWidth } : null;
        return p;
    }
    // The pointer on the canvas, one function per event so that the tools can be driven without a mouse (`ctl action pointer-press X,Y`)
    // e = { x, y, button, modifiers, buttons } in the coordinates of the canvas item
    property point lastPoint
    function addStrokePoint(e) {
        stroke = stroke.concat([JSON.parse(canvas.toDoc(e.x, e.y))]);
        if (tool !== "remove") canvas.preview(strokeTools[tool], strokeParams());
    }
    function pointerPress(e) {
                if (win.xform) { win.xformPress(e); return; }
                if (win.puppet) { win.puppetPress(e); return; }
                win.lastPoint = Qt.point(e.x, e.y);
                if (win.dragTools[win.tool] && e.button === Qt.LeftButton) win.drag = Qt.rect(e.x, e.y, 0, 0);
                if ((win.tool === "lasso" || win.tool === "gradient" || win.tool === "line") && e.button === Qt.LeftButton) win.lasso = [Qt.point(e.x, e.y)];
                if (win.tool === "direct" && e.button === Qt.LeftButton) {
                    let best = null, bestD = 10;
                    win.shapeAnchors.forEach(a => { const p = JSON.parse(canvas.toItem(a.x, a.y)), d = Math.hypot(p[0] - e.x, p[1] - e.y); if (d < bestD) { bestD = d; best = a; } });
                    if (best) win.anchorDrag = { sp: best.sp, k: best.k, from: JSON.parse(canvas.toDoc(e.x, e.y)) };
                }
                if (win.tool === "pen" && e.button === Qt.LeftButton) {
                    const f = win.penPoints[0], first = f ? JSON.parse(canvas.toItem(f[0], f[1])) : null;
                    if (first && win.penPoints.length >= 3 && Math.hypot(e.x - first[0], e.y - first[1]) < 8) win.finishPen();
                    else win.penPoints = win.penPoints.concat([JSON.parse(canvas.toDoc(e.x, e.y))]);
                }
                if (win.tool === "text" && e.button === Qt.LeftButton) {
                    // A click on a type layer edits its text; elsewhere it starts a new one
                    const doc = JSON.parse(canvas.toDoc(e.x, e.y));
                    let hit = null, existing = "";
                    try {
                        hit = JSON.parse(canvas.ask("type.hitTest", JSON.stringify({ x: Math.round(doc[0]), y: Math.round(doc[1]) })));
                        if (hit) existing = JSON.parse(canvas.ask("type.info", JSON.stringify({ layer: hit.layer }))).text ?? "";
                    } catch (err) { hit = null; }
                    win.textAt = { x: e.x, y: e.y, doc: doc, layer: hit ? hit.layer : null };
                    textInput.text = existing;
                    textInput.forceActiveFocus();
                }
                if (win.tool === "move" && e.button === Qt.LeftButton) {
                    const p = JSON.parse(canvas.toDoc(e.x, e.y));
                    if (win.autoSelect) canvas.run("layer.pickAt", JSON.stringify({ x: Math.round(p[0]), y: Math.round(p[1]), target: win.autoTarget, select: true }));
                    if (win.activeLayer) win.moveFrom = p;
                }
                if (win.tool === "eyedropper" && e.button === Qt.LeftButton) {
                    const p = JSON.parse(canvas.toDoc(e.x, e.y)), c = canvas.pixelAt(p[0], p[1]);
                    if (c !== "") { if (e.modifiers & Qt.AltModifier) win.bgColor = c; else win.brushColor = c; }
                }
                if (win.tool === "bucket" && e.button === Qt.LeftButton) {
                    const p = JSON.parse(canvas.toDoc(e.x, e.y));
                    canvas.run("paint.bucket", JSON.stringify(Object.assign({}, win.targetParams, { x: Math.round(p[0]), y: Math.round(p[1]), tolerance: win.wandTolerance }, win.bucketPattern && win.currentPattern !== "" ? { contents: "pattern", pattern: win.currentPattern } : { color: win.brushColor })));
                }
                if (win.tool === "wand" && e.button === Qt.LeftButton) {
                    const p = JSON.parse(canvas.toDoc(e.x, e.y));
                    canvas.run("select.magicWand", JSON.stringify({ x: Math.round(p[0]), y: Math.round(p[1]), tolerance: win.wandTolerance, mode: e.modifiers & Qt.ShiftModifier ? "add" : e.modifiers & Qt.AltModifier ? "subtract" : "replace" }));
                }
                if (win.tool === "stamp" && e.button === Qt.LeftButton && e.modifiers & Qt.AltModifier) {
                    win.stampSource = JSON.parse(canvas.toDoc(e.x, e.y)); win.stampOffset = null;
                } else if (win.painting && e.button === Qt.LeftButton && win.activeLayer) { win.stroke = []; win.addStrokePoint(e); }
    }
    function pointerRelease(e) {
                if (win.xform) { win.xformRelease(); return; }
                if (win.puppet) { win.puppetRelease(); return; }
                if (win.drag) {
                    const d = win.drag, a = JSON.parse(canvas.toDoc(d.x, d.y)), b = JSON.parse(canvas.toDoc(d.x + d.width, d.y + d.height));
                    win.drag = null;
                    const r = { x: Math.round(Math.min(a[0], b[0])), y: Math.round(Math.min(a[1], b[1])), w: Math.round(Math.abs(b[0] - a[0])), h: Math.round(Math.abs(b[1] - a[1])) };
                    if (r.w > 0 && r.h > 0) {
                        if (win.tool === "text") {
                            if (r.w > 8 && r.h > 8) { win.textAt = { x: d.x, y: d.y, doc: [r.x, r.y], box: [r.x, r.y, r.w, r.h], layer: null }; textInput.text = ""; textInput.forceActiveFocus(); }
                        } else if (win.shapeKinds[win.tool] !== undefined) {
                            canvas.run("shape.create", JSON.stringify(win.shapeParams({ kind: win.shapeKinds[win.tool], rect: [r.x, r.y, r.w, r.h] })));
                        } else {
                            const params = { x: r.x, y: r.y, width: r.w, height: r.h };
                            if (win.tool === "ellipse") params.ellipse = true;
                            if (win.tool === "object") canvas.run("select.object", JSON.stringify({ rect: [r.x, r.y, r.w, r.h], sampleAllLayers: true }));
                            else canvas.run(win.tool === "crop" ? "image.crop" : "select.rect", JSON.stringify(params));
                        }
                        if (win.tool === "crop") canvas.zoomFit();
                    } else if (win.tool === "marquee" || win.tool === "ellipse" || win.tool === "object") {
                        canvas.run("select.deselect", "{}");
                    }
                }
                if (win.anchorDrag) {
                    canvas.endPreview();
                    const p = JSON.parse(canvas.toDoc(e.x, e.y)), move = [p[0] - win.anchorDrag.from[0], p[1] - win.anchorDrag.from[1]];
                    if (Math.hypot(move[0], move[1]) > 0.5) canvas.run("path.moveAnchors", win.anchorParams(move));
                    win.anchorDrag = null;
                }
                if (win.moveFrom) {
                    canvas.endPreview();
                    const p = JSON.parse(canvas.toDoc(e.x, e.y));
                    const dx = Math.round(p[0] - win.moveFrom[0]), dy = Math.round(p[1] - win.moveFrom[1]);
                    win.moveFrom = null;
                    if (dx !== 0 || dy !== 0) canvas.run("layer.translate", JSON.stringify({ layer: win.activeLayer.id, dx: dx, dy: dy }));
                }
                if (win.lasso.length > 0 && (win.tool === "gradient" || win.tool === "line")) {
                    const a = JSON.parse(canvas.toDoc(win.lasso[0].x, win.lasso[0].y)), z = win.lasso[win.lasso.length - 1];
                    const b = JSON.parse(canvas.toDoc(z.x, z.y));
                    win.lasso = [];
                    if (a[0] !== b[0] || a[1] !== b[1]) {
                        if (win.tool === "line") canvas.run("shape.create", JSON.stringify({ kind: "line", from: a, to: b, weight: win.shapeStrokeWidth, stroke: { color: win.brushColor, width: win.shapeStrokeWidth }, fill: null }));
                        else canvas.run("paint.gradient", JSON.stringify(Object.assign({}, win.targetParams, { from: a, to: b, stops: win.currentGradient.stops.map(s => [s[0], win.stopColor(s[1])]), transparency: win.currentGradient.transparency })));
                    }
                } else if (win.lasso.length > 0) {
                    const pts = win.lasso.map(p => JSON.parse(canvas.toDoc(p.x, p.y)));
                    win.lasso = [];
                    if (pts.length >= 3) canvas.run("select.lasso", JSON.stringify({ points: pts })); else canvas.run("select.deselect", "{}");
                }
                if (win.stroke.length > 0) {
                    canvas.endPreview();
                    canvas.run(win.strokeTools[win.tool], win.strokeParams());
                    win.stroke = [];
                }
    }
    function pointerMove(e) {
                if (win.xform) { if (e.buttons & Qt.LeftButton) win.xformMove(e); return; }
                if (win.puppet) { if (e.buttons & Qt.LeftButton) win.puppetMove(e); return; }
                if (win.drag) win.drag = Qt.rect(win.drag.x, win.drag.y, e.x - win.drag.x, e.y - win.drag.y);
                if (win.lasso.length > 0 && e.buttons & Qt.LeftButton)
                    win.lasso = win.tool === "gradient" || win.tool === "line" ? [win.lasso[0], Qt.point(e.x, e.y)] : win.lasso.concat([Qt.point(e.x, e.y)]);
                if (win.anchorDrag && e.buttons & Qt.LeftButton) {
                    const p = JSON.parse(canvas.toDoc(e.x, e.y));
                    canvas.preview("path.moveAnchors", win.anchorParams([p[0] - win.anchorDrag.from[0], p[1] - win.anchorDrag.from[1]]));
                }
                if (win.moveFrom && e.buttons & Qt.LeftButton) {
                    const p = JSON.parse(canvas.toDoc(e.x, e.y));
                    canvas.preview("layer.translate", JSON.stringify({ layer: win.activeLayer.id, dx: Math.round(p[0] - win.moveFrom[0]), dy: Math.round(p[1] - win.moveFrom[1]) }));
                }
                if (win.stroke.length > 0 && e.buttons & Qt.LeftButton) win.addStrokePoint(e);
                if (win.tool === "hand" || e.buttons & Qt.MiddleButton) {
                    canvas.panBy(e.x - win.lastPoint.x, e.y - win.lastPoint.y);
                    win.lastPoint = Qt.point(e.x, e.y);
                }
    }
    // `ctl action pointer-press|pointer-move|pointer-release "X,Y[,alt|shift]"`
    function pointerFromArg(arg, buttons) {
        const parts = String(arg).split(",");
        const mods = parts[2] === "alt" ? Qt.AltModifier : parts[2] === "shift" ? Qt.ShiftModifier : 0;
        return { x: Number(parts[0]), y: Number(parts[1]), button: Qt.LeftButton, modifiers: mods, buttons: buttons };
    }
    function finishPen() {
        const pts = penPoints.filter((p, i, a) => i === 0 || Math.hypot(p[0] - a[i - 1][0], p[1] - a[i - 1][1]) > 1);
        penPoints = [];
        if (pts.length >= 3)
            canvas.run("shape.create", JSON.stringify(win.shapeParams({ kind: "path", path: { subpaths: [{ closed: true, knots: pts }] } })));
    }
    function selectTool(id) {
        const i = toolGroups.findIndex(g => g.indexOf(id) >= 0);
        groupPick = Object.assign({}, groupPick, { [i]: id });
        tool = id;
    }
    // A key: the first tool of its group, or the next one when the group is already in hand
    function keyTool(key) { pickTool(toolKeys[key]); }
    function pickTool(id) {
        const i = toolGroups.findIndex(g => g.indexOf(id) >= 0);
        const g = toolGroups[i];
        const next = id === tool && g.length > 1 ? g[(g.indexOf(id) + 1) % g.length] : id;
        groupPick = Object.assign({}, groupPick, { [i]: next });
        tool = next;
    }
    readonly property var toolKeys: ({ V: "move", I: "eyedropper", G: "bucket", U: "rect", T: "text", H: "hand", Z: "zoom", M: "marquee", L: "lasso", W: "wand", C: "crop", B: "brush", E: "eraser", R: "blur", O: "dodge", J: "heal", Y: "history", S: "stamp" })
    // The tools that draw a stroke: the command of the engine each one runs
    readonly property var strokeTools: ({ brush: "paint.stroke", pencil: "paint.pencil", eraser: "paint.stroke", blur: "paint.blur", sharpen: "paint.sharpen",
        smudge: "paint.smudge", dodge: "paint.dodge", burn: "paint.burn", sponge: "paint.sponge", heal: "paint.spotHealing", remove: "paint.remove", quick: "select.quick", history: "paint.historyBrush", stamp: "paint.cloneStamp" })
    readonly property bool painting: strokeTools[tool] !== undefined
    readonly property bool usesColor: shapeTool || tool === "pen" || tool === "text" || tool === "brush" || tool === "pencil" || tool === "bucket" || tool === "gradient"
    // Clone Stamp: the point sampled with Alt+click and the offset it keeps to the strokes that follow (aligned)
    property var stampSource: null
    property var stampOffset: null
    property var stroke: []
    property real brushSize: 24
    property real brushHardness: 0.8
    property real brushOpacity: 1
    property real brushFlow: 1
    property bool shapeFill: true
    property int shapeCornerRadius: 20
    property int shapeSides: 5
    property int shapeStarRatio: 50
    property bool shapeStroke: false
    property int shapeStrokeWidth: 4
    property string brushColor: "#000000"
    // What the painting commands write to: the pixels of the layer in hand, its mask, or an alpha channel (`target` of the engine's commands).
    // The Layers panel sets it with the layer and mask pictures, the Channels panel with a click on a channel.
    property var paintTarget: "pixels"
    // Quick Mask: the selection shown as a red overlay that the painting tools edit; leaving it makes the painted mask the selection
    property bool quickMaskOn: false
    property var targetBeforeQuickMask: "pixels"
    function toggleQuickMask() {
        quickMaskOn = !quickMaskOn;
        if (quickMaskOn) { targetBeforeQuickMask = paintTarget; paintTarget = "quickMask"; } else paintTarget = targetBeforeQuickMask;
        canvas.run("select.editInQuickMaskMode", JSON.stringify({ on: quickMaskOn }));
    }
    function setPaintTarget(t) {
        paintTarget = t;
        canvas.run("channel.target", JSON.stringify({ channel: t === "pixels" ? "composite" : t === "mask" ? "mask" : t.channel }));
    }
    readonly property var targetParams: paintTarget !== "pixels" && (paintTarget !== "mask" || (activeLayer && activeLayer.hasMask)) ? { target: paintTarget } : ({})
    function strokeParams() {
        if (tool === "quick") return JSON.stringify({ points: stroke, size: brushSize, mode: "add", sampleAllLayers: true });
        const p = { layer: activeLayer ? activeLayer.id : 0, points: stroke, size: brushSize, hardness: brushHardness, opacity: Math.max(1, Math.round(brushOpacity * 100)), flow: Math.max(1, Math.round(brushFlow * 100)) };
        if (tool === "eraser") p.erase = true; else if (usesColor) p.color = brushColor;
        Object.assign(p, targetParams);
        if (tool === "stamp" && stampSource && stroke.length > 0) {
            if (stampOffset === null) stampOffset = [stampSource[0] - stroke[0][0], stampSource[1] - stroke[0][1]];
            p.offset = stampOffset;
        }
        return JSON.stringify(p);
    }
    // The rectangular selection in document pixels ({x, y, w, h}) and the one being dragged out (item coordinates), for the outline
    // The edges of the selection (runs in document pixels) for the marching ants
    readonly property var selectionEdges: { try { return canvas.selectionOutline === "" ? [] : JSON.parse(canvas.selectionOutline); } catch (e) { return []; } }
    readonly property var marquee: { try { const b = JSON.parse(canvas.selection); return { x: b[0], y: b[1], w: b[2], h: b[3] }; } catch (e) { return null; } }
    property var drag: null
    property var lasso: []
    property int wandTolerance: 32
    property string bgColor: "#ffffff"
    // Move: pick the layer (or its group) under the pointer before moving, like PhotoCraft's Auto-Select
    property bool autoSelect: true
    property string autoTarget: "layer"
    // Move: where the drag began (document), so the preview moves the layer by the whole distance each time
    property var moveFrom: null
    readonly property var shapeKinds: ({ rect: "rect", rounded: "roundedRect", shapeellipse: "ellipse", triangle: "triangle", star: "star", polygon: "polygon" })
    readonly property var dragTools: ({ text: 1, marquee: 1, ellipse: 1, crop: 1, object: 1, rect: 1, rounded: 1, shapeellipse: 1, triangle: 1, star: 1, polygon: 1 })
    readonly property bool shapeTool: shapeKinds[tool] !== undefined || tool === "line"
    // Text: where the field is open (item and document coordinates) and the size in points
    property var textAt: null
    property int textSize: 48
    property string textFont: "Inter"
    property bool textBold: false
    property bool textItalic: false
    readonly property var fontFamilies: { canvas.layers; try { return JSON.parse(canvas.ask("type.fonts", "{}")).families.map(f => ({ label: f, value: f })); } catch (e) { return []; } }
    function itemRect(m) {
        const a = JSON.parse(canvas.toItem(m.x, m.y)), b = JSON.parse(canvas.toItem(m.x + m.w, m.y + m.h));
        return Qt.rect(a[0], a[1], b[0] - a[0], b[1] - a[1]);
    }
    // Panels fed by read-only commands of the engine; they follow `canvas.layers`, which changes with every refresh
    readonly property var channelList: { canvas.layers; try { const c = JSON.parse(canvas.ask("channel.list", "{}")); return c ? [{ name: c.composite, visible: c.compositeVisible, composite: true }].concat(c.colors, c.alpha.map((a, i) => Object.assign({ alphaIndex: i }, a))) : []; } catch (e) { return []; } }
    readonly property var pathList: { canvas.layers; try { const p = JSON.parse(canvas.ask("path.list", "{}")); return p ? p.paths.map(x => typeof x === "string" ? { name: x } : x) : []; } catch (e) { return []; } }
    readonly property var historyState: { try { return JSON.parse(canvas.history); } catch (e) { return { names: [], applied: 0 }; } }
    readonly property var swatchGroups: { canvas.layers; try { return JSON.parse(canvas.ask("swatches.list", "{}")).groups; } catch (e) { return []; } }
    // The sliders of each adjustment (the parameters of layer.setAdjustment); `index` picks one value of a list
    readonly property var adjSchema: ({
        levels: [{ key: "inBlack", label: "Input black", min: 0, max: 253 }, { key: "gamma", label: "Gamma", min: 0.1, max: 9.99, decimals: 2 }, { key: "inWhite", label: "Input white", min: 2, max: 255 },
            { key: "outBlack", label: "Output black", min: 0, max: 255 }, { key: "outWhite", label: "Output white", min: 0, max: 255 }],
        hueSaturation: [{ key: "hue", label: "Hue", min: -180, max: 180 }, { key: "saturation", label: "Saturation", min: -100, max: 100 }, { key: "lightness", label: "Lightness", min: -100, max: 100 }],
        brightnessContrast: [{ key: "brightness", label: "Brightness", min: -150, max: 150 }, { key: "contrast", label: "Contrast", min: -50, max: 100 }],
        vibrance: [{ key: "vibrance", label: "Vibrance", min: -100, max: 100 }, { key: "saturation", label: "Saturation", min: -100, max: 100 }],
        exposure: [{ key: "exposure", label: "Exposure", min: -20, max: 20, decimals: 2 }, { key: "offset", label: "Offset", min: -0.5, max: 0.5, decimals: 3 }, { key: "gamma", label: "Gamma", min: 0.01, max: 9.99, decimals: 2 }],
        threshold: [{ key: "level", label: "Threshold level", min: 1, max: 255 }],
        posterize: [{ key: "levels", label: "Levels", min: 2, max: 255 }],
        photoFilter: [{ key: "density", label: "Density", min: 1, max: 100 }],
        blackWhite: [{ key: "reds", label: "Reds", min: -200, max: 300 }, { key: "yellows", label: "Yellows", min: -200, max: 300 }, { key: "greens", label: "Greens", min: -200, max: 300 },
            { key: "cyans", label: "Cyans", min: -200, max: 300 }, { key: "blues", label: "Blues", min: -200, max: 300 }, { key: "magentas", label: "Magentas", min: -200, max: 300 }],
        colorBalance: ["shadows", "midtones", "highlights"].reduce((a, k) => a.concat(["Cyan - Red", "Magenta - Green", "Yellow - Blue"].map((l, i) => ({ key: k, index: i, label: Fili.tr(k[0].toUpperCase() + k.slice(1)) + " · " + l, min: -100, max: 100 }))), [])
    })
    // Selective Color works on one range of colours at a time, Channel Mixer on one output channel: the sliders show that row
    property string selRange: "reds"
    property string mixOut: "red"
    readonly property var selRanges: ["reds", "yellows", "greens", "cyans", "blues", "magentas", "whites", "neutrals", "blacks"].map(r => ({ label: Fili.tr(r[0].toUpperCase() + r.slice(1)), value: r }))
    readonly property var colorLooks: ["warm", "cool", "tealOrange", "bleachBypass", "fadedFilm", "dayForNight", "monoContrast", "crossProcess"].map(r => ({ label: Fili.tr(r), value: r }))
    readonly property bool mixMono: adjustment !== null && adjustment.kind === "channelMixer" && adjustment.params.monochrome === true
    readonly property var adjustmentSliders: {
        if (!adjustment || curvesShown) return [];
        if (adjustment.kind === "selectiveColor") return ["Cyan", "Magenta", "Yellow", "Black"].map((l, i) => ({ key: selRange, index: i, label: Fili.tr(l), min: -100, max: 100 }));
        if (adjustment.kind === "channelMixer") {
            const key = mixMono ? "red" : mixOut;
            return ["Red", "Green", "Blue", "Constant"].map((l, i) => ({ key: key, writeKey: mixMono ? "gray" : key, index: i, label: Fili.tr(l), min: -200, max: 200 }));
        }
        return adjSchema[adjustment.kind] ?? [];
    }
    // A kind that has its own controls (sliders, curve, gradient, look): the Properties panel shows them instead of the layer's
    readonly property bool adjustmentPanel: adjustment !== null && (curvesShown || adjustmentSliders.length > 0 || adjustment.kind === "gradientMap" || adjustment.kind === "colorLookup")
    function setAdjustment(params) { if (activeLayer) canvas.run("layer.setAdjustment", JSON.stringify(Object.assign({ layer: activeLayer.id }, params))); }
    function adjustmentParams(row, v) {
        const p = { layer: activeLayer.id }, wk = row.writeKey ?? row.key;
        if (row.index !== undefined) { const a = adjustment.params[row.key].slice(); a[row.index] = v; p[wk] = a; } else p[wk] = v;
        if (adjustment.kind === "selectiveColor" && row.index !== undefined) {
            // Selective Color takes the range by name and the four values by ink
            delete p[wk];
            p.colors = row.key;
            p[["cyan", "magenta", "yellow", "black"][row.index]] = v;
        }
        return JSON.stringify(p);
    }
    // Size of the document in pixels, from its info line "W × H · n layers"
    readonly property var docSize: { const m = /^(\d+) × (\d+)/.exec(canvas.info); return m ? { w: Number(m[1]), h: Number(m[2]) } : { w: 0, h: 0 }; }
    // Direct Selection: the anchor points of the shape layer in hand, and the one being dragged ({sp, k, from} in document pixels)
    readonly property var shapeAnchors: {
        canvas.layers;
        if (tool !== "direct" || !activeLayer) return [];
        try {
            const info = JSON.parse(canvas.ask("shape.info", JSON.stringify({ layer: activeLayer.id })));
            const out = [];
            info.path.subpaths.forEach((sp, i) => sp.knots.forEach((k, j) => { const a = Array.isArray(k) ? k : k.anchor; out.push({ sp: i, k: j, x: a[0], y: a[1] }); }));
            return out;
        } catch (e) { return []; }
    }
    // Type layer in hand: its text, character and paragraph attributes from `type.info`, edited with `type.setStyle`
    readonly property var typeInfo: {
        canvas.layers;
        if (!activeLayer || activeLayer.kind !== "Type") return null;
        try { return JSON.parse(canvas.ask("type.info", JSON.stringify({ layer: activeLayer.id }))); } catch (e) { return null; }
    }
    readonly property var typeStyle: typeInfo && typeInfo.runs && typeInfo.runs.length > 0 ? typeInfo.runs[0].style : null
    readonly property var typePara: typeInfo && typeInfo.paragraphs && typeInfo.paragraphs.length > 0 ? typeInfo.paragraphs[0].style : null
    function setType(params) { if (activeLayer) canvas.run("type.setStyle", JSON.stringify(Object.assign({ layer: activeLayer.id }, params))); }
    function colorHex(c) {
        if (typeof c === "string") return c;
        if (c && c.c) { const h = v => ("0" + Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)).slice(-2); return "#" + h(c.c[0]) + h(c.c[1]) + h(c.c[2]); }
        return "transparent";
    }
    // The shape layer a type layer follows with "Type on Path": the first one under it in the Layers panel, else any
    function pathShapeLayer() {
        const i = layerList.findIndex(l => activeLayer && l.id === activeLayer.id);
        return layerList.slice(Math.max(i, 0)).find(l => l.kind === "Shape") ?? layerList.find(l => l.kind === "Shape") ?? null;
    }
    // A labelled slider row of the Properties panel: value in `from`..`to`, applied (`committed(n)`) when the thumb is released
    component PropSlider: Item {
        id: row
        property string label
        property real from: 0
        property real to: 100
        property real current: 0
        property string unit: ""
        signal committed(int n)
        width: parent ? parent.width : 0
        height: 26
        Text { id: rowLabel; width: 76; anchors { left: parent.left; verticalCenter: parent.verticalCenter } text: row.label; elide: Text.ElideRight; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.muted }
        Text { id: rowValue; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 56; horizontalAlignment: Text.AlignRight; text: Math.round(rowSlider.dragging ? row.from + rowSlider.value * (row.to - row.from) : row.current) + row.unit; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
        FiliSlider {
            id: rowSlider
            anchors { left: rowLabel.right; right: rowValue.left; rightMargin: FiliTheme.space3; verticalCenter: parent.verticalCenter }
            Binding on value { when: !rowSlider.dragging; value: Math.max(0, Math.min(1, (row.current - row.from) / (row.to - row.from))) }
            onMoved: v => value = v
            onReleased: row.committed(Math.round(row.from + value * (row.to - row.from)))
        }
    }
    // Shape layer in hand: its fill, outline and live geometry (rounded radius, polygon sides, star ratio) from `shape.info`, edited with `shape.edit`
    readonly property var shapeInfo: {
        canvas.layers;
        if (!activeLayer || activeLayer.kind !== "Shape") return null;
        try { return JSON.parse(canvas.ask("shape.info", JSON.stringify({ layer: activeLayer.id }))); } catch (e) { return null; }
    }
    readonly property var shapeLive: shapeInfo && shapeInfo.live ? shapeInfo.live : null
    function liveValue(camel, snake, fallback) { const l = shapeLive; return l ? (l[camel] ?? l[snake] ?? fallback) : fallback; }
    readonly property real shapeRadius: shapeLive && shapeLive.radii ? Math.max.apply(null, shapeLive.radii) : liveValue("cornerRadius", "corner_radius", 0)
    readonly property bool shapeHasRadius: shapeInfo !== null && (shapeInfo.kind === "rect" || shapeInfo.kind === "roundedRect" || shapeInfo.kind === "polygon" || shapeInfo.kind === "star" || shapeInfo.kind === "triangle")
    readonly property bool shapeHasSides: shapeInfo !== null && (shapeInfo.kind === "polygon" || shapeInfo.kind === "star")
    function shapeSolid(f) { return typeof f === "string" ? f : "transparent"; }
    function editShape(params) { if (activeLayer) canvas.run("shape.edit", JSON.stringify(Object.assign({ layer: activeLayer.id }, params))); }
    function shapeRadiusParams(v) {
        if (shapeLive && shapeLive.radii) return { radius: v };
        return { cornerRadius: v };
    }
    property var anchorDrag: null
    function anchorParams(move) { return JSON.stringify({ name: "layer", layer: activeLayer.id, anchors: [[anchorDrag.sp, anchorDrag.k]], move: move }); }
    // Gradients and patterns of the engine; the gradient tool and the paint bucket use the ones picked in the panels
    readonly property var gradientGroups: { canvas.layers; try { return JSON.parse(canvas.ask("gradient.presets.list", "{}")).groups; } catch (e) { return []; } }
    readonly property var patternList: { canvas.layers; try { return JSON.parse(canvas.ask("pattern.list", "{}")); } catch (e) { return []; } }
    property var currentGradient: ({ name: "Foreground to Background", stops: [[0, "foreground"], [1, "background"]], transparency: [] })
    property string currentPattern: ""
    property bool bucketPattern: false
    function stopColor(c) { return c === "foreground" ? brushColor : c === "background" ? bgColor : c; }
    property var penPoints: []
    property string tipText: ""
    function showTip(item, text) { tipText = text; }
    function hideTip(item) { tipText = ""; }
    // The blend modes of the layer menu, in Photoshop order (the engine reads the labels)
    readonly property var blendModes: ["Normal", "Dissolve", "Darken", "Multiply", "Color Burn", "Linear Burn", "Darker Color", "Lighten", "Screen", "Color Dodge", "Linear Dodge (Add)", "Lighter Color", "Overlay", "Soft Light", "Hard Light", "Vivid Light", "Linear Light", "Pin Light", "Hard Mix", "Difference", "Exclusion", "Subtract", "Divide", "Hue", "Saturation", "Color", "Luminosity"].map(n => ({ label: Fili.tr(n), value: n }))
    // The open documents (tabs): the engine's `session.inspect`, re-read whenever the document list or a revision changes
    readonly property var sessionInfo: { canvas.layers; try { return JSON.parse(canvas.ask("session.inspect", "{}")) || { active: 0, documents: [] }; } catch (e) { return { active: 0, documents: [] }; } }
    readonly property var activeDocument: sessionInfo.documents && sessionInfo.documents.length > sessionInfo.active ? sessionInfo.documents[sessionInfo.active] : null
    property var recentFiles: []
    function refreshRecent() { try { recentFiles = JSON.parse(Fili.recentFiles()); } catch (e) { recentFiles = []; } }
    function openFile(path) { canvas.open("file://" + path); refreshRecent(); canvas.zoomFit(); }
    function activateDocument(i) { canvas.run("document.activate", JSON.stringify({ document: i })); canvas.zoomFit(); }
    // Copies a layer into another open document (the tab it was dropped on), or into a new one
    function copyLayerToDocument(layer, document) { runCommand("layer.copyToDocument", { document: document, layers: [layer], source: sessionInfo.active }); canvas.zoomFit(); }
    function closeDocument(i) {
        if (i !== undefined && i !== sessionInfo.active) canvas.run("document.activate", JSON.stringify({ document: i }));
        canvas.run("file.close", JSON.stringify({ save: "discard" }));
        if (canvas.loaded) canvas.zoomFit();
    }
    // Save: replaces the file the document came from (after a question), or asks for a name when it has none
    function saveDocument() {
        const d = activeDocument;
        if (!d) return;
        if (d.path) saveConfirm.open(); else saveDialog.open();
    }
    // Export As…: a format, a quality and a scale, kept as named presets of the engine (`file.export.presets.*`)
    property string exportFormat: "png"
    property int exportQuality: 85
    property int exportScale: 100
    property string exportPresetName: ""
    readonly property var exportPresets: { canvas.layers; exportPresetsRevision; try { return JSON.parse(canvas.ask("file.export.presets.list", "{}")).presets.map(p => ({ name: p.name, settings: p.settings ?? p })); } catch (e) { return []; } }
    property int exportPresetsRevision: 0
    function applyExportPreset(name) {
        const p = exportPresets.find(x => x.name === name);
        if (!p) return;
        exportPresetName = name;
        const st = p.settings;
        if (st.format) exportFormat = st.format === "jpeg" ? "jpg" : st.format;
        if (st.quality !== undefined) exportQuality = st.quality;
        if (st.scale !== undefined) exportScale = st.scale;
    }
    function saveExportPreset(name) {
        if (name === "") return;
        canvas.ask("file.export.presets.save", JSON.stringify({ name: name, settings: { format: exportFormat, quality: exportQuality, scale: exportScale } }));
        exportPresetName = name;
        exportPresetsRevision++;
    }
    function deleteExportPreset(name) { canvas.ask("file.export.presets.delete", JSON.stringify({ name: name })); exportPresetName = ""; exportPresetsRevision++; }
    function exportTo(path) {
        if (exportFormat === "tif") runCommand("file.saveACopy", { path: path });
        else runCommand("file.export.saveForWebLegacy", { path: path, format: exportFormat === "jpg" ? "jpeg" : exportFormat === "webp" ? "webp" : "png24", quality: exportQuality, percent: exportScale });
    }
    // Select and Mask: the edge of the selection refined with sliders and a live outline; the result stays the selection or becomes a layer mask
    property var smValues: ({ radius: 0, smooth: 0, feather: 0, contrast: 0, shiftEdge: 0 })
    property bool smToMask: false
    readonly property var smSliders: [{ key: "radius", label: "Radius (px)", min: 0, max: 250 }, { key: "smooth", label: "Smooth", min: 0, max: 100 }, { key: "feather", label: "Feather (px)", min: 0, max: 250 },
        { key: "contrast", label: "Contrast (%)", min: 0, max: 100 }, { key: "shiftEdge", label: "Shift edge (%)", min: -100, max: 100 }]
    function openSelectMask() { smValues = { radius: 0, smooth: 0, feather: 0, contrast: 0, shiftEdge: 0 }; smToMask = false; selectMaskDialog.open(); }
    function smPreview() { canvas.previewSelection("select.refineEdge", JSON.stringify(smValues)); }
    // Camera Raw filter: develop sliders in panels, previewed live; OK applies `filter.cameraRaw`
    property var rawValues: ({})
    property string rawPanel: "Basic"
    property string rawHsl: "hslHue"
    readonly property var rawPanels: ["Basic", "Curve", "HSL", "Color Grading", "Detail", "Effects", "Calibration"].map(n => ({ label: Fili.tr(n), value: n }))
    readonly property var rawColors: ["Red", "Orange", "Yellow", "Green", "Aqua", "Blue", "Purple", "Magenta"]
    function rawItem(key, label, min, max, extra) { return Object.assign({ key: key, label: label, min: min, max: max }, extra || {}); }
    readonly property var rawItemsList: {
        const I = rawItem;
        if (rawPanel === "Basic") return [I("temperature", "Temperature", -100, 100), I("tint", "Tint", -100, 100), I("exposure", "Exposure", -5, 5, { scale: 100 }), I("contrast", "Contrast", -100, 100),
            I("highlights", "Highlights", -100, 100), I("shadows", "Shadows", -100, 100), I("whites", "Whites", -100, 100), I("blacks", "Blacks", -100, 100), I("texture", "Texture", -100, 100),
            I("clarity", "Clarity", -100, 100), I("dehaze", "Dehaze", -100, 100), I("vibrance", "Vibrance", -100, 100), I("saturation", "Saturation", -100, 100)];
        if (rawPanel === "Curve") return [I("curveHighlights", "Highlights", -100, 100), I("curveLights", "Lights", -100, 100), I("curveDarks", "Darks", -100, 100), I("curveShadows", "Shadows", -100, 100)];
        if (rawPanel === "HSL") return rawColors.map((c, i) => I(rawHsl, c, rawHsl === "hslHue" ? -100 : -100, 100, { index: i, len: 8 }));
        if (rawPanel === "Color Grading") {
            const out = [];
            [["gradeShadows", "Shadows"], ["gradeMidtones", "Midtones"], ["gradeHighlights", "Highlights"], ["gradeGlobal", "Global"]].forEach(g => {
                out.push(I(g[0], g[1] + " · " + "Hue", 0, 360, { sub: "hue" }), I(g[0], g[1] + " · " + "Saturation", 0, 100, { sub: "sat" }), I(g[0], g[1] + " · " + "Luminance", -100, 100, { sub: "lum" }));
            });
            out.push(I("gradeBlending", "Blending", 0, 100, { def: 50 }), I("gradeBalance", "Balance", -100, 100));
            return out;
        }
        if (rawPanel === "Detail") return [I("sharpenAmount", "Sharpening", 0, 150), I("sharpenRadius", "Radius", 0.5, 3, { scale: 10, def: 1 }), I("sharpenDetail", "Detail", 0, 100, { def: 25 }), I("sharpenMasking", "Masking", 0, 100),
            I("noiseLuminance", "Noise reduction", 0, 100), I("noiseLuminanceDetail", "Noise detail", 0, 100, { def: 50 }), I("noiseColor", "Color noise", 0, 100), I("noiseColorDetail", "Color noise detail", 0, 100, { def: 50 })];
        if (rawPanel === "Effects") return [I("grainAmount", "Grain", 0, 100), I("grainSize", "Grain size", 0, 100, { def: 25 }), I("grainRoughness", "Grain roughness", 0, 100, { def: 50 }),
            I("vignetteAmount", "Vignette", -100, 100), I("vignetteMidpoint", "Midpoint", 0, 100, { def: 50 }), I("vignetteRoundness", "Roundness", -100, 100), I("vignetteFeather", "Feather", 0, 100, { def: 50 }), I("vignetteHighlights", "Highlights", 0, 100)];
        return [I("shadowTint", "Shadows tint", -100, 100)].concat(["Red", "Green", "Blue"].map((c, i) => I("calibrationHue", c + " primary hue", -100, 100, { index: i, len: 3 })), ["Red", "Green", "Blue"].map((c, i) => I("calibrationSat", c + " primary saturation", -100, 100, { index: i, len: 3 })));
    }
    // The value of a slider in the settings so far, and the settings with it changed
    function rawGet(it) {
        const v = rawValues[it.key], d = it.def ?? 0;
        if (it.index !== undefined) return v ? v[it.index] : d;
        if (it.sub) return v && v[it.sub] !== undefined ? v[it.sub] : d;
        return v !== undefined ? v : d;
    }
    function rawPut(it, n) {
        const v = Object.assign({}, rawValues), val = n / (it.scale ?? 1);
        if (it.index !== undefined) { const a = rawValues[it.key] ? rawValues[it.key].slice() : new Array(it.len).fill(0); a[it.index] = val; v[it.key] = a; }
        else if (it.sub) { const o = Object.assign({ hue: 0, sat: 0, lum: 0 }, rawValues[it.key] || {}); o[it.sub] = val; v[it.key] = o; }
        else v[it.key] = val;
        rawValues = v;
        rawPreview();
    }
    // Set when the dialog edits the Camera Raw smart filter of a smart object ({ layer, index }) instead of making a new one
    property var rawTarget: null
    function openRaw() { rawTarget = null; rawValues = {}; rawPanel = "Basic"; rawDialog.open(); }
    function openRawFilter(layer, index) { rawTarget = { layer: layer.id, index: index }; rawValues = Object.assign({}, layer.smartFilters[index].params || {}); delete rawValues["__atnDescriptor"]; rawPanel = "Basic"; rawDialog.open(); }
    function rawPreview() { if (!rawTarget) canvas.preview("filter.cameraRaw", JSON.stringify(rawValues)); }
    // Warp: a preset shape and its bend (`edit.transform.warp`; on a type layer it sets the Warp Text)
    readonly property var warpStyles: ["arc", "arcLower", "arcUpper", "arch", "bulge", "shellLower", "shellUpper", "flag", "wave", "fish", "rise", "fisheye", "inflate", "squeeze", "twist", "cylinder"].map(n => ({ label: Fili.tr(n.charAt(0).toUpperCase() + n.slice(1).replace(/([A-Z])/g, " $1")), value: n }))
    function openWarp() {
        paramSpec = { cmd: "edit.transform.warp", title: "Warp", fields: [{ key: "bend", label: "Bend (%)", value: 50 }, { key: "hDistort", label: "Horizontal distortion (%)", value: 0 }, { key: "vDistort", label: "Vertical distortion (%)", value: 0 }], extra: {} };
        paramValues = ["50", "0", "0"];
        paramUseFg = false; paramUseGradient = false; paramUsePattern = false;
        paramSelects = [{ key: "style", label: "Style", options: warpStyles, value: "arc" }];
        paramSelectValues = ["arc"];
        paramDialog.open();
    }
    // Layer styles: the parameters of each effect the editor shows. `path` reads the value in the effect data of `layer.layerStyle` (dots go
    // into sub-objects), `scale` turns it into the unit the command takes; `def` is used when the effect does not have it.
    readonly property var effectSpecs: ({
        "Drop Shadow": { contour: true, cmd: "dropShadow", variant: "DropShadow", color: "color", fields: [
            { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 75 }, { key: "angle", label: "Angle (°)", path: "angle", def: 120 },
            { key: "distance", label: "Distance (px)", path: "distance", def: 5 }, { key: "spread", label: "Spread (%)", path: "spread", def: 0 },
            { key: "size", label: "Size (px)", path: "size", def: 5 }, { key: "noise", label: "Noise (%)", path: "noise", def: 0 }] },
        "Inner Shadow": { contour: true, cmd: "innerShadow", variant: "InnerShadow", color: "color", fields: [
            { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 75 }, { key: "angle", label: "Angle (°)", path: "angle", def: 120 },
            { key: "distance", label: "Distance (px)", path: "distance", def: 5 }, { key: "choke", label: "Choke (%)", path: "spread", def: 0 },
            { key: "size", label: "Size (px)", path: "size", def: 5 }, { key: "noise", label: "Noise (%)", path: "noise", def: 0 }] },
        "Outer Glow": { contour: true, cmd: "outerGlow", variant: "OuterGlow", color: "color", fields: [
            { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 35 }, { key: "spread", label: "Spread (%)", path: "spread", def: 0 },
            { key: "size", label: "Size (px)", path: "size", def: 7 }, { key: "range", label: "Range (%)", path: "range", def: 50 }, { key: "noise", label: "Noise (%)", path: "noise", def: 0 }] },
        "Inner Glow": { contour: true, cmd: "innerGlow", variant: "InnerGlow", color: "color", fields: [
            { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 75 }, { key: "choke", label: "Choke (%)", path: "spread", def: 0 },
            { key: "size", label: "Size (px)", path: "size", def: 5 }, { key: "range", label: "Range (%)", path: "range", def: 50 }, { key: "noise", label: "Noise (%)", path: "noise", def: 0 }] },
        "Stroke": { cmd: "stroke", variant: "Stroke", color: "color", fields: [
            { key: "size", label: "Size (px)", path: "size", def: 3 }, { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 100 }] },
        "Color Overlay": { cmd: "colorOverlay", variant: "ColorOverlay", color: "color", fields: [
            { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 100 }] },
        "Gradient Overlay": { cmd: "gradientOverlay", variant: "GradientOverlay", gradient: true, fields: [
            { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 100 }, { key: "angle", label: "Angle (°)", path: "gradient.angle", def: 90 },
            { key: "scale", label: "Scale (%)", path: "gradient.scale", scale: 100, def: 100 }] },
        "Satin": { cmd: "satin", variant: "Satin", color: "color", contour: true, fields: [
            { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 50 }, { key: "angle", label: "Angle (°)", path: "angle", def: 19 },
            { key: "distance", label: "Distance (px)", path: "distance", def: 11 }, { key: "size", label: "Size (px)", path: "size", def: 14 }] },
        "Pattern Overlay": { cmd: "patternOverlay", variant: "PatternOverlay", pattern: true, fields: [
            { key: "opacity", label: "Opacity (%)", path: "common.opacity", scale: 100, def: 100 }, { key: "scale", label: "Scale (%)", path: "scale", scale: 100, def: 100 }, { key: "angle", label: "Angle (°)", path: "angle", def: 0 }] },
        "Bevel & Emboss": { cmd: "bevelEmboss", variant: "BevelEmboss", fields: [
            { key: "depth", label: "Depth (%)", path: "depth", def: 100 }, { key: "size", label: "Size (px)", path: "size", def: 5 }, { key: "soften", label: "Soften (px)", path: "soften", def: 0 },
            { key: "angle", label: "Angle (°)", path: "angle", def: 120 }, { key: "altitude", label: "Altitude (°)", path: "altitude", def: 30 }] }
    })
    readonly property var contourNames: ["Linear", "Cone", "Cone - Inverted", "Cove - Deep", "Cove - Shallow", "Gaussian", "Half Round", "Ring", "Ring - Double", "Rolling Slope - Descending", "Rounded Steps", "Sawtooth 1"].map(n => ({ label: n, value: n }))
    function effectString(data, path, def) {
        let v = data;
        path.split(".").forEach(k => { v = v !== undefined && v !== null ? v[k] : undefined; });
        return typeof v === "string" ? v : def;
    }
    function effectValue(data, f) {
        let v = data;
        f.path.split(".").forEach(k => { v = v !== undefined && v !== null ? v[k] : undefined; });
        if (typeof v !== "number") return f.def;
        return Math.round(v * (f.scale ?? 1) * 100) / 100;
    }
    // Opens the editor of effect `index` of a layer: the dialog of the parameters, filled from the effect
    property var effectTarget: null
    function editEffect(layer, index) {
        const items = layer.effects ? layer.effects.items : [], name = items[index] ? items[index].kind : "";
        const spec = effectSpecs[name];
        if (!spec) return;
        const entry = layer.effects.data[index], data = entry ? entry[spec.variant] : null;
        effectTarget = layer.id;
        paramSpec = { cmd: "layer.layerStyle." + spec.cmd, title: "Layer Style: " + name, fields: spec.fields.map(f => ({ key: f.key, label: f.label, value: data ? effectValue(data, f) : f.def })), extra: { layer: layer.id }, colorKey: spec.color ?? "" };
        paramValues = paramSpec.fields.map(f => String(f.value));
        paramUseFg = false;
        const sels = [{ key: "blend", label: "Blend mode", options: blendModes, value: data ? effectString(data, "common.blend", "Normal") : "Normal" }];
        if (spec.contour) sels.push({ key: "contour", label: "Contour", options: contourNames, value: data ? effectString(data, "contour", "Linear") : "Linear" });
        paramSelects = sels;
        paramSelectValues = sels.map(x => x.value);
        paramSpec.gradientKey = spec.gradient ? "gradient" : "";
        paramSpec.patternKey = spec.pattern ? "pattern" : "";
        paramDialog.open();
    }
    // Smart filters under a smart object: the filter's name (the last word of its command), its numbers in `params`
    function filterName(f) { const w = String(f.command).split(".").pop(); return w.charAt(0).toUpperCase() + w.slice(1).replace(/([A-Z])/g, " $1"); }
    function editSmartFilter(layer, index) {
        const f = layer.smartFilters[index], params = f.params || {};
        if (f.command === "filter.cameraRaw") { openRawFilter(layer, index); return; }
        const fields = Object.keys(params).filter(k => typeof params[k] === "number").map(k => ({ key: k, label: k.replace(/([A-Z])/g, " $1").replace(/^./, c => c.toUpperCase()), value: params[k] }));
        if (fields.length === 0) return;
        paramSpec = { cmd: "layer.smartFilter.setParams", title: "Smart Filter: " + filterName(f), fields: fields, extra: { layer: layer.id, index: index }, wrap: "params" };
        paramValues = fields.map(x => String(x.value));
        paramUseFg = false; paramSelects = []; paramSelectValues = []; paramUseGradient = false; paramUsePattern = false;
        paramDialog.open();
    }
    // The eye of an effect row: switches that effect on or off
    function toggleEffect(layer, index) {
        const items = layer.effects.items, spec = effectSpecs[items[index].kind];
        if (spec) runCommand("layer.layerStyle." + spec.cmd, { layer: layer.id, enabled: items[index].enabled === false });
    }
    property bool paramUseFg: false
    property bool paramUseGradient: false
    property bool paramUsePattern: false
    property var paramSelects: []
    property var paramSelectValues: []
    Component { id: gradientStopComponent; GradientStop {} }
    // BEGIN generated dialogs
    readonly property var dialogSpecs: {"file-new": {"cmd": "file.new", "title": "New Document", "fields": [{"key": "width", "label": "Width (px)", "value": 1920}, {"key": "height", "label": "Height (px)", "value": 1080}], "extra": {}}, "edit-stroke": {"cmd": "edit.stroke", "title": "Stroke the selection", "fields": [{"key": "width", "label": "Width (px)", "value": 3}], "extra": {"color": "$fg"}}, "image-size": {"cmd": "image.imageSize", "title": "Image Size", "fields": [{"key": "width", "label": "Width (px)", "value": "@w"}, {"key": "height", "label": "Height (px)", "value": "@h"}], "extra": {}}, "image-canvas-size": {"cmd": "image.canvasSize", "title": "Canvas Size", "fields": [{"key": "width", "label": "Width (px)", "value": "@w"}, {"key": "height", "label": "Height (px)", "value": "@h"}], "extra": {}}, "layer-style-stroke": {"cmd": "layer.layerStyle.stroke", "title": "Layer Style: Stroke", "fields": [{"key": "size", "label": "Size (px)", "value": 3}], "extra": {"color": "$fg"}}, "select-border": {"cmd": "select.modify.border", "title": "Border Selection", "fields": [{"key": "radius", "label": "Width (px)", "value": 5}], "extra": {}}, "select-smooth": {"cmd": "select.modify.smooth", "title": "Smooth Selection", "fields": [{"key": "radius", "label": "Radius (px)", "value": 5}], "extra": {}}, "select-expand": {"cmd": "select.modify.expand", "title": "Expand Selection", "fields": [{"key": "radius", "label": "By (px)", "value": 5}], "extra": {}}, "select-contract": {"cmd": "select.modify.contract", "title": "Contract Selection", "fields": [{"key": "radius", "label": "By (px)", "value": 5}], "extra": {}}, "select-feather": {"cmd": "select.modify.feather", "title": "Feather Selection", "fields": [{"key": "radius", "label": "Radius (px)", "value": 5}], "extra": {}}, "select-color-range": {"cmd": "select.colorRange", "title": "Color Range", "fields": [{"key": "fuzziness", "label": "Fuzziness", "value": 40}], "extra": {"select": "sampledColors", "color": "$fg"}}, "edit-transform-numeric": {"cmd": "edit.transform", "title": "Free Transform", "fields": [{"key": "scaleX", "label": "Scale X (%)", "value": 100}, {"key": "scaleY", "label": "Scale Y (%)", "value": 100}, {"key": "rotate", "label": "Rotate (°)", "value": 0}, {"key": "dx", "label": "Move X (px)", "value": 0}, {"key": "dy", "label": "Move Y (px)", "value": 0}], "extra": {}}, "filter-gaussian-blur": {"cmd": "filter.blur.gaussianBlur", "title": "Gaussian Blur", "fields": [{"key": "radius", "label": "Radius (px)", "value": 5}], "extra": {}}, "filter-box-blur": {"cmd": "filter.blur.boxBlur", "title": "Box Blur", "fields": [{"key": "radius", "label": "Radius (px)", "value": 5}], "extra": {}}, "filter-motion-blur": {"cmd": "filter.blur.motionBlur", "title": "Motion Blur", "fields": [{"key": "angle", "label": "Angle (°)", "value": 0}, {"key": "distance", "label": "Distance (px)", "value": 20}], "extra": {}}, "filter-surface-blur": {"cmd": "filter.blur.surfaceBlur", "title": "Surface Blur", "fields": [{"key": "radius", "label": "Radius (px)", "value": 5}, {"key": "threshold", "label": "Threshold", "value": 15}], "extra": {}}, "filter-unsharp-mask": {"cmd": "filter.sharpen.unsharpMask", "title": "Unsharp Mask", "fields": [{"key": "amount", "label": "Amount (%)", "value": 80}, {"key": "radius", "label": "Radius (px)", "value": 1}, {"key": "threshold", "label": "Threshold", "value": 0}], "extra": {}}, "filter-smart-sharpen": {"cmd": "filter.sharpen.smartSharpen", "title": "Smart Sharpen", "fields": [{"key": "amount", "label": "Amount (%)", "value": 100}, {"key": "radius", "label": "Radius (px)", "value": 1}, {"key": "reduceNoise", "label": "Reduce noise (%)", "value": 10}], "extra": {}}, "filter-add-noise": {"cmd": "filter.noise.addNoise", "title": "Add Noise", "fields": [{"key": "amount", "label": "Amount (%)", "value": 12.5}], "extra": {}}, "filter-median": {"cmd": "filter.noise.median", "title": "Median", "fields": [{"key": "radius", "label": "Radius (px)", "value": 2}], "extra": {}}, "filter-emboss": {"cmd": "filter.stylize.emboss", "title": "Emboss", "fields": [{"key": "angle", "label": "Angle (°)", "value": 135}, {"key": "height", "label": "Height (px)", "value": 3}, {"key": "amount", "label": "Amount (%)", "value": 100}], "extra": {}}, "filter-high-pass": {"cmd": "filter.other.highPass", "title": "High Pass", "fields": [{"key": "radius", "label": "Radius (px)", "value": 10}], "extra": {}}, "filter-offset": {"cmd": "filter.other.offset", "title": "Offset", "fields": [{"key": "horizontal", "label": "Horizontal (px)", "value": 0}, {"key": "vertical", "label": "Vertical (px)", "value": 0}], "extra": {"undefinedAreas": "wrap"}}}
    // END generated dialogs
    // BEGIN generated helpers
    function runCommand(cmd, params) { canvas.run(cmd, JSON.stringify(params)); }
    // A command with a few numbers to ask for: the dialog is filled from the spec, "@w" and "@h" are the size of the image
    property var paramSpec: null
    property var paramValues: []
    function openParams(action) {
        const spec = dialogSpecs[action];
        paramSpec = spec;
        paramUseFg = false;
        paramSelects = [];
        paramSelectValues = [];
        paramUseGradient = false;
        paramUsePattern = false;
        paramValues = spec.fields.map(f => String(f.value === "@w" ? docSize.w : f.value === "@h" ? docSize.h : f.value));
        paramDialog.open();
    }
    function applyParams() {
        const p = Object.assign({}, paramSpec.extra);
        paramSpec.fields.forEach((f, i) => { const v = Number(paramValues[i].replace(",", ".")); if (!isNaN(v)) p[f.key] = v; });
        if (p.color === "$fg") p.color = brushColor;
        if (paramSpec.colorKey && paramUseFg) p[paramSpec.colorKey] = brushColor;
        paramSelects.forEach((sel, i) => { if (paramSelectValues[i] !== undefined && paramSelectValues[i] !== "") p[sel.key] = paramSelectValues[i]; });
        if (paramSpec.gradientKey && paramUseGradient) { p.stops = currentGradient.stops.map(st => [st[0], stopColor(st[1])]); delete p.from; delete p.to; }
        if (paramSpec.patternKey && paramUsePattern && currentPattern !== "") p.pattern = currentPattern;
        if (paramSpec.wrap) { const w = {}; paramSpec.fields.forEach(f => { if (p[f.key] !== undefined) { w[f.key] = p[f.key]; delete p[f.key]; } }); p[paramSpec.wrap] = w; }
        runCommand(paramSpec.cmd, p);
    }
    // END generated helpers
    function setLayer(id, props) { canvas.run("layer.setProps", JSON.stringify(Object.assign({ layer: id }, props))); }
    function zoomStep(factor) { canvas.zoomAt(factor, canvas.width / 2, canvas.height / 2); }

    FileDialog {
        id: replaceContentsDialog
        title: Fili.tr("Replace Contents")
        onAccepted: win.runCommand("layer.smartObjects.replaceContents", { path: decodeURIComponent(selectedFile.toString().replace("file://", "")) })
    }
    FileDialog {
        id: exportContentsDialog
        title: Fili.tr("Export Contents")
        fileMode: FileDialog.SaveFile
        onAccepted: win.runCommand("layer.smartObjects.exportContents", { path: decodeURIComponent(selectedFile.toString().replace("file://", "")) })
    }
    // Colour picker dialog: the swatches of the library and a hex field; `colorPickApply(hex)` receives the choice
    property var colorPickApply: null
    property string colorPickValue: "#000000"
    function pickColor(initial, apply) { colorPickValue = initial && String(initial).charAt(0) === "#" ? initial : "#000000"; colorPickApply = apply; colorPickDialog.open(); }
    FiliDialog {
        id: colorPickDialog
        title: Fili.tr("Color")
        confirmLabel: Fili.tr("OK")
        cardWidth: 360
        onAccepted: { if (win.colorPickApply && /^#[0-9a-fA-F]{6}$/.test(win.colorPickValue)) win.colorPickApply(win.colorPickValue.toLowerCase()); }
        Column {
            width: parent ? parent.width : 320
            spacing: FiliTheme.space2
            Row {
                spacing: FiliTheme.space2
                Rectangle { width: 28; height: 28; radius: 3; color: /^#[0-9a-fA-F]{6}$/.test(win.colorPickValue) ? win.colorPickValue : "transparent"; border { width: 1; color: FiliTheme.border } }
                FiliTextField { width: 120; text: win.colorPickValue; onTextChanged: win.colorPickValue = text; onAccepted: colorPickDialog.accept() }
                FiliButton { label: Fili.tr("Foreground"); onClicked: win.colorPickValue = win.brushColor }
            }
            Flow {
                width: parent.width
                spacing: 3
                Repeater {
                    model: win.swatchGroups.length > 0 ? win.swatchGroups[0].swatches : []
                    Rectangle {
                        required property var modelData
                        width: 18; height: 18; radius: 2; color: modelData.hex
                        border { width: win.colorPickValue === modelData.hex ? 2 : 1; color: win.colorPickValue === modelData.hex ? FiliTheme.accentColor : FiliTheme.border }
                        MouseArea { anchors.fill: parent; onClicked: win.colorPickValue = parent.modelData.hex }
                    }
                }
            }
        }
    }
    FiliDialog {
        id: selectMaskDialog
        title: Fili.tr("Select and Mask")
        confirmLabel: Fili.tr("OK")
        cardWidth: 380
        onAccepted: {
            canvas.endPreview();
            win.runCommand("select.refineEdge", win.smValues);
            if (win.smToMask) win.runCommand("layer.layerMask.revealSelection", {});
        }
        onRejected: canvas.endPreview()
        Column {
            width: parent ? parent.width : 340
            spacing: FiliTheme.space2
            Repeater {
                model: win.smSliders
                PropSlider {
                    required property var modelData
                    label: Fili.tr(modelData.label)
                    from: modelData.min
                    to: modelData.max
                    current: win.smValues[modelData.key]
                    onCommitted: n => { const v = Object.assign({}, win.smValues); v[modelData.key] = n; win.smValues = v; win.smPreview(); }
                }
            }
            FiliCheckBox { label: Fili.tr("Output to a layer mask"); checked: win.smToMask; onToggled: win.smToMask = !win.smToMask }
        }
    }
    FiliDialog {
        id: rawDialog
        title: Fili.tr("Camera Raw Filter")
        confirmLabel: Fili.tr("OK")
        cardWidth: 420
        onAccepted: {
            canvas.endPreview();
            if (win.rawTarget) win.runCommand("layer.smartFilter.setParams", { layer: win.rawTarget.layer, index: win.rawTarget.index, params: win.rawValues, replace: true });
            else if (Object.keys(win.rawValues).length > 0) win.runCommand("filter.cameraRaw", win.rawValues);
        }
        onRejected: canvas.endPreview()
        Column {
            width: parent ? parent.width : 380
            spacing: FiliTheme.space2
            Row {
                spacing: FiliTheme.space2
                FiliSelect { width: 170; model: win.rawPanels; current: win.rawPanel; onPicked: v => win.rawPanel = v }
                FiliSelect {
                    width: 150
                    visible: win.rawPanel === "HSL"
                    model: [{ label: Fili.tr("Hue"), value: "hslHue" }, { label: Fili.tr("Saturation"), value: "hslSat" }, { label: Fili.tr("Luminance"), value: "hslLum" }]
                    current: win.rawHsl
                    onPicked: v => win.rawHsl = v
                }
                FiliIconButton { name: "reset"; tip: Fili.tr("Reset"); onClicked: { win.rawValues = {}; win.rawPreview(); } }
            }
            FiliCurveEditor {
                id: rawCurve
                visible: win.rawPanel === "Curve"
                width: Math.min(parent.width, 240)
                height: visible ? width : 0
                anchors.horizontalCenter: parent.horizontalCenter
                points: win.rawValues.pointCurve ?? [[0, 0], [255, 255]]
                samples: { try { return JSON.parse(canvas.curveSamples(JSON.stringify(points))); } catch (e) { return []; } }
                onPointsMoved: p => { const v = Object.assign({}, win.rawValues); v.pointCurve = p; win.rawValues = v; win.rawPreview(); }
                onPointsCommitted: p => { const v = Object.assign({}, win.rawValues); v.pointCurve = p; win.rawValues = v; win.rawPreview(); }
            }
            Flickable {
                width: parent.width
                height: Math.min(300, rawColumn.height)
                clip: true
                contentHeight: rawColumn.height
                KineticScroll {}
                Column {
                    id: rawColumn
                    width: parent.width - 12
                    spacing: FiliTheme.space2
                    Repeater {
                        model: win.rawItemsList
                        PropSlider {
                            required property var modelData
                            label: Fili.tr(modelData.label)
                            from: modelData.min * (modelData.scale ?? 1)
                            to: modelData.max * (modelData.scale ?? 1)
                            current: win.rawGet(modelData) * (modelData.scale ?? 1)
                            onCommitted: n => win.rawPut(modelData, n)
                        }
                    }
                }
            }
        }
    }
    FiliDialog {
        id: saveConfirm
        title: Fili.tr("Save")
        confirmLabel: Fili.tr("Replace")
        cardWidth: 420
        onAccepted: canvas.saveInPlace(win.activeDocument.path)
        Text {
            width: parent ? parent.width : 380
            wrapMode: Text.Wrap
            text: Fili.tr("Replace the file with the document as it is now?") + "\n" + (win.activeDocument ? win.activeDocument.path : "")
            font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text
        }
    }
    FiliDialog {
        id: recentDialog
        title: Fili.tr("Open Recent")
        showButtons: false
        cardWidth: 460
        Column {
            width: parent ? parent.width : 420
            spacing: 2
            Text { visible: win.recentFiles.length === 0; text: Fili.tr("No recent file"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
            Repeater {
                model: win.recentFiles
                FiliSidebarRow {
                    required property string modelData
                    width: parent.width
                    label: modelData.split("/").pop()
                    onClicked: { recentDialog.close(); win.openFile(modelData); }
                }
            }
        }
    }
    FiliDialog {
        id: exportDialog
        title: Fili.tr("Export As")
        confirmLabel: Fili.tr("Export…")
        cardWidth: 400
        onAccepted: exportFileDialog.open()
        Column {
            width: parent ? parent.width : 360
            spacing: FiliTheme.space2
            Row {
                spacing: FiliTheme.space3
                Text { width: 110; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Preset"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                FiliSelect { width: 170; model: win.exportPresets.map(p => ({ label: p.name, value: p.name })); current: win.exportPresetName; placeholder: Fili.tr("None"); onPicked: v => win.applyExportPreset(v) }
                FiliButton { label: Fili.tr("Delete"); visible: win.exportPresetName !== ""; onClicked: win.deleteExportPreset(win.exportPresetName) }
            }
            Row {
                spacing: FiliTheme.space3
                Text { width: 110; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Format"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                FiliSelect { width: 170; model: [{ label: "PNG", value: "png" }, { label: "JPEG", value: "jpg" }, { label: "WebP", value: "webp" }, { label: "TIFF", value: "tif" }]; current: win.exportFormat; onPicked: v => win.exportFormat = v }
            }
            Row {
                spacing: FiliTheme.space3
                visible: win.exportFormat === "jpg" || win.exportFormat === "webp"
                Text { width: 110; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Quality") + " " + win.exportQuality; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                FiliSlider { width: 170; anchors.verticalCenter: parent.verticalCenter; value: (win.exportQuality - 1) / 99; onMoved: v => win.exportQuality = Math.round(1 + v * 99) }
            }
            Row {
                spacing: FiliTheme.space3
                visible: win.exportFormat !== "tif"
                Text { width: 110; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Scale") + " " + win.exportScale + " %"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                FiliSlider { width: 170; anchors.verticalCenter: parent.verticalCenter; value: (win.exportScale - 1) / 399; onMoved: v => win.exportScale = Math.round(1 + v * 399) }
            }
            Row {
                spacing: FiliTheme.space2
                FiliTextField { id: presetNameField; width: 200; placeholder: Fili.tr("Preset name") }
                FiliButton { label: Fili.tr("Save as preset"); enabled: presetNameField.text !== ""; onClicked: { win.saveExportPreset(presetNameField.text); presetNameField.text = ""; } }
            }
        }
    }
    FileDialog {
        id: exportFileDialog
        title: Fili.tr("Export As")
        fileMode: FileDialog.SaveFile
        onAccepted: win.exportTo(decodeURIComponent(selectedFile.toString().replace("file://", "")))
    }
    // File > Batch…: an action list (JSON or .atn) played over a folder of images by `photocraft-cli batch`
    property string batchActions: ""
    property string batchIn: ""
    property string batchOut: ""
    property string batchFormat: "png"
    FiliDialog {
        id: batchDialog
        title: Fili.tr("Batch")
        confirmLabel: Fili.tr("Run")
        confirmEnabled: win.batchActions !== "" && win.batchIn !== "" && win.batchOut !== ""
        cardWidth: 460
        onAccepted: { Fili.runBatch(win.batchActions, win.batchIn, win.batchOut, win.batchFormat, 0); }
        Column {
            width: parent ? parent.width : 420
            spacing: FiliTheme.space2
            Repeater {
                model: [{ label: Fili.tr("Actions"), prop: "batchActions" }, { label: Fili.tr("Input folder"), prop: "batchIn" }, { label: Fili.tr("Output folder"), prop: "batchOut" }]
                Row {
                    required property var modelData
                    spacing: FiliTheme.space2
                    Text { width: 110; anchors.verticalCenter: parent.verticalCenter; text: modelData.label; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                    FiliTextField { width: 230; text: win[modelData.prop]; onTextChanged: win[modelData.prop] = text }
                    FiliButton { label: Fili.tr("Choose…"); onClicked: modelData.prop === "batchActions" ? batchActionsDialog.open() : (batchFolderDialog.target = modelData.prop, batchFolderDialog.open()) }
                }
            }
            Row {
                spacing: FiliTheme.space2
                Text { width: 110; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Format"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                FiliSelect { width: 170; model: [{ label: "PNG", value: "png" }, { label: "JPEG", value: "jpg" }, { label: "WebP", value: "webp" }, { label: "TIFF", value: "tif" }]; current: win.batchFormat; onPicked: v => win.batchFormat = v }
            }
        }
    }
    FileDialog {
        id: batchActionsDialog
        title: Fili.tr("Actions")
        nameFilters: ["Actions (*.json *.atn)"]
        onAccepted: win.batchActions = decodeURIComponent(selectedFile.toString().replace("file://", ""))
    }
    FolderDialog {
        id: batchFolderDialog
        property string target: "batchIn"
        title: Fili.tr("Batch")
        onAccepted: win[target] = decodeURIComponent(selectedFolder.toString().replace("file://", ""))
    }
    FileDialog {
        id: autosavedDialog
        title: Fili.tr("Open Autosaved")
        nameFilters: ["PhotoCraft (*.pcraft)"]
        onAccepted: win.openFile(decodeURIComponent(selectedFile.toString().replace("file://", "")))
    }
    FileDialog {
        id: quickExportDialog
        title: Fili.tr("Quick Export")
        fileMode: FileDialog.SaveFile
        nameFilters: ["PNG (*.png)", "JPEG (*.jpg *.jpeg)", "WebP (*.webp)", "TIFF (*.tif *.tiff)"]
        onAccepted: win.runCommand("file.export.quickExport", { path: decodeURIComponent(selectedFile.toString().replace("file://", "")) })
    }
    FileDialog {
        id: saveWebDialog
        title: Fili.tr("Save for Web")
        fileMode: FileDialog.SaveFile
        nameFilters: ["PNG (*.png)", "JPEG (*.jpg *.jpeg)", "GIF (*.gif)", "WebP (*.webp)"]
        onAccepted: {
            const path = decodeURIComponent(selectedFile.toString().replace("file://", "")), ext = path.split(".").pop().toLowerCase();
            win.runCommand("file.export.saveForWebLegacy", { path: path, format: ext === "jpg" || ext === "jpeg" ? "jpeg" : ext === "gif" ? "gif" : ext === "webp" ? "webp" : "png24" });
        }
    }
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: drop => { drop.urls.forEach(u => { if (u.toString().indexOf("fili-layer://") !== 0) win.openFile(decodeURIComponent(u.toString().replace("file://", ""))); }); }
    }
    // BEGIN generated dialogs items
    FolderDialog {
        id: exportLayersDialog
        title: Fili.tr("Export Layers to Files")
        onAccepted: win.runCommand("file.export.layersToFiles", { dir: decodeURIComponent(selectedFolder.toString().replace("file://", "")), format: "png" })
    }
    FileDialog {
        id: saveDialog
        title: Fili.tr("Save a Copy")
        fileMode: FileDialog.SaveFile
        nameFilters: ["PNG (*.png)", "JPEG (*.jpg *.jpeg)", "WebP (*.webp)", "TIFF (*.tif *.tiff)", "PhotoCraft/Photoshop (*.psd)"]
        onAccepted: { let p = selectedFile.toString().replace("file://", ""); if (!/\.[A-Za-z0-9]+$/.test(p)) p += ".png"; win.runCommand("file.saveACopy", { path: decodeURIComponent(p) }); }
    }
    FiliDialog {
        id: paramDialog
        title: win.paramSpec ? Fili.tr(win.paramSpec.title) : ""
        confirmLabel: Fili.tr("OK")
        cardWidth: 340
        onAccepted: win.applyParams()
        Column {
            spacing: FiliTheme.space2
            width: parent ? parent.width : 300
            Repeater {
                model: win.paramSpec ? win.paramSpec.fields : []
                Row {
                    required property var modelData
                    required property int index
                    spacing: FiliTheme.space3
                    Text { width: 130; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr(modelData.label); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text; elide: Text.ElideRight }
                    FiliTextField {
                        width: 120
                        text: win.paramValues[index] ?? ""
                        onTextChanged: { const v = win.paramValues.slice(); v[index] = text; win.paramValues = v; }
                        onAccepted: paramDialog.accept()
                    }
                }
            }
        }
    }
    // END generated dialogs items
    FileDialog {
        id: openDialog
        title: Fili.tr("Open Image")
        onAccepted: win.openFile(decodeURIComponent(selectedFile.toString().replace("file://", "")))
    }

    FiliAboutCard {
        id: about
        appName: "PhotoCraft"
        tagline: Fili.tr("The image editor of Filigrane")
    }

    // Every command of the window, by name: the menu of the fili-bar, `fili-photocraft ctl action NAME` and the shortcuts below
    // all come here (scripts/check-shell-menu.py keeps this table, the menu and the shortcuts in agreement)
    readonly property var actions: ({
        "about": { on: () => true, run: () => about.visible ? about.close() : about.show() },
        "open": { on: () => true, run: arg => arg ? canvas.open(arg) : openDialog.open() },
        "undo": { on: () => canvas.canUndo, run: () => { canvas.undo()} },
        "redo": { on: () => canvas.canRedo, run: () => { canvas.redo()} },
        "tool-move": { on: () => true, run: () => win.selectTool("move") },
        "tool-eyedropper": { on: () => true, run: () => win.selectTool("eyedropper") },
        "tool-bucket": { on: () => true, run: () => win.selectTool("bucket") },
        "tool-gradient": { on: () => true, run: () => win.selectTool("gradient") },
        "tool-rect": { on: () => true, run: () => win.selectTool("rect") },
        "tool-rounded": { on: () => true, run: () => win.selectTool("rounded") },
        "tool-shapeellipse": { on: () => true, run: () => win.selectTool("shapeellipse") },
        "tool-triangle": { on: () => true, run: () => win.selectTool("triangle") },
        "tool-star": { on: () => true, run: () => win.selectTool("star") },
        "tool-polygon": { on: () => true, run: () => win.selectTool("polygon") },
        "tool-line": { on: () => true, run: () => win.selectTool("line") },
        "tool-text": { on: () => true, run: () => win.selectTool("text") },
        "tool-hand": { on: () => true, run: () => win.selectTool("hand") },
        "tool-zoom": { on: () => true, run: () => win.selectTool("zoom") },
        "tool-marquee": { on: () => true, run: () => win.selectTool("marquee") },
        "tool-ellipse": { on: () => true, run: () => win.selectTool("ellipse") },
        "tool-lasso": { on: () => true, run: () => win.selectTool("lasso") },
        "tool-wand": { on: () => true, run: () => win.selectTool("wand") },
        "tool-crop": { on: () => true, run: () => win.selectTool("crop") },
        "tool-brush": { on: () => true, run: () => win.selectTool("brush") },
        "tool-pencil": { on: () => true, run: () => win.selectTool("pencil") },
        "tool-eraser": { on: () => true, run: () => win.selectTool("eraser") },
        "tool-blur": { on: () => true, run: () => win.selectTool("blur") },
        "tool-sharpen": { on: () => true, run: () => win.selectTool("sharpen") },
        "tool-smudge": { on: () => true, run: () => win.selectTool("smudge") },
        "tool-dodge": { on: () => true, run: () => win.selectTool("dodge") },
        "tool-burn": { on: () => true, run: () => win.selectTool("burn") },
        "tool-sponge": { on: () => true, run: () => win.selectTool("sponge") },
        "tool-heal": { on: () => true, run: () => win.selectTool("heal") },
        "tool-history": { on: () => true, run: () => win.selectTool("history") },
        "tool-stamp": { on: () => true, run: () => win.selectTool("stamp") },
        "tool-pen": { on: () => true, run: () => win.selectTool("pen") },
        "debug": { on: () => true, run: () => debug.open = !debug.open },
        "tool-direct": { on: () => true, run: () => win.selectTool("direct") },
        "tool-quick": { on: () => true, run: () => win.selectTool("quick") },
        "tool-object": { on: () => true, run: () => win.selectTool("object") },
        "tool-remove": { on: () => true, run: () => win.selectTool("remove") },
        "panel-color": { on: () => true, run: () => win.openPanel(2, 0) },
        "panel-swatches": { on: () => true, run: () => win.openPanel(2, 1) },
        "panel-gradients": { on: () => true, run: () => win.openPanel(2, 2) },
        "panel-patterns": { on: () => true, run: () => win.openPanel(2, 3) },
        "panel-properties": { on: () => true, run: () => win.openPanel(0, 0) },
        "panel-adjustments": { on: () => true, run: () => win.openPanel(0, 1) },
        "panel-navigator": { on: () => true, run: () => win.openPanel(0, 2) },
        "panel-layers": { on: () => true, run: () => win.openPanel(1, 0) },
        "panel-channels": { on: () => true, run: () => win.openPanel(1, 1) },
        "panel-paths": { on: () => true, run: () => win.openPanel(1, 2) },
        "panel-history": { on: () => true, run: () => win.openPanel(1, 3) },
        "pointer-press": { on: () => canvas.loaded, run: (arg) => win.pointerPress(win.pointerFromArg(arg, Qt.LeftButton)) },
        "pointer-move": { on: () => canvas.loaded, run: (arg) => win.pointerMove(win.pointerFromArg(arg, Qt.LeftButton)) },
        "pointer-release": { on: () => canvas.loaded, run: (arg) => win.pointerRelease(win.pointerFromArg(arg, 0)) },
        // BEGIN generated commands (scripts of the menus: File, Edit, Image, Layer, Filter)
        "save-copy": { on: () => canvas.loaded, run: () => saveDialog.open() },
        "export-layers": { on: () => canvas.loaded, run: () => exportLayersDialog.open() },
        "edit-free-transform": { on: () => canvas.loaded, run: () => win.startTransform() },
        "select-quick-mask": { on: () => canvas.loaded, run: () => win.toggleQuickMask() },
        "select-refine-edge": { on: () => canvas.loaded && win.marquee !== null, run: () => win.openSelectMask() },
        "select-transform": { on: () => canvas.loaded && win.marquee !== null, run: () => win.startTransform(true) },
        "layer-smart-replace": { on: () => canvas.loaded, run: () => replaceContentsDialog.open() },
        "layer-smart-export": { on: () => canvas.loaded, run: () => exportContentsDialog.open() },
        "edit-cut": { on: () => canvas.loaded, run: () => win.runCommand("edit.cut", {}) },
        "edit-copy": { on: () => canvas.loaded, run: () => win.runCommand("edit.copy", {}) },
        "edit-copy-merged": { on: () => canvas.loaded, run: () => win.runCommand("edit.copyMerged", {}) },
        "edit-paste": { on: () => canvas.loaded, run: () => win.runCommand("edit.paste", {}) },
        "edit-paste-in-place": { on: () => canvas.loaded, run: () => win.runCommand("edit.pasteSpecial.pasteInPlace", {}) },
        "edit-clear": { on: () => canvas.loaded, run: () => win.runCommand("edit.clear", {}) },
        "edit-fill-foreground": { on: () => canvas.loaded, run: () => win.runCommand("edit.fill", { contents: "color", color: win.brushColor }) },
        "edit-fill-background": { on: () => canvas.loaded, run: () => win.runCommand("edit.fill", { contents: "color", color: win.bgColor }) },
        "image-rotate-cw": { on: () => canvas.loaded, run: () => win.runCommand("image.imageRotation.90cw", {}) },
        "image-rotate-ccw": { on: () => canvas.loaded, run: () => win.runCommand("image.imageRotation.90ccw", {}) },
        "image-rotate-half-turn": { on: () => canvas.loaded, run: () => win.runCommand("image.imageRotation.180", {}) },
        "image-flip-horizontal": { on: () => canvas.loaded, run: () => win.runCommand("image.imageRotation.flipCanvasHorizontal", {}) },
        "image-flip-vertical": { on: () => canvas.loaded, run: () => win.runCommand("image.imageRotation.flipCanvasVertical", {}) },
        "image-crop-selection": { on: () => canvas.loaded, run: () => win.runCommand("image.crop", {}) },
        "image-trim": { on: () => canvas.loaded, run: () => win.runCommand("image.trim", {}) },
        "image-reveal-all": { on: () => canvas.loaded, run: () => win.runCommand("image.revealAll", {}) },
        "image-auto-tone": { on: () => canvas.loaded, run: () => win.runCommand("image.autoTone", {}) },
        "image-auto-contrast": { on: () => canvas.loaded, run: () => win.runCommand("image.autoContrast", {}) },
        "image-auto-color": { on: () => canvas.loaded, run: () => win.runCommand("image.autoColor", {}) },
        "image-mode-rgb": { on: () => canvas.loaded, run: () => win.runCommand("image.mode.rgb", {}) },
        "image-mode-grayscale": { on: () => canvas.loaded, run: () => win.runCommand("image.mode.grayscale", {}) },
        "image-mode-cmyk": { on: () => canvas.loaded, run: () => win.runCommand("image.mode.cmyk", {}) },
        "image-mode-lab": { on: () => canvas.loaded, run: () => win.runCommand("image.mode.lab", {}) },
        "image-bits-eight": { on: () => canvas.loaded, run: () => win.runCommand("image.mode.bits8", {}) },
        "image-bits-sixteen": { on: () => canvas.loaded, run: () => win.runCommand("image.mode.bits16", {}) },
        "layer-new": { on: () => canvas.loaded, run: () => win.runCommand("layer.new.layer", {}) },
        "layer-duplicate": { on: () => canvas.loaded, run: () => win.runCommand("layer.duplicate", {}) },
        "layer-delete": { on: () => canvas.loaded, run: () => win.runCommand("layer.delete", {}) },
        "layer-smart-convert": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.convertToSmartObject", {}) },
        "layer-smart-to-layers": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.convertToLayers", {}) },
        "layer-smart-rasterize": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.rasterize", {}) },
        "layer-smart-edit": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.editContents", {}) },
        "layer-smart-reset": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.resetTransform", {}) },
        "layer-smart-copy": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.newSmartObjectViaCopy", {}) },
        "layer-smart-update": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.updateModifiedContent", {}) },
        "layer-smart-embed-linked": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.embedAllLinked", {}) },
        "layer-smart-filters-toggle": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartFilter.disableSmartFilters", {}) },
        "layer-smart-filters-clear": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartFilter.clearSmartFilters", {}) },
        "layer-style-satin": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.satin", {}) },
        "layer-style-pattern-overlay": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.patternOverlay", {}) },
        "layer-stack-none": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.none", {}) },
        "layer-stack-entropy": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.entropy", {}) },
        "layer-stack-kurtosis": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.kurtosis", {}) },
        "layer-stack-maximum": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.maximum", {}) },
        "layer-stack-mean": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.mean", {}) },
        "layer-stack-median": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.median", {}) },
        "layer-stack-minimum": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.minimum", {}) },
        "layer-stack-range": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.range", {}) },
        "layer-stack-skewness": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.skewness", {}) },
        "layer-stack-standard-deviation": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.standardDeviation", {}) },
        "layer-stack-summation": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.summation", {}) },
        "layer-stack-variance": { on: () => canvas.loaded, run: () => win.runCommand("layer.smartObjects.stackMode.variance", {}) },
        "layer-group": { on: () => canvas.loaded, run: () => win.runCommand("layer.groupLayers", {}) },
        "layer-merge-down": { on: () => canvas.loaded, run: () => win.runCommand("layer.mergeDown", {}) },
        "layer-merge-visible": { on: () => canvas.loaded, run: () => win.runCommand("layer.mergeVisible", {}) },
        "layer-flatten": { on: () => canvas.loaded, run: () => win.runCommand("layer.flattenImage", {}) },
        "layer-bring-forward": { on: () => canvas.loaded, run: () => win.runCommand("layer.arrange.bringForward", {}) },
        "layer-send-backward": { on: () => canvas.loaded, run: () => win.runCommand("layer.arrange.sendBackward", {}) },
        "layer-bring-to-front": { on: () => canvas.loaded, run: () => win.runCommand("layer.arrange.bringToFront", {}) },
        "layer-send-to-back": { on: () => canvas.loaded, run: () => win.runCommand("layer.arrange.sendToBack", {}) },
        "layer-rasterize": { on: () => canvas.loaded, run: () => win.runCommand("layer.rasterize.layer", {}) },
        "layer-mask-reveal-all": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerMask.revealAll", {}) },
        "layer-mask-hide-all": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerMask.hideAll", {}) },
        "layer-mask-reveal-selection": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerMask.revealSelection", {}) },
        "layer-mask-hide-selection": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerMask.hideSelection", {}) },
        "layer-mask-delete": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerMask.delete", {}) },
        "layer-mask-apply": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerMask.apply", {}) },
        "layer-style-drop-shadow": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.dropShadow", {}) },
        "layer-style-inner-shadow": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.innerShadow", {}) },
        "layer-style-outer-glow": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.outerGlow", {}) },
        "layer-style-inner-glow": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.innerGlow", {}) },
        "layer-style-bevel-emboss": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.bevelEmboss", {}) },
        "layer-style-color-overlay": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.colorOverlay", { color: win.brushColor }) },
        "layer-style-gradient-overlay": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.gradientOverlay", { from: win.brushColor, to: win.bgColor }) },
        "layer-style-clear": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.clear", {}) },
        "layer-style-copy": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.copyLayerStyle", {}) },
        "layer-style-paste": { on: () => canvas.loaded, run: () => win.runCommand("layer.layerStyle.pasteLayerStyle", {}) },
        "layer-clipping-create": { on: () => canvas.loaded, run: () => win.runCommand("layer.createClippingMask", {}) },
        "layer-clipping-release": { on: () => canvas.loaded, run: () => win.runCommand("layer.releaseClippingMask", {}) },
        "layer-link": { on: () => canvas.loaded, run: () => win.runCommand("layer.linkLayers", {}) },
        "select-subject": { on: () => canvas.loaded, run: () => win.runCommand("select.subject", {}) },
        "select-grow": { on: () => canvas.loaded, run: () => win.runCommand("select.grow", {}) },
        "select-similar": { on: () => canvas.loaded, run: () => win.runCommand("select.similar", {}) },
        "select-reselect": { on: () => canvas.loaded, run: () => win.runCommand("select.reselect", {}) },
        "select-focus-area": { on: () => canvas.loaded, run: () => win.runCommand("select.focusArea", {}) },
        "select-to-work-path": { on: () => canvas.loaded, run: () => win.runCommand("select.toWorkPath", {}) },
        "select-convert-to-shape": { on: () => canvas.loaded, run: () => win.runCommand("select.convertToShape", {}) },
        "select-save": { on: () => canvas.loaded, run: () => win.runCommand("select.saveSelection", {}) },
        "select-load": { on: () => canvas.loaded, run: () => win.runCommand("select.loadSelection", { channel: "targeted" }) },
        "edit-content-aware-fill": { on: () => canvas.loaded, run: () => win.runCommand("edit.contentAwareFill", {}) },
        "history-new-snapshot": { on: () => canvas.loaded, run: () => win.runCommand("history.newSnapshot", {}) },
        "history-clear": { on: () => canvas.loaded, run: () => win.runCommand("history.clear", {}) },
        "history-step-forward": { on: () => canvas.loaded, run: () => win.runCommand("history.stepForward", {}) },
        "history-step-backward": { on: () => canvas.loaded, run: () => win.runCommand("history.stepBackward", {}) },
        "filter-blur": { on: () => canvas.loaded, run: () => win.runCommand("filter.blur.blur", {}) },
        "filter-blur-more": { on: () => canvas.loaded, run: () => win.runCommand("filter.blur.blurMore", {}) },
        "filter-sharpen": { on: () => canvas.loaded, run: () => win.runCommand("filter.sharpen.sharpen", {}) },
        "filter-sharpen-more": { on: () => canvas.loaded, run: () => win.runCommand("filter.sharpen.sharpenMore", {}) },
        "filter-sharpen-edges": { on: () => canvas.loaded, run: () => win.runCommand("filter.sharpen.sharpenEdges", {}) },
        "filter-despeckle": { on: () => canvas.loaded, run: () => win.runCommand("filter.noise.despeckle", {}) },
        "filter-find-edges": { on: () => canvas.loaded, run: () => win.runCommand("filter.stylize.findEdges", {}) },
        "filter-solarize": { on: () => canvas.loaded, run: () => win.runCommand("filter.stylize.solarize", {}) },
        "filter-oil-paint": { on: () => canvas.loaded, run: () => win.runCommand("filter.stylize.oilPaint", {}) },
        "file-new": { on: () => true, run: () => win.openParams("file-new") },
        "edit-stroke": { on: () => canvas.loaded, run: () => win.openParams("edit-stroke") },
        "image-size": { on: () => canvas.loaded, run: () => win.openParams("image-size") },
        "image-canvas-size": { on: () => canvas.loaded, run: () => win.openParams("image-canvas-size") },
        "layer-style-stroke": { on: () => canvas.loaded, run: () => win.openParams("layer-style-stroke") },
        "select-border": { on: () => canvas.loaded, run: () => win.openParams("select-border") },
        "select-smooth": { on: () => canvas.loaded, run: () => win.openParams("select-smooth") },
        "select-expand": { on: () => canvas.loaded, run: () => win.openParams("select-expand") },
        "select-contract": { on: () => canvas.loaded, run: () => win.openParams("select-contract") },
        "select-feather": { on: () => canvas.loaded, run: () => win.openParams("select-feather") },
        "select-color-range": { on: () => canvas.loaded, run: () => win.openParams("select-color-range") },
        "edit-transform-numeric": { on: () => canvas.loaded, run: () => win.openParams("edit-transform-numeric") },
        "filter-gaussian-blur": { on: () => canvas.loaded, run: () => win.openParams("filter-gaussian-blur") },
        "filter-box-blur": { on: () => canvas.loaded, run: () => win.openParams("filter-box-blur") },
        "filter-motion-blur": { on: () => canvas.loaded, run: () => win.openParams("filter-motion-blur") },
        "filter-surface-blur": { on: () => canvas.loaded, run: () => win.openParams("filter-surface-blur") },
        "filter-unsharp-mask": { on: () => canvas.loaded, run: () => win.openParams("filter-unsharp-mask") },
        "filter-smart-sharpen": { on: () => canvas.loaded, run: () => win.openParams("filter-smart-sharpen") },
        "filter-add-noise": { on: () => canvas.loaded, run: () => win.openParams("filter-add-noise") },
        "filter-median": { on: () => canvas.loaded, run: () => win.openParams("filter-median") },
        "filter-emboss": { on: () => canvas.loaded, run: () => win.openParams("filter-emboss") },
        "filter-high-pass": { on: () => canvas.loaded, run: () => win.openParams("filter-high-pass") },
        "filter-offset": { on: () => canvas.loaded, run: () => win.openParams("filter-offset") },
        // END generated commands
        "select-all": { on: () => canvas.loaded, run: () => { canvas.run("select.all", "{}")} },
        "select-inverse": { on: () => canvas.loaded, run: () => canvas.run("select.inverse", "{}") },
        "select-sky": { on: () => canvas.loaded, run: () => canvas.run("select.sky", "{}") },
        "deselect": { on: () => canvas.loaded, run: () => { canvas.run("select.deselect", "{}")} },
        "zoom-in": { on: () => canvas.loaded, run: () => win.zoomStep(1.25) },
        "zoom-out": { on: () => canvas.loaded, run: () => win.zoomStep(0.8) },
        "zoom-fit": { on: () => canvas.loaded, run: () => canvas.zoomFit() },
        "zoom-actual": { on: () => canvas.loaded, run: () => canvas.zoomActual() },
        "toggle-layer": { on: () => win.activeLayer !== null, run: () => win.setLayer(win.activeLayer.id, { visible: !win.activeLayer.visible }) },
        "adjust-curves": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.curves", '{"points":[[0,0],[64,40],[192,216],[255,255]]}') },
        "adjust-levels": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.levels", "{}") },
        "adjust-hue-saturation": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.hueSaturation", "{}") },
        "adjust-brightness-contrast": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.brightnessContrast", "{}") },
        "adjust-vibrance": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.vibrance", "{}") },
        "adjust-exposure": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.exposure", "{}") },
        "adjust-color-balance": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.colorBalance", "{}") },
        "adjust-black-white": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.blackWhite", "{}") },
        "adjust-threshold": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.threshold", "{}") },
        "adjust-posterize": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.posterize", "{}") },
        "adjust-selective-color": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.selectiveColor", "{}") },
        "adjust-channel-mixer": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.channelMixer", "{}") },
        "adjust-gradient-map": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.gradientMap", "{}") },
        "adjust-color-lookup": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.colorLookup", "{}") },
        "adjust-photo-filter": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.photoFilter", "{}") },
        "adjust-invert": { on: () => canvas.loaded, run: () => canvas.run("layer.newAdjustmentLayer.invert", "{}") },
        "view-transform-controls": { on: () => canvas.loaded, run: () => { win.showControls = !win.showControls; } },
        "text-enter": { on: () => textAt !== null, run: (t) => { textInput.text = t; textInput.accepted(); } },
        "type-style": { on: () => activeLayer !== null && activeLayer.kind === "Type", run: (j) => win.setType(JSON.parse(j)) },
        "effect-edit": { on: () => activeLayer !== null && activeLayer.effects !== null && activeLayer.effects !== undefined, run: (i) => win.editEffect(activeLayer, Number(i || 0)) },
        "effect-toggle": { on: () => activeLayer !== null && activeLayer.effects !== null && activeLayer.effects !== undefined, run: (i) => win.toggleEffect(activeLayer, Number(i || 0)) },
        "effect-delete": { on: () => activeLayer !== null && activeLayer.effects !== null && activeLayer.effects !== undefined, run: (i) => win.runCommand("layer.layerStyle.clear", { layer: activeLayer.id, effect: Number(i || 0) }) },
        "smart-filter-edit": { on: () => activeLayer !== null && activeLayer.smartFilters !== null && activeLayer.smartFilters !== undefined && activeLayer.smartFilters.length > 0, run: (i) => win.editSmartFilter(activeLayer, Number(i || 0)) },
        "smart-filter-toggle": { on: () => activeLayer !== null && activeLayer.smartFilters !== null && activeLayer.smartFilters !== undefined && activeLayer.smartFilters.length > 0, run: (i) => win.runCommand("layer.smartFilter.setVisible", { layer: activeLayer.id, index: Number(i || 0) }) },
        "smart-filter-delete": { on: () => activeLayer !== null && activeLayer.smartFilters !== null && activeLayer.smartFilters !== undefined && activeLayer.smartFilters.length > 0, run: (i) => win.runCommand("layer.smartFilter.delete", { layer: activeLayer.id, index: Number(i || 0) }) },
        "select-mask-set": { on: () => selectMaskDialog.visible, run: (j) => { win.smValues = Object.assign({}, win.smValues, JSON.parse(j)); win.smPreview(); } },
        "select-mask-accept": { on: () => selectMaskDialog.visible, run: () => selectMaskDialog.accept() },
        "effect-set": { on: () => paramSpec !== null && paramDialog.visible, run: (j) => { const o = JSON.parse(j); paramValues = paramSpec.fields.map((f, i) => String(o[f.key] ?? paramValues[i])); paramDialog.accept(); } },
        "paint-target": { on: () => canvas.loaded, run: (t) => win.setPaintTarget(t === "mask" || t === "pixels" ? t : { channel: Number(t) }) },
        "adjustment-set": { on: () => adjustment !== null, run: (j) => win.setAdjustment(JSON.parse(j)) },
        "transform-apply": { on: () => xform !== null, run: () => win.xformApply() },
        "transform-cancel": { on: () => xform !== null, run: () => win.xformCancel() },
        "pick-color": { on: () => true, run: (c) => win.pickColor(c, hex => { win.brushColor = hex; }) },
        "ruler-units": { on: () => true, run: (u) => { const list = ["px", "in", "cm", "mm"]; win.rulerUnit = list.indexOf(u) >= 0 ? u : list[(list.indexOf(win.rulerUnit) + 1) % list.length]; } },
        "autosave-now": { on: () => canvas.loaded, run: () => win.autosaveNow() },
        "open-autosaved": { on: () => true, run: () => { autosavedDialog.currentFolder = "file://" + Fili.autosaveDir(); autosavedDialog.open(); } },
        "view-rulers": { on: () => true, run: () => { win.showRulers = !win.showRulers; } },
        "settings": { on: () => true, run: () => Fili.openSettings() },
        "open-file": { on: () => true, run: (path) => win.openFile(path) },
        "save-confirm": { on: () => saveConfirm.visible, run: () => saveConfirm.accept() },
        "file-save": { on: () => canvas.loaded, run: () => win.saveDocument() },
        "file-open-recent": { on: () => true, run: () => { win.refreshRecent(); recentDialog.open(); } },
        "file-close-document": { on: () => canvas.loaded, run: () => win.closeDocument() },
        "file-export-as": { on: () => canvas.loaded, run: () => exportDialog.open() },
        "export-preset": { on: () => canvas.loaded, run: (j) => { const o = JSON.parse(j); if (o.name && o.save) { if (o.format) win.exportFormat = o.format; if (o.quality) win.exportQuality = o.quality; if (o.scale) win.exportScale = o.scale; win.saveExportPreset(o.name); } else if (o.name) win.applyExportPreset(o.name); if (o.path) win.exportTo(o.path); } },
        "layer-to-document": { on: () => activeLayer !== null && sessionInfo.documents && sessionInfo.documents.length > 1, run: (i) => win.copyLayerToDocument(activeLayer.id, Number(i || 0)) },
        "layer-duplicate-new": { on: () => activeLayer !== null, run: () => win.runCommand("layer.duplicate", { layer: activeLayer.id, document: "new" }) },
        "filter-camera-raw": { on: () => canvas.loaded, run: () => win.openRaw() },
        "raw-set": { on: () => rawDialog.visible, run: (j) => { win.rawValues = Object.assign({}, win.rawValues, JSON.parse(j)); win.rawPreview(); } },
        "raw-panel": { on: () => rawDialog.visible, run: (n) => { win.rawPanel = n.replace("_", " "); } },
        "raw-accept": { on: () => rawDialog.visible, run: () => rawDialog.accept() },
        "edit-puppet-warp": { on: () => canvas.loaded && activeLayer !== null && activeLayer.bounds !== undefined, run: () => win.startPuppet() },
        "edit-perspective-warp": { on: () => canvas.loaded && activeLayer !== null && activeLayer.bounds !== undefined, run: () => win.startTransform(false, true) },
        "puppet-apply": { on: () => puppet !== null, run: () => win.puppetApply() },
        "puppet-cancel": { on: () => puppet !== null, run: () => win.puppetCancel() },
        "edit-warp": { on: () => activeLayer !== null, run: () => win.openWarp() },
        "file-batch": { on: () => true, run: () => batchDialog.open() },
        "batch-run": { on: () => true, run: (j) => { const o = JSON.parse(j); Fili.runBatch(o.actions, o.input, o.output, o.format || "", o.quality || 0); } },
        "file-quick-export": { on: () => canvas.loaded, run: () => quickExportDialog.open() },
        "file-save-web": { on: () => canvas.loaded, run: () => saveWebDialog.open() },
        "close": { on: () => true, run: () => Qt.quit() }
    })
    function runAction(name, arg) {
        const a = actions[name];
        if (!a)
            return { ok: false, error: "unknown action: " + name + " (fili-photocraft ctl actions lists them)" };
        if (!a.on())
            return { ok: false, error: "action disabled now: " + name };
        a.run(arg);
        return { ok: true, error: canvas.error };
    }
    function stateJson() {
        return {
            tool: tool, loaded: canvas.loaded, name: canvas.title, info: canvas.info, zoom: canvas.zoom, canUndo: canvas.canUndo, canRedo: canvas.canRedo,
            layers: layerList.length, activeLayer: activeLayer ? activeLayer.name : "", error: canvas.error,
            view: { w: canvas.width, h: canvas.height }, transform: xform ? xformHandles() : null, target: paintTarget, quickMask: quickMaskOn, autosave: autosaveMinutes, rulerUnit: rulerUnit, rawItems: rawDialog.visible ? rawItemsList.length : 0, puppet: puppet ? puppet.pins.map(p => JSON.parse(canvas.toItem(p.dst[0], p.dst[1]))) : null, exportPresets: exportPresets.map(p => p.name), smartFilters: activeLayer && activeLayer.smartFilters ? activeLayer.smartFilters.length : 0, rulers: showRulers, dirty: activeDocument ? activeDocument.dirty : false, documents: sessionInfo.documents ? sessionInfo.documents.length : 0, activeDocument: sessionInfo.active, ants: selectionEdges.length, effects: activeLayer && activeLayer.effects && activeLayer.effects.items ? activeLayer.effects.items.length : 0, selection: canvas.selection, history: historyState.names, lastStep: historyState.names.length > 0 ? historyState.names[historyState.names.length - 1] : ""
        };
    }
    Connections {
        target: Fili
        function onCommand(id, verb, arg) {
            let answer;
            const space = arg.indexOf(" ");
            if (verb === "action")
                answer = win.runAction(space < 0 ? arg : arg.slice(0, space), space < 0 ? "" : arg.slice(space + 1));
            else if (verb === "actions")
                answer = { ok: true, actions: Object.keys(win.actions).map(n => ({ name: n, enabled: win.actions[n].on() })) };
            else if (verb === "state")
                answer = Object.assign({ ok: true }, win.stateJson());
            else
                answer = { ok: false, error: "unknown command: " + verb };
            Fili.reply(id, JSON.stringify(answer));
        }
    }

    Shortcut { sequence: "Return"; enabled: win.xform !== null; onActivated: win.xformApply() }
    Shortcut { sequence: "Return"; enabled: win.puppet !== null; onActivated: win.puppetApply() }
    Shortcut { sequence: "Escape"; enabled: win.puppet !== null; onActivated: win.puppetCancel() }
    Shortcut { sequence: "Enter"; enabled: win.xform !== null; onActivated: win.xformApply() }
    Shortcut { sequence: "Escape"; enabled: win.xform !== null; onActivated: win.xformCancel() }
    Shortcut { sequence: "Ctrl+Z"; onActivated: win.runAction("undo") }
    Shortcut { sequence: "Ctrl+Shift+Z"; onActivated: win.runAction("redo") }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.runAction(canvas.loaded ? "file-close-document" : "close") }
    Shortcut { sequence: "Ctrl+R"; onActivated: win.runAction("view-rulers") }
    Shortcut { sequence: "Ctrl+S"; onActivated: win.runAction("file-save") }
    Shortcut { sequence: "Ctrl+Q"; onActivated: win.runAction("close") }
    Shortcut { sequence: "Ctrl+O"; onActivated: win.runAction("open") }
    Shortcut { sequence: "Ctrl+0"; onActivated: win.runAction("zoom-fit") }
    Shortcut { sequence: "Ctrl+1"; onActivated: win.runAction("zoom-actual") }
    Shortcut { sequence: "Ctrl+="; onActivated: win.runAction("zoom-in") }
    Shortcut { sequence: "Ctrl++"; onActivated: win.runAction("zoom-in") }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.runAction("zoom-out") }
    Shortcut { sequence: "V"; onActivated: win.keyTool("V") }
    Shortcut { sequence: "I"; onActivated: win.keyTool("I") }
    Shortcut { sequence: "G"; onActivated: win.keyTool("G") }
    Shortcut { sequence: "U"; onActivated: win.keyTool("U") }
    Shortcut { sequence: "T"; onActivated: win.keyTool("T") }
    Shortcut { sequence: "H"; onActivated: win.keyTool("H") }
    Shortcut { sequence: "Z"; onActivated: win.keyTool("Z") }
    Shortcut { sequence: "M"; onActivated: win.keyTool("M") }
    Shortcut { sequence: "L"; onActivated: win.keyTool("L") }
    Shortcut { sequence: "W"; onActivated: win.keyTool("W") }
    Shortcut { sequence: "C"; onActivated: win.keyTool("C") }
    Shortcut { sequence: "B"; onActivated: win.keyTool("B") }
    Shortcut { sequence: "E"; onActivated: win.keyTool("E") }
    Shortcut { sequence: "R"; onActivated: win.keyTool("R") }
    Shortcut { sequence: "O"; onActivated: win.keyTool("O") }
    Shortcut { sequence: "J"; onActivated: win.keyTool("J") }
    Shortcut { sequence: "Y"; onActivated: win.keyTool("Y") }
    Shortcut { sequence: "S"; onActivated: win.keyTool("S") }
    Shortcut { sequence: "Return"; enabled: win.penPoints.length > 0; onActivated: win.finishPen() }
    Shortcut { sequence: "Escape"; enabled: win.penPoints.length > 0; onActivated: win.penPoints = [] }
    Shortcut { sequence: "P"; onActivated: win.keyTool("P") }
    Shortcut { sequence: "A"; onActivated: win.keyTool("A") }
    Shortcut { sequence: "Ctrl+Shift+L"; onActivated: win.runAction("debug") }
    Shortcut { sequence: "Ctrl+Shift+I"; onActivated: win.runAction("select-inverse") }
    // BEGIN generated shortcuts
    Shortcut { sequence: "Ctrl+X"; onActivated: win.runAction("edit-cut") }
    Shortcut { sequence: "Ctrl+C"; onActivated: win.runAction("edit-copy") }
    Shortcut { sequence: "Ctrl+Shift+C"; onActivated: win.runAction("edit-copy-merged") }
    Shortcut { sequence: "Ctrl+V"; onActivated: win.runAction("edit-paste") }
    Shortcut { sequence: "Ctrl+Shift+V"; onActivated: win.runAction("edit-paste-in-place") }
    Shortcut { sequence: "Ctrl+Alt+Z"; onActivated: win.runAction("history-step-backward") }
    Shortcut { sequence: "Ctrl+N"; onActivated: win.runAction("file-new") }
    Shortcut { sequence: "Ctrl+Alt+I"; onActivated: win.runAction("image-size") }
    Shortcut { sequence: "Ctrl+Alt+C"; onActivated: win.runAction("image-canvas-size") }
    Shortcut { sequence: "Ctrl+Shift+S"; onActivated: win.runAction("save-copy") }
    Shortcut { sequence: "Ctrl+T"; onActivated: win.runAction("edit-free-transform") }
    Shortcut { sequence: "Q"; onActivated: win.runAction("select-quick-mask") }
    // END generated shortcuts
    Shortcut { sequence: "Ctrl+A"; onActivated: win.runAction("select-all") }
    Shortcut { sequence: "Ctrl+D"; onActivated: win.runAction("deselect") }

    // The layout of PhotoCraft: options bar on top, the tools on the left, the canvas with the tab of its document, the dock of
    // panels on the right and the status bar. The menu is in the fili-bar (no menu bar here); there is no sidebar or header.
    FiliOptionsBar {
        id: optionsBar
        anchors { left: parent.left; right: parent.right; top: parent.top }
        closeButton: true
        onCloseRequested: win.runAction("close")
        Text {
            visible: !win.painting && !win.shapeTool && win.tool !== "text" && win.tool !== "pen" && win.tool !== "direct" && win.tool !== "move" && !win.dragTools[win.tool] && win.tool !== "lasso" && win.tool !== "wand"
            text: win.tool === "zoom" ? Fili.tr("Click to zoom in, Alt+click to zoom out") : Fili.tr("Drag to move the image")
            font.family: FiliTheme.font
            font.pixelSize: FiliTheme.size
            color: FiliTheme.textSecondary
        }
        Row {
            visible: win.tool === "move"
            spacing: FiliTheme.space3
            FiliCheckBox { anchors.verticalCenter: parent.verticalCenter; label: Fili.tr("Show Transform Controls"); checked: win.showControls; onToggled: win.showControls = !win.showControls }
            FiliCheckBox { anchors.verticalCenter: parent.verticalCenter; label: Fili.tr("Auto-Select"); checked: win.autoSelect; onToggled: win.autoSelect = !win.autoSelect }
            FiliSelect {
                anchors.verticalCenter: parent.verticalCenter
                width: 110
                visible: win.autoSelect
                model: [{ label: Fili.tr("Layer"), value: "layer" }, { label: Fili.tr("Group"), value: "group" }]
                current: win.autoTarget
                onPicked: v => win.autoTarget = v
            }
        }
        Row {
            visible: win.tool === "text"
            spacing: FiliTheme.space3
            FiliSelect { anchors.verticalCenter: parent.verticalCenter; width: 170; model: win.fontFamilies; current: win.textFont; onPicked: v => win.textFont = v }
            FiliIconButton { anchors.verticalCenter: parent.verticalCenter; name: "bold"; tip: Fili.tr("Bold"); toggled: win.textBold; onClicked: win.textBold = !win.textBold }
            FiliIconButton { anchors.verticalCenter: parent.verticalCenter; name: "italic"; tip: Fili.tr("Italic"); toggled: win.textItalic; onClicked: win.textItalic = !win.textItalic }
            Text { anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Size") + " " + win.textSize + " pt"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { width: 160; anchors.verticalCenter: parent.verticalCenter; value: (win.textSize - 6) / 294; onMoved: v => win.textSize = Math.round(6 + v * 294) }
            Repeater {
                model: win.usesColor && win.tool === "text" ? ["#000000", "#ffffff", "#e0605a", "#5cc06a", "#5a8fe0", "#e8c547"] : []
                Rectangle {
                    required property string modelData
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18; radius: 3; color: modelData
                    border { width: win.brushColor === modelData ? 2 : 1; color: win.brushColor === modelData ? FiliTheme.accentColor : FiliTheme.border }
                    MouseArea { anchors.fill: parent; onClicked: win.brushColor = parent.modelData }
                }
            }
        }
        Row {
            visible: win.tool === "rounded" || win.tool === "polygon" || win.tool === "star"
            spacing: FiliTheme.space3
            Text { visible: win.tool === "rounded"; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Radius") + " " + win.shapeCornerRadius + " px"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { visible: win.tool === "rounded"; width: 100; anchors.verticalCenter: parent.verticalCenter; value: win.shapeCornerRadius / 200; onMoved: v => win.shapeCornerRadius = Math.round(v * 200) }
            Text { visible: win.tool !== "rounded"; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Sides") + " " + win.shapeSides; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { visible: win.tool !== "rounded"; width: 100; anchors.verticalCenter: parent.verticalCenter; value: (win.shapeSides - 3) / 27; onMoved: v => win.shapeSides = Math.round(3 + v * 27) }
            Text { visible: win.tool === "star"; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Star ratio") + " " + win.shapeStarRatio + " %"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { visible: win.tool === "star"; width: 100; anchors.verticalCenter: parent.verticalCenter; value: (win.shapeStarRatio - 1) / 99; onMoved: v => win.shapeStarRatio = Math.round(1 + v * 99) }
        }
        Row {
            visible: win.shapeTool || win.tool === "pen"
            spacing: FiliTheme.space3
            FiliIconButton { anchors.verticalCenter: parent.verticalCenter; name: "square"; filled: true; tip: Fili.tr("Fill"); toggled: win.shapeFill; onClicked: win.shapeFill = !win.shapeFill }
            FiliIconButton { anchors.verticalCenter: parent.verticalCenter; name: "square"; tip: Fili.tr("Stroke"); toggled: win.shapeStroke; onClicked: win.shapeStroke = !win.shapeStroke }
            FiliSlider { width: 80; anchors.verticalCenter: parent.verticalCenter; value: (win.shapeStrokeWidth - 1) / 49; onMoved: v => win.shapeStrokeWidth = Math.round(1 + v * 49) }
            Text { anchors.verticalCenter: parent.verticalCenter; text: win.shapeStrokeWidth + " px"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
            Text { anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Colour of the fill"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
            Repeater {
                model: win.shapeTool || win.tool === "pen" ? ["#000000", "#ffffff", "#e0605a", "#5cc06a", "#5a8fe0", "#e8c547"] : []
                Rectangle {
                    required property string modelData
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18; radius: 3; color: modelData
                    border { width: win.brushColor === modelData ? 2 : 1; color: win.brushColor === modelData ? FiliTheme.accentColor : FiliTheme.border }
                    MouseArea { anchors.fill: parent; onClicked: win.brushColor = parent.modelData }
                }
            }
        }
        Row {
            visible: win.tool === "wand" || win.tool === "bucket"
            spacing: FiliTheme.space3
            Text { anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Tolerance") + " " + win.wandTolerance; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { width: 160; anchors.verticalCenter: parent.verticalCenter; value: win.wandTolerance / 255; onMoved: v => win.wandTolerance = Math.round(v * 255) }
            FiliCheckBox { anchors.verticalCenter: parent.verticalCenter; visible: win.tool === "bucket"; label: Fili.tr("Pattern"); checked: win.bucketPattern; onToggled: win.bucketPattern = !win.bucketPattern }
            Text { anchors.verticalCenter: parent.verticalCenter; text: win.tool === "wand" ? Fili.tr("Shift adds to the selection, Alt subtracts") : ""; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
        }
        Text {
            visible: win.tool === "marquee" || win.tool === "ellipse" || win.tool === "lasso" || win.tool === "crop" || win.tool === "pen" || win.tool === "direct" || win.tool === "object"
            text: win.tool === "direct" ? Fili.tr("Drag an anchor point of the selected shape") : win.tool === "pen" ? Fili.tr("Click to add points, Enter or double-click to close the shape, Esc to cancel") : win.tool === "crop" ? Fili.tr("Drag the area to keep") : Fili.tr("Drag to select, click to deselect")
            font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary
        }
        Row {
            visible: win.painting
            spacing: FiliTheme.space3
            FiliSelect {
                anchors.verticalCenter: parent.verticalCenter
                width: 160
                visible: win.tool === "brush" || win.tool === "pencil" || win.tool === "eraser"
                model: win.brushPresets.map(p => ({ label: p.name, value: p.name }))
                current: win.brushPreset
                onPicked: v => win.pickBrushPreset(v)
            }
            Text { anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Size") + " " + Math.round(win.brushSize) + " px"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { width: 120; anchors.verticalCenter: parent.verticalCenter; value: (win.brushSize - 1) / 199; onMoved: v => win.brushSize = 1 + v * 199 }
            Text { anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Hardness") + " " + Math.round(win.brushHardness * 100) + " %"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { width: 120; anchors.verticalCenter: parent.verticalCenter; value: win.brushHardness; onMoved: v => win.brushHardness = v }
            Text { visible: win.tool !== "quick"; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Opacity") + " " + Math.round(win.brushOpacity * 100) + " %"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { visible: win.tool !== "quick"; width: 100; anchors.verticalCenter: parent.verticalCenter; value: win.brushOpacity; onMoved: v => win.brushOpacity = v }
            Text { visible: win.tool !== "quick"; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Flow") + " " + Math.round(win.brushFlow * 100) + " %"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
            FiliSlider { visible: win.tool !== "quick"; width: 100; anchors.verticalCenter: parent.verticalCenter; value: win.brushFlow; onMoved: v => win.brushFlow = v }
            Repeater {
                model: win.usesColor ? ["#000000", "#ffffff", "#e0605a", "#5cc06a", "#5a8fe0", "#e8c547"] : []
                Rectangle {
                    required property string modelData
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18; radius: 3; color: modelData
                    border { width: win.brushColor === modelData ? 2 : 1; color: win.brushColor === modelData ? FiliTheme.accentColor : FiliTheme.border }
                    MouseArea { anchors.fill: parent; onClicked: win.brushColor = parent.modelData }
                }
            }
        }
        FiliButton { label: Fili.tr("Fit Screen"); enabledState: canvas.loaded; onClicked: win.runAction("zoom-fit") }
        FiliButton { label: "100 %"; enabledState: canvas.loaded; onClicked: win.runAction("zoom-actual") }
    }

    FiliToolStrip {
        id: toolStrip
        anchors { left: parent.left; top: optionsBar.bottom; bottom: debug.top }
        current: win.tool
        onPicked: id => win.pickTool(id)
        swatches: false
        model: win.toolModel
    }

    // The strip of panel icons (PhotoCraft): a click shows the panel, a click on the one in view hides the dock
    // Rulers along the top and the left of the image (View > Rulers, `[view] rulers` of fili-photocraft.toml)
    property bool showRulers: true
    // Autosave: `[autosave] minutes` of fili-photocraft.toml; a copy of the changed document in hand goes to the autosave folder
    property int autosaveMinutes: 0
    function autosaveNow() {
        const d = activeDocument;
        if (!d || !d.dirty) return false;
        const base = String(d.name).replace(/\.[^.]*$/, "").replace(/[\/\\]/g, "_");
        canvas.run("file.saveACopy", JSON.stringify({ path: Fili.autosaveDir() + "/" + base + ".pcraft", overwrite: true }));
        return true;
    }
    Timer { interval: Math.max(1, win.autosaveMinutes) * 60000; repeat: true; running: win.autosaveMinutes > 0 && canvas.loaded; onTriggered: win.autosaveNow() }
    // Ruler units: pixels, inches, centimetres or millimetres (the resolution of the document gives the size of one); `[view] units`
    property string rulerUnit: "px"
    readonly property real docDpi: { canvas.layers; try { const r = JSON.parse(canvas.ask("document.inspect", "{}")).resolution; return r > 0 ? r : 72; } catch (e) { return 72; } }
    readonly property real pxPerUnit: rulerUnit === "in" ? docDpi : rulerUnit === "cm" ? docDpi / 2.54 : rulerUnit === "mm" ? docDpi / 25.4 : 1
    readonly property int rulerSize: showRulers ? 18 : 0
    property bool dockOpen: true
    // Window > panel: shows the dock with that panel in view
    function openPanel(group, index) {
        dockOpen = true;
        if (group === 0) propertiesTab = index; else if (group === 1) layersTab = index; else topTab = index;
    }
    function showPanel(group, index) {
        const now = group === 0 ? propertiesTab : group === 1 ? layersTab : topTab;
        if (dockOpen && now === index) { dockOpen = false; return; }
        dockOpen = true;
        if (group === 0) propertiesTab = index; else if (group === 1) layersTab = index; else topTab = index;
    }
    Rectangle {
        id: panelBar
        anchors { right: win.dockOpen ? dock.left : parent.right; top: optionsBar.bottom; bottom: debug.top }
        width: 36
        color: FiliTheme.background
        Rectangle { anchors { top: parent.top; bottom: parent.bottom; left: parent.left } width: FiliTheme.borderWidth; color: FiliTheme.border }
        Column {
            anchors { top: parent.top; topMargin: FiliTheme.space2; horizontalCenter: parent.horizontalCenter }
            spacing: 2
            Repeater {
                model: [
                    { glyph: "sliders-horizontal", tip: "Properties", group: 0, index: 0 }, { glyph: "compass", tip: "Navigator", group: 0, index: 2 },
                    { glyph: "palette", tip: "Color", group: 2, index: 0 }, { glyph: "layers", tip: "Layers", group: 1, index: 0 }, { glyph: "history", tip: "History", group: 1, index: 3 }
                ]
                Rectangle {
                    id: panelButton
                    required property var modelData
                    readonly property bool on: win.dockOpen && (modelData.group === 0 ? win.propertiesTab : modelData.group === 1 ? win.layersTab : win.topTab) === modelData.index
                    width: 30; height: 30; radius: FiliTheme.radiusControl
                    color: on ? FiliTheme.surfaceActive : area.containsMouse ? FiliTheme.surfaceHover : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: Fili.tr(modelData.tip)
                    FiliIcon { anchors.centerIn: parent; size: 16; name: panelButton.modelData.glyph; color: panelButton.on ? FiliTheme.accentColor : FiliTheme.textSecondary }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: win.showPanel(panelButton.modelData.group, panelButton.modelData.index)
                        onEntered: win.showTip(panelButton, Fili.tr(panelButton.modelData.tip))
                        onExited: win.hideTip(panelButton)
                    }
                }
            }
        }
    }

    FiliDock {
        id: dock
        visible: win.dockOpen
        anchors { right: parent.right; top: optionsBar.bottom; bottom: debug.top }
        FiliDockGroup {
            Layout.fillWidth: true
            Layout.preferredHeight: 220
            tabs: [Fili.tr("Color"), Fili.tr("Swatches"), Fili.tr("Gradients"), Fili.tr("Patterns")]
            currentIndex: win.topTab
            onTabClicked: i => win.topTab = i
            Flickable {
                id: colorView
                clip: true
                contentHeight: colorColumn.height + FiliTheme.space3
                KineticScroll {}
                Column {
                    id: colorColumn
                    x: FiliTheme.space3
                    width: colorView.width - 2 * FiliTheme.space3
                    y: FiliTheme.space3
                    spacing: FiliTheme.space2
                    Item {
                        id: picker
                        // The colour picker of PhotoCraft: saturation and value in the square, the hue on the strip
                        width: parent.width
                        height: 110
                        property real h: 0
                        property real sat: 0
                        property real val: 0
                        property bool dragging: false
                        function fromColor(c) { const q = Qt.color(c); if (q.hsvHue >= 0) h = q.hsvHue; sat = q.hsvSaturation; val = q.hsvValue; }
                        function apply() { win.brushColor = Qt.hsva(h, sat, val, 1).toString(); }
                        Component.onCompleted: fromColor(win.brushColor)
                        Connections { target: win; function onBrushColorChanged() { if (!picker.dragging) picker.fromColor(win.brushColor); } }
                        Rectangle {
                            id: svSquare
                            width: parent.width - 30; height: parent.height
                            radius: 3
                            color: Qt.hsva(picker.h, 1, 1, 1)
                            clip: true
                            Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#ffffff" } GradientStop { position: 1; color: "#00ffffff" } } }
                            Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#000000" } } }
                            Rectangle { x: picker.sat * parent.width - 5; y: (1 - picker.val) * parent.height - 5; width: 10; height: 10; radius: 5; color: "transparent"; border { width: 2; color: "#ffffff" } }
                            MouseArea {
                                anchors.fill: parent
                                function pick(e) { picker.dragging = true; picker.sat = Math.max(0, Math.min(1, e.x / width)); picker.val = 1 - Math.max(0, Math.min(1, e.y / height)); picker.apply(); }
                                onPressed: e => pick(e)
                                onPositionChanged: e => pick(e)
                                onReleased: picker.dragging = false
                            }
                        }
                        Rectangle {
                            x: parent.width - 20; width: 20; height: parent.height
                            radius: 3
                            gradient: Gradient {
                                GradientStop { position: 0; color: Qt.hsva(0, 1, 1, 1) } GradientStop { position: 1 / 6; color: Qt.hsva(1 / 6, 1, 1, 1) } GradientStop { position: 2 / 6; color: Qt.hsva(2 / 6, 1, 1, 1) }
                                GradientStop { position: 3 / 6; color: Qt.hsva(3 / 6, 1, 1, 1) } GradientStop { position: 4 / 6; color: Qt.hsva(4 / 6, 1, 1, 1) } GradientStop { position: 5 / 6; color: Qt.hsva(5 / 6, 1, 1, 1) } GradientStop { position: 1; color: Qt.hsva(0.999, 1, 1, 1) }
                            }
                            Rectangle { x: -2; y: picker.h * parent.height - 2; width: parent.width + 4; height: 4; radius: 2; color: "transparent"; border { width: 2; color: "#ffffff" } }
                            MouseArea {
                                anchors.fill: parent
                                function pick(e) { picker.dragging = true; picker.h = Math.max(0, Math.min(0.999, e.y / height)); picker.apply(); }
                                onPressed: e => pick(e)
                                onPositionChanged: e => pick(e)
                                onReleased: picker.dragging = false
                            }
                        }
                    }
                    Row {
                        spacing: FiliTheme.space3
                        Rectangle { width: 28; height: 28; radius: 3; color: win.brushColor; border { width: 1; color: FiliTheme.border } }
                        Rectangle { width: 28; height: 28; radius: 3; color: win.bgColor; border { width: 1; color: FiliTheme.border } }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: win.brushColor; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                        FiliIconButton { anchors.verticalCenter: parent.verticalCenter; name: "swap"; tip: Fili.tr("Swap"); hint: "X"; onClicked: { const c = win.brushColor; win.brushColor = win.bgColor; win.bgColor = c; } }
                    }
                }
                FiliScrollBar { flick: colorView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
            }
            Flickable {
                id: swatchView
                clip: true
                contentHeight: swatchColumn.height + FiliTheme.space3
                KineticScroll {}
                Column {
                    id: swatchColumn
                    x: FiliTheme.space3
                    y: FiliTheme.space3
                    width: swatchView.width - 2 * FiliTheme.space3
                    spacing: FiliTheme.space2
                    Repeater {
                        model: win.swatchGroups
                        Column {
                            required property var modelData
                            width: swatchColumn.width
                            spacing: FiliTheme.space1
                            Text { text: modelData.name; font.family: FiliTheme.font; font.pixelSize: FiliTheme.sizeSmall; color: FiliTheme.muted }
                            Flow {
                                width: parent.width
                                spacing: 3
                                Repeater {
                                    model: modelData.swatches
                                    Rectangle {
                                        required property var modelData
                                        width: 18; height: 18; radius: 2; color: modelData.hex
                                        border { width: win.brushColor === modelData.hex ? 2 : 1; color: win.brushColor === modelData.hex ? FiliTheme.accentColor : FiliTheme.border }
                                        MouseArea { anchors.fill: parent; onClicked: e => { if (e.modifiers & Qt.AltModifier) win.bgColor = parent.modelData.hex; else win.brushColor = parent.modelData.hex; } }
                                    }
                                }
                            }
                        }
                    }
                }
                FiliScrollBar { flick: swatchView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
            }
            Flickable {
                id: gradientView
                clip: true
                contentHeight: gradientColumn.height + FiliTheme.space3
                KineticScroll {}
                Column {
                    id: gradientColumn
                    x: FiliTheme.space3; y: FiliTheme.space3
                    width: gradientView.width - 2 * FiliTheme.space3
                    spacing: FiliTheme.space2
                    Repeater {
                        model: win.gradientGroups
                        Column {
                            required property var modelData
                            width: gradientColumn.width
                            spacing: 3
                            Text { text: modelData.name; font.family: FiliTheme.font; font.pixelSize: FiliTheme.sizeSmall; color: FiliTheme.muted }
                            Repeater {
                                model: modelData.presets
                                Rectangle {
                                    id: gradRow
                                    required property var modelData
                                    width: parent.width; height: 24; radius: 3
                                    color: "transparent"
                                    border { width: win.currentGradient.name === modelData.name ? 2 : 1; color: win.currentGradient.name === modelData.name ? FiliTheme.accentColor : FiliTheme.border }
                                    Canvas {
                                        anchors { fill: parent; margins: 2 }
                                        onPaint: {
                                            const c = getContext("2d");
                                            c.reset();
                                            const g = c.createLinearGradient(0, 0, width, 0);
                                            gradRow.modelData.stops.forEach(s => g.addColorStop(s[0], win.stopColor(s[1])));
                                            c.fillStyle = g;
                                            c.fillRect(0, 0, width, height);
                                        }
                                        Connections { target: win; function onBrushColorChanged() { requestPaint(); } function onBgColorChanged() { requestPaint(); } }
                                    }
                                    MouseArea { anchors.fill: parent; onClicked: win.currentGradient = gradRow.modelData }
                                }
                            }
                        }
                    }
                }
                FiliScrollBar { flick: gradientView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
            }
            ListView {
                id: patternView
                clip: true
                model: win.patternList
                KineticScroll {}
                delegate: FiliSidebarRow {
                    required property var modelData
                    width: patternView.width
                    label: modelData.name
                    count: modelData.width + " × " + modelData.height
                    selected: win.currentPattern === modelData.id
                    onClicked: { win.currentPattern = modelData.id; win.bucketPattern = true; }
                }
                FiliScrollBar { flick: patternView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
            }
        }
        FiliDockGroup {
            Layout.fillWidth: true
            Layout.preferredHeight: win.curvesShown || win.adjustmentSliders.length > 3 || (win.adjustment !== null && win.adjustment.kind === "gradientMap") ? 440 : win.adjustmentSliders.length > 0 ? 320 : win.shapeInfo !== null ? 400 : win.typeInfo !== null ? 460 : 225
            tabs: [Fili.tr("Properties"), Fili.tr("Adjustments"), Fili.tr("Navigator")]
            currentIndex: win.propertiesTab
            onTabClicked: i => win.propertiesTab = i
            Flickable {
                id: propsView
                clip: true
                contentHeight: propsColumn.height + 2 * FiliTheme.space3
                KineticScroll {}
                Column {
                    id: propsColumn
                    x: FiliTheme.space3
                    y: FiliTheme.space3
                    width: propsView.width - 2 * FiliTheme.space3
                    spacing: FiliTheme.space3
                    // Curves: the channel, the graph, the point under the pointer, and a way back to the straight line
                    Column {
                        visible: win.curvesShown
                        width: parent.width
                        spacing: FiliTheme.space3
                        FiliSelect {
                            width: parent.width
                            model: [{ label: Fili.tr("RGB"), value: "points" }, { label: Fili.tr("Red"), value: "red" }, { label: Fili.tr("Green"), value: "green" }, { label: Fili.tr("Blue"), value: "blue" }]
                            current: win.curveChannel
                            onPicked: v => win.curveChannel = v
                        }
                        FiliCurveEditor {
                            id: curveEditor
                            width: Math.min(parent.width, 260)
                            height: width
                            anchors.horizontalCenter: parent.horizontalCenter
                            points: win.curvePoints
                            samples: win.curveSamples
                            histogram: { canvas.layers; return win.curvesShown ? JSON.parse(canvas.histogram(win.curveChannel)) : []; }
                            curveColor: win.channelColors[win.curveChannel]
                            onPointsMoved: p => {
                                win.curveSamples = JSON.parse(canvas.curveSamples(JSON.stringify(p)))
                                canvas.preview("layer.setAdjustment", JSON.stringify(Object.assign({ layer: win.activeLayer.id }, { [win.curveChannel]: p })))
                            }
                            onPointsCommitted: p => {
                                canvas.endPreview()
                                canvas.run("layer.setAdjustment", JSON.stringify(Object.assign({ layer: win.activeLayer.id }, { [win.curveChannel]: p })))
                            }
                        }
                        Text {
                            width: parent.width
                            text: curveEditor.selectedPoint ? Fili.tr("Input") + "  " + curveEditor.selectedPoint[0] + "     " + Fili.tr("Output") + "  " + curveEditor.selectedPoint[1] : " "
                            font.family: FiliTheme.font
                            font.pixelSize: FiliTheme.size
                            color: FiliTheme.textSecondary
                        }
                        FiliButton {
                            label: Fili.tr("Reset to defaults")
                            onClicked: canvas.run("layer.setAdjustment", JSON.stringify({ layer: win.activeLayer.id }))
                        }
                    }
                    Column {
                        visible: win.adjustment !== null && (win.adjustment.kind === "selectiveColor" || win.adjustment.kind === "channelMixer")
                        width: parent.width
                        spacing: FiliTheme.space2
                        FiliSelect {
                            width: parent.width
                            visible: win.adjustment !== null && win.adjustment.kind === "selectiveColor"
                            model: win.selRanges
                            current: win.selRange
                            onPicked: v => win.selRange = v
                        }
                        FiliSelect {
                            width: parent.width
                            visible: win.adjustment !== null && win.adjustment.kind === "selectiveColor"
                            model: [{ label: Fili.tr("Relative"), value: "relative" }, { label: Fili.tr("Absolute"), value: "absolute" }]
                            current: win.adjustment && win.adjustment.params.method ? win.adjustment.params.method : "relative"
                            onPicked: v => win.setAdjustment({ method: v })
                        }
                        FiliSelect {
                            width: parent.width
                            visible: win.adjustment !== null && win.adjustment.kind === "channelMixer" && !win.mixMono
                            model: [{ label: Fili.tr("Output channel: Red"), value: "red" }, { label: Fili.tr("Output channel: Green"), value: "green" }, { label: Fili.tr("Output channel: Blue"), value: "blue" }]
                            current: win.mixOut
                            onPicked: v => win.mixOut = v
                        }
                        FiliCheckBox {
                            visible: win.adjustment !== null && win.adjustment.kind === "channelMixer"
                            label: Fili.tr("Monochrome")
                            checked: win.mixMono
                            onToggled: win.setAdjustment({ monochrome: !win.mixMono })
                        }
                    }
                    Column {
                        visible: win.adjustmentSliders.length > 0
                        width: parent.width
                        spacing: FiliTheme.space2
                        Repeater {
                            model: win.adjustmentSliders
                            Item {
                                id: adjRow
                                required property var modelData
                                readonly property real current: { const v = win.adjustment.params[modelData.key]; return modelData.index !== undefined ? v[modelData.index] : v; }
                                width: parent.width
                                height: 30
                                Text { id: adjLabel; anchors { left: parent.left; verticalCenter: parent.verticalCenter } width: 96; elide: Text.ElideRight; text: Fili.tr(modelData.label); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
                                Text { id: adjValue; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 48; horizontalAlignment: Text.AlignRight; text: Number(adjSlider.dragging ? adjSlider.shown : adjRow.current).toFixed(modelData.decimals ?? 0); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                                FiliSlider {
                                    id: adjSlider
                                    property real shown: adjRow.current
                                    anchors { left: adjLabel.right; right: adjValue.left; leftMargin: FiliTheme.space2; rightMargin: FiliTheme.space2; verticalCenter: parent.verticalCenter }
                                    Binding on value { when: !adjSlider.dragging; value: (adjRow.current - adjRow.modelData.min) / (adjRow.modelData.max - adjRow.modelData.min) }
                                    onMoved: v => {
                                        value = v;
                                        const x = adjRow.modelData.min + v * (adjRow.modelData.max - adjRow.modelData.min);
                                        shown = adjRow.modelData.decimals ? x : Math.round(x);
                                        canvas.preview("layer.setAdjustment", win.adjustmentParams(adjRow.modelData, shown));
                                    }
                                    onReleased: { canvas.endPreview(); canvas.run("layer.setAdjustment", win.adjustmentParams(adjRow.modelData, shown)); }
                                }
                            }
                        }
                    }
                    Column {
                        visible: win.adjustment !== null && win.adjustment.kind === "gradientMap"
                        width: parent.width
                        spacing: FiliTheme.space2
                        Rectangle {
                            width: parent.width; height: 22; radius: 3
                            border { width: 1; color: FiliTheme.border }
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                stops: win.adjustment && win.adjustment.kind === "gradientMap" && win.adjustment.params.stops ? win.adjustment.params.stops.map(s => gradientStopComponent.createObject(null, { position: s[0], color: s[1] })) : []
                            }
                        }
                        Text { width: parent.width; elide: Text.ElideRight; text: Fili.tr("Gradient") + ": " + win.currentGradient.name; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                        FiliButton { label: Fili.tr("Use the current gradient"); onClicked: win.setAdjustment({ stops: win.currentGradient.stops.map(s => [s[0], win.stopColor(s[1])]) }) }
                        FiliCheckBox { label: Fili.tr("Reverse"); checked: win.adjustment !== null && win.adjustment.params.reverse === true; onToggled: win.setAdjustment({ reverse: !checked }) }
                        FiliCheckBox { label: Fili.tr("Dither"); checked: win.adjustment !== null && win.adjustment.params.dither === true; onToggled: win.setAdjustment({ dither: !checked }) }
                    }
                    Column {
                        visible: win.adjustment !== null && win.adjustment.kind === "colorLookup"
                        width: parent.width
                        spacing: FiliTheme.space2
                        FiliSelect { width: parent.width; model: win.colorLooks; current: ""; placeholder: Fili.tr("Choose a look"); onPicked: v => win.setAdjustment({ lut: v }) }
                        FiliButton { label: Fili.tr("No look"); onClicked: win.setAdjustment({ lut: "none" }) }
                        FiliCheckBox { label: Fili.tr("Dither"); checked: win.adjustment !== null && win.adjustment.params.dither === true; onToggled: win.setAdjustment({ dither: !checked }) }
                    }
                    Column {
                        visible: win.adjustment !== null
                        width: parent.width
                        spacing: FiliTheme.space2
                        FiliCheckBox { label: Fili.tr("Adjustment visible"); checked: win.activeLayer !== null && win.activeLayer.visible; onToggled: win.setLayer(win.activeLayer.id, { visible: !checked }) }
                        FiliCheckBox {
                            label: Fili.tr("Clip to layer below")
                            checked: win.activeLayer !== null && win.activeLayer.clipped === true
                            onToggled: win.runCommand(checked ? "layer.releaseClippingMask" : "layer.createClippingMask", {})
                        }
                    }
                    Column {
                        visible: win.activeLayer !== null && !win.adjustmentPanel
                        width: parent.width
                        spacing: FiliTheme.space3
                        Row {
                            spacing: FiliTheme.space2
                            FiliIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: win.activeLayer && win.activeLayer.kind === "Type" ? "type" : win.activeLayer && win.activeLayer.kind === "Shape" ? "square" : "image"; color: FiliTheme.textSecondary }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: win.activeLayer ? win.activeLayer.name : ""; font.family: FiliTheme.font; font.pixelSize: FiliTheme.sizeList; font.weight: Font.DemiBold; color: FiliTheme.text }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: win.activeLayer ? win.activeLayer.kind : ""; font.family: FiliTheme.font; font.pixelSize: FiliTheme.sizeSmall; color: FiliTheme.muted }
                        }
                        Grid {
                            columns: 4
                            columnSpacing: FiliTheme.space3
                            rowSpacing: FiliTheme.space2
                            Repeater {
                                model: [["X", 0], ["Y", 1], ["W", 2], ["H", 3]]
                                Row {
                                    required property var modelData
                                    spacing: FiliTheme.space2
                                    Text { text: modelData[0]; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.muted }
                                    Text { text: (win.activeLayer && win.activeLayer.bounds ? win.activeLayer.bounds[modelData[1]] : "") + " px"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
                                }
                            }
                        }
                        Column {
                            id: shapeSection
                            visible: win.shapeInfo !== null
                            width: parent.width
                            spacing: FiliTheme.space2
                            Rectangle { width: parent.width; height: 1; color: FiliTheme.border }
                            Text { text: Fili.tr("Shape"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; font.weight: Font.DemiBold; color: FiliTheme.text }
                            Repeater {
                                model: [{ key: "fill", label: Fili.tr("Fill") }, { key: "stroke", label: Fili.tr("Stroke") }]
                                Row {
                                    id: paintRow
                                    required property var modelData
                                    readonly property var paint: win.shapeInfo ? (modelData.key === "fill" ? win.shapeInfo.fill : (win.shapeInfo.stroke ? win.shapeInfo.stroke.fill : null)) : null
                                    spacing: FiliTheme.space2
                                    Text { width: 56; anchors.verticalCenter: parent.verticalCenter; text: paintRow.modelData.label; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.muted }
                                    Rectangle {
                                        width: 28; height: 20; radius: 3
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: win.shapeSolid(paintRow.paint)
                                        border { width: 1; color: FiliTheme.border }
                                        Text { anchors.centerIn: parent; visible: paintRow.paint === null || paintRow.paint === undefined; text: "\u2205"; font.pixelSize: FiliTheme.size; color: FiliTheme.muted }
                                    }
                                    FiliButton {
                                        label: Fili.tr("Color")
                                        onClicked: win.pickColor(win.shapeSolid(paintRow.paint), hex => win.editShape(paintRow.modelData.key === "fill" ? { fill: hex } : { stroke: { color: hex, width: win.shapeInfo.stroke ? win.shapeInfo.stroke.width : 4 } }))
                                    }
                                    FiliButton {
                                        label: Fili.tr("Foreground")
                                        onClicked: win.editShape(paintRow.modelData.key === "fill" ? { fill: win.brushColor } : { stroke: { color: win.brushColor, width: win.shapeInfo.stroke ? win.shapeInfo.stroke.width : 4 } })
                                    }
                                    FiliButton {
                                        label: Fili.tr("None")
                                        onClicked: win.editShape(paintRow.modelData.key === "fill" ? { fill: null } : { stroke: null })
                                    }
                                }
                            }
                            Repeater {
                                model: [
                                    { key: "strokeWidth", label: Fili.tr("Width"), min: 1, max: 50, unit: " px" },
                                    { key: "radius", label: Fili.tr("Radius"), min: 0, max: 200, unit: " px" },
                                    { key: "sides", label: Fili.tr("Sides"), min: 3, max: 30, unit: "" },
                                    { key: "starRatio", label: Fili.tr("Star ratio"), min: 1, max: 100, unit: " %" }
                                ]
                                Item {
                                    id: liveRow
                                    required property var modelData
                                    readonly property real current: {
                                        const i = win.shapeInfo;
                                        if (!i) return 0;
                                        if (modelData.key === "strokeWidth") return i.stroke ? i.stroke.width : 0;
                                        if (modelData.key === "radius") return win.shapeRadius;
                                        if (modelData.key === "sides") return win.liveValue("sides", "sides", 5);
                                        return Math.round(win.liveValue("starRatio", "star_ratio", 1) * 100);
                                    }
                                    visible: modelData.key === "strokeWidth" ? win.shapeInfo !== null && win.shapeInfo.stroke !== null && win.shapeInfo.stroke !== undefined
                                        : modelData.key === "radius" ? win.shapeHasRadius
                                        : modelData.key === "sides" ? win.shapeHasSides
                                        : win.shapeInfo !== null && win.shapeInfo.kind === "star"
                                    width: parent.width
                                    height: visible ? 26 : 0
                                    Text { id: liveLabel; width: 56; anchors { left: parent.left; verticalCenter: parent.verticalCenter } text: liveRow.modelData.label; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.muted }
                                    Text { id: liveValueText; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 56; horizontalAlignment: Text.AlignRight; text: Math.round(liveSlider.dragging ? liveRow.modelData.min + liveSlider.value * (liveRow.modelData.max - liveRow.modelData.min) : liveRow.current) + liveRow.modelData.unit; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                                    FiliSlider {
                                        id: liveSlider
                                        anchors { left: liveLabel.right; right: liveValueText.left; rightMargin: FiliTheme.space3; verticalCenter: parent.verticalCenter }
                                        Binding on value { when: !liveSlider.dragging; value: Math.max(0, Math.min(1, (liveRow.current - liveRow.modelData.min) / (liveRow.modelData.max - liveRow.modelData.min))) }
                                        onMoved: v => value = v
                                        onReleased: {
                                            const n = Math.round(liveRow.modelData.min + value * (liveRow.modelData.max - liveRow.modelData.min));
                                            const k = liveRow.modelData.key;
                                            if (k === "strokeWidth") win.editShape({ stroke: { width: n } });
                                            else if (k === "radius") win.editShape(win.shapeRadiusParams(n));
                                            else if (k === "sides") win.editShape({ sides: n });
                                            else win.editShape({ starRatio: n / 100 });
                                        }
                                    }
                                }
                            }
                        }
                        Column {
                            id: typeSection
                            visible: win.typeStyle !== null
                            width: parent.width
                            spacing: FiliTheme.space2
                            Rectangle { width: parent.width; height: 1; color: FiliTheme.border }
                            Text { text: Fili.tr("Character"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; font.weight: Font.DemiBold; color: FiliTheme.text }
                            FiliSelect {
                                width: parent.width
                                model: win.fontFamilies
                                current: win.typeStyle ? win.typeStyle.font_family : ""
                                onPicked: v => win.setType({ font: v })
                            }
                            PropSlider { label: Fili.tr("Size"); from: 6; to: 300; unit: " pt"; current: win.typeStyle ? win.typeStyle.size_pt : 12; onCommitted: n => win.setType({ size: n }) }
                            PropSlider { label: Fili.tr("Tracking"); from: -100; to: 500; current: win.typeStyle ? win.typeStyle.tracking : 0; onCommitted: n => win.setType({ tracking: n }) }
                            PropSlider {
                                label: Fili.tr("Leading"); from: 0; to: 300; unit: " pt"
                                current: win.typeStyle && win.typeStyle.leading_pt ? win.typeStyle.leading_pt : 0
                                onCommitted: n => win.setType({ leading: n === 0 ? "auto" : n })
                            }
                            Flow {
                                width: parent.width
                                spacing: FiliTheme.space1
                                FiliIconButton { name: "bold"; tip: Fili.tr("Bold"); toggled: win.typeStyle !== null && win.typeStyle.weight >= 600; onClicked: win.setType({ weight: toggled ? 400 : 700 }) }
                                FiliIconButton { name: "italic"; tip: Fili.tr("Italic"); toggled: win.typeStyle !== null && win.typeStyle.italic; onClicked: win.setType({ italic: !toggled }) }
                                FiliIconButton { name: "underline"; tip: Fili.tr("Underline"); toggled: win.typeStyle !== null && win.typeStyle.underline; onClicked: win.setType({ underline: !toggled }) }
                                FiliIconButton { name: "strikethrough"; tip: Fili.tr("Strikethrough"); toggled: win.typeStyle !== null && win.typeStyle.strikethrough; onClicked: win.setType({ strikethrough: !toggled }) }
                            }
                            Row {
                                spacing: FiliTheme.space2
                                Text { width: 76; anchors.verticalCenter: parent.verticalCenter; text: Fili.tr("Color"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.muted }
                                Rectangle { width: 28; height: 20; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: win.typeStyle ? win.colorHex(win.typeStyle.color) : "transparent"; border { width: 1; color: FiliTheme.border } }
                                FiliButton { label: Fili.tr("Color"); onClicked: win.pickColor(win.typeStyle ? win.colorHex(win.typeStyle.color) : "#000000", hex => win.setType({ color: hex })) }
                                FiliButton { label: Fili.tr("Foreground"); onClicked: win.setType({ color: win.brushColor }) }
                            }
                            Text { text: Fili.tr("Paragraph"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; font.weight: Font.DemiBold; color: FiliTheme.text }
                            Row {
                                spacing: FiliTheme.space1
                                Repeater {
                                    model: [{ n: "left", t: Fili.tr("Left") }, { n: "center", t: Fili.tr("Center") }, { n: "right", t: Fili.tr("Right") }, { n: "justify", t: Fili.tr("Justify") }]
                                    FiliIconButton {
                                        required property var modelData
                                        name: "align-" + modelData.n
                                        tip: modelData.t
                                        toggled: (win.typePara ? String(win.typePara.align).toLowerCase() : "left") === modelData.n
                                        onClicked: win.setType({ align: modelData.n })
                                    }
                                }
                            }
                            PropSlider { label: Fili.tr("Space before"); from: 0; to: 100; unit: " pt"; current: win.typePara ? win.typePara.space_before_pt : 0; onCommitted: n => win.setType({ spaceBefore: n }) }
                            PropSlider { label: Fili.tr("Space after"); from: 0; to: 100; unit: " pt"; current: win.typePara ? win.typePara.space_after_pt : 0; onCommitted: n => win.setType({ spaceAfter: n }) }
                            PropSlider { label: Fili.tr("First line"); from: 0; to: 200; unit: " pt"; current: win.typePara ? win.typePara.first_line_indent_pt : 0; onCommitted: n => win.setType({ firstLineIndent: n }) }
                            Flow {
                                width: parent.width
                                spacing: FiliTheme.space2
                                readonly property string kind: win.typeInfo ? String(win.typeInfo.shape).toLowerCase() : ""
                                FiliButton {
                                    visible: parent.kind.indexOf("path") < 0
                                    label: parent.kind.indexOf("box") >= 0 || parent.kind.indexOf("paragraph") >= 0 ? Fili.tr("Point Text") : Fili.tr("Paragraph Text")
                                    onClicked: {
                                        const b = win.typeInfo.bounds;
                                        win.runCommand("type.edit", parent.kind.indexOf("box") >= 0 || parent.kind.indexOf("paragraph") >= 0 ? { layer: win.activeLayer.id, point: [b[0], b[1] + win.typeStyle.size_pt] } : { layer: win.activeLayer.id, box: [b[0], b[1], Math.max(b[2], 200), Math.max(b[3], 100)] });
                                    }
                                }
                                FiliButton {
                                    visible: parent.kind.indexOf("path") < 0 && win.pathShapeLayer() !== null
                                    label: Fili.tr("Type on Path")
                                    onClicked: win.runCommand("type.attachToPath", { layer: win.activeLayer.id, shape: win.pathShapeLayer().id })
                                }
                                FiliButton {
                                    visible: parent.kind.indexOf("path") >= 0
                                    label: Fili.tr("Release from Path")
                                    onClicked: win.runCommand("type.detachFromPath", { layer: win.activeLayer.id })
                                }
                            }
                        }
                        Item {
                            width: parent.width
                            height: 26
                            Text { id: fillLabel; anchors { left: parent.left; verticalCenter: parent.verticalCenter } text: Fili.tr("Fill"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
                            Text { id: fillValue; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 48; horizontalAlignment: Text.AlignRight; text: Math.round((fillSlider.dragging ? fillSlider.value : fillSlider.shown) * 100) + " %"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                            FiliSlider {
                                id: fillSlider
                                readonly property real shown: win.activeLayer && win.activeLayer.fill !== undefined ? win.activeLayer.fill : 1
                                anchors { left: fillLabel.right; right: fillValue.left; leftMargin: FiliTheme.space3; rightMargin: FiliTheme.space3; verticalCenter: parent.verticalCenter }
                                Binding on value { when: !fillSlider.dragging; value: fillSlider.shown }
                                onMoved: v => value = v
                                onReleased: if (win.activeLayer) win.setLayer(win.activeLayer.id, { fill: value })
                            }
                        }
                        Rectangle { width: parent.width; height: 1; color: FiliTheme.border }
                        Text { text: Fili.tr("Document"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; font.weight: Font.DemiBold; color: FiliTheme.text }
                        Text { width: parent.width; elide: Text.ElideRight; text: Fili.tr("Canvas") + "   " + win.docSize.w + " × " + win.docSize.h + " px   ·   RGB Color 8 bit"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                    }
                }
                FiliScrollBar { flick: propsView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
            }
            Column {
                FiliSidebarRow { label: Fili.tr("Curves"); enabled: canvas.loaded; onClicked: win.runAction("adjust-curves") }
                FiliSidebarRow { label: Fili.tr("Invert"); enabled: canvas.loaded; onClicked: win.runAction("adjust-invert") }
                FiliSidebarRow { label: Fili.tr("Levels"); enabled: canvas.loaded; onClicked: win.runAction("adjust-levels") }
                FiliSidebarRow { label: Fili.tr("Hue/Saturation"); enabled: canvas.loaded; onClicked: win.runAction("adjust-hue-saturation") }
                FiliSidebarRow { label: Fili.tr("Brightness/Contrast"); enabled: canvas.loaded; onClicked: win.runAction("adjust-brightness-contrast") }
                FiliSidebarRow { label: Fili.tr("Vibrance"); enabled: canvas.loaded; onClicked: win.runAction("adjust-vibrance") }
                FiliSidebarRow { label: Fili.tr("Exposure"); enabled: canvas.loaded; onClicked: win.runAction("adjust-exposure") }
                FiliSidebarRow { label: Fili.tr("Color Balance"); enabled: canvas.loaded; onClicked: win.runAction("adjust-color-balance") }
                FiliSidebarRow { label: Fili.tr("Black & White"); enabled: canvas.loaded; onClicked: win.runAction("adjust-black-white") }
                FiliSidebarRow { label: Fili.tr("Threshold"); enabled: canvas.loaded; onClicked: win.runAction("adjust-threshold") }
                FiliSidebarRow { label: Fili.tr("Posterize"); enabled: canvas.loaded; onClicked: win.runAction("adjust-posterize") }
                FiliSidebarRow { label: Fili.tr("Selective Color"); enabled: canvas.loaded; onClicked: win.runAction("adjust-selective-color") }
                FiliSidebarRow { label: Fili.tr("Channel Mixer"); enabled: canvas.loaded; onClicked: win.runAction("adjust-channel-mixer") }
                FiliSidebarRow { label: Fili.tr("Gradient Map"); enabled: canvas.loaded; onClicked: win.runAction("adjust-gradient-map") }
                FiliSidebarRow { label: Fili.tr("Color Lookup"); enabled: canvas.loaded; onClicked: win.runAction("adjust-color-lookup") }
                FiliSidebarRow { label: Fili.tr("Photo Filter"); enabled: canvas.loaded; onClicked: win.runAction("adjust-photo-filter") }
            }
            Item {
                id: navigatorView
                // The picture of the document and the part the canvas shows (a frame), a click or a drag moves the view
                readonly property real ratio: nav.implicitWidth > 0 ? nav.implicitWidth / nav.implicitHeight : 1
                Image {
                    id: nav
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 2 * FiliTheme.space3, (parent.height - 2 * FiliTheme.space3) * navigatorView.ratio)
                    height: width / navigatorView.ratio
                    source: canvas.navigator
                    cache: false
                    fillMode: Image.Stretch
                    Rectangle {
                        readonly property var rect: {
                            canvas.viewKey;
                            if (!canvas.loaded || canvasArea.width <= 0) return null;
                            const a = JSON.parse(canvas.toDoc(0, 0)), b = JSON.parse(canvas.toDoc(canvasArea.width, canvasArea.height));
                            const dw = win.docSize.w, dh = win.docSize.h;
                            if (dw <= 0 || dh <= 0) return null;
                            const x0 = Math.max(0, a[0]) / dw, y0 = Math.max(0, a[1]) / dh, x1 = Math.min(dw, b[0]) / dw, y1 = Math.min(dh, b[1]) / dh;
                            return Qt.rect(x0 * nav.width, y0 * nav.height, Math.max(2, (x1 - x0) * nav.width), Math.max(2, (y1 - y0) * nav.height));
                        }
                        visible: rect !== null
                        x: rect ? rect.x : 0; y: rect ? rect.y : 0; width: rect ? rect.width : 0; height: rect ? rect.height : 0
                        color: "transparent"
                        border { width: 2; color: FiliTheme.accentColor }
                    }
                    MouseArea {
                        anchors.fill: parent
                        function go(e) { canvas.centerOn(Math.max(0, Math.min(1, e.x / nav.width)) * win.docSize.w, Math.max(0, Math.min(1, e.y / nav.height)) * win.docSize.h); }
                        onPressed: e => go(e)
                        onPositionChanged: e => { if (pressed) go(e); }
                    }
                }
                Text { anchors.centerIn: parent; visible: !canvas.loaded; text: Fili.tr("No image"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
            }
        }
        FiliDockGroup {
            Layout.fillWidth: true
            Layout.fillHeight: true
            tabs: [Fili.tr("Layers"), Fili.tr("Channels"), Fili.tr("Paths"), Fili.tr("History")]
            currentIndex: win.layersTab
            onTabClicked: i => win.layersTab = i
            Item {
                Column {
                    id: layerHeader
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: FiliTheme.space2 }
                    spacing: FiliTheme.space2
                    enabled: win.activeLayer !== null
                    opacity: enabled ? 1 : 0.5
                    Row {
                        width: parent.width
                        spacing: FiliTheme.space2
                        FiliSelect {
                            width: parent.width - opacityBox.width - parent.spacing
                            model: win.blendModes
                            current: win.activeLayer ? win.activeLayer.blend : "Normal"
                            onPicked: v => win.activeLayer && win.setLayer(win.activeLayer.id, { blend: v })
                        }
                        Item {
                            id: opacityBox
                            width: 120
                            height: 28
                            Text { id: opacityValue; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 44; horizontalAlignment: Text.AlignRight; text: Math.round(opacity.value * 100) + " %"; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                            FiliSlider {
                                id: opacity
                                anchors { left: parent.left; right: opacityValue.left; rightMargin: FiliTheme.space2; verticalCenter: parent.verticalCenter }
                                // Follows the layer, except while the thumb is held
                                Binding on value { when: !opacity.dragging; value: win.activeLayer ? win.activeLayer.opacity : 1 }
                                onMoved: v => value = v
                                onReleased: if (win.activeLayer) win.setLayer(win.activeLayer.id, { opacity: value })
                            }
                        }
                    }
                    Row {
                        spacing: 2
                        Text { anchors.verticalCenter: parent.verticalCenter; width: 40; text: Fili.tr("Lock"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary }
                        Repeater {
                            model: [{ key: "transparency", icon: "image", tip: "Lock transparent pixels" }, { key: "pixels", icon: "brush", tip: "Lock image pixels" }, { key: "position", icon: "move", tip: "Lock position" }, { key: "all", icon: "lock", tip: "Lock all" }]
                            Rectangle {
                                id: lockButton
                                required property var modelData
                                readonly property bool on: win.activeLayer && win.activeLayer.locks ? win.activeLayer.locks[modelData.key] === true : false
                                width: 28; height: 28; radius: FiliTheme.radiusControl
                                color: on ? FiliTheme.surfaceActive : lockArea.containsMouse ? FiliTheme.surfaceHover : "transparent"
                                Accessible.role: Accessible.CheckBox
                                Accessible.name: Fili.tr(modelData.tip)
                                Accessible.checked: on
                                FiliIcon { anchors.centerIn: parent; size: 14; name: lockButton.modelData.icon; color: lockButton.on ? FiliTheme.accentColor : FiliTheme.textSecondary }
                                MouseArea {
                                    id: lockArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: win.setLayer(win.activeLayer.id, { locks: { [lockButton.modelData.key]: !lockButton.on } })
                                    onEntered: win.showTip(lockButton, Fili.tr(lockButton.modelData.tip))
                                    onExited: win.hideTip(lockButton)
                                }
                            }
                        }
                    }
                    Row {
                        spacing: 2
                        width: parent.width
                        FiliTextField {
                            width: parent.width - 4 * 30
                            placeholder: Fili.tr("Filter by name")
                            clearable: true
                            text: win.layerFilterName
                            onTextChanged: win.layerFilterName = text
                        }
                        Repeater {
                            model: [{ kind: "Pixel", icon: "image", tip: "Pixel layers" }, { kind: "Adjustment", icon: "contrast", tip: "Adjustment layers" }, { kind: "Type", icon: "type", tip: "Type layers" }, { kind: "Shape", icon: "square", tip: "Shape layers" }]
                            Rectangle {
                                id: kindButton
                                required property var modelData
                                readonly property bool on: win.layerFilterKinds.indexOf(modelData.kind) >= 0
                                width: 28; height: 28; radius: FiliTheme.radiusControl
                                color: on ? FiliTheme.surfaceActive : kindArea.containsMouse ? FiliTheme.surfaceHover : "transparent"
                                Accessible.role: Accessible.CheckBox
                                Accessible.name: Fili.tr(modelData.tip)
                                Accessible.checked: on
                                FiliIcon { anchors.centerIn: parent; size: 14; name: kindButton.modelData.icon; color: kindButton.on ? FiliTheme.accentColor : FiliTheme.textSecondary }
                                MouseArea {
                                    id: kindArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: win.layerFilterKinds = kindButton.on ? win.layerFilterKinds.filter(k => k !== kindButton.modelData.kind) : win.layerFilterKinds.concat([kindButton.modelData.kind])
                                    onEntered: win.showTip(kindButton, Fili.tr(kindButton.modelData.tip))
                                    onExited: win.hideTip(kindButton)
                                }
                            }
                        }
                    }
                }
                ListView {
                    id: layersView
                    anchors { left: parent.left; right: parent.right; top: layerHeader.bottom; bottom: parent.bottom; bottomMargin: layerButtons.height }
                    clip: true
                    model: win.filteredLayers
                    KineticScroll {}
                    delegate: Column {
                        id: layerEntry
                        required property var modelData
                        width: layersView.width
                        // A layer dragged onto the tab of another document is copied there
                        Drag.dragType: Drag.Automatic
                        Drag.supportedActions: Qt.CopyAction
                        Drag.mimeData: ({ "text/uri-list": "fili-layer://" + layerEntry.modelData.id })
                        Drag.active: layerDrag.active
                        DragHandler { id: layerDrag; target: null; acceptedButtons: Qt.LeftButton; dragThreshold: 12; enabled: win.sessionInfo.documents && win.sessionInfo.documents.length > 1 }
                        FiliLayerRow {
                            width: parent.width
                            label: layerEntry.modelData.name
                            subtitle: layerEntry.modelData.blend !== "Normal" && layerEntry.modelData.blend !== undefined ? layerEntry.modelData.kind + " · " + layerEntry.modelData.blend : layerEntry.modelData.kind
                            thumbnail: layerEntry.modelData.thumbnail ?? ""
                            maskThumbnail: layerEntry.modelData.maskThumbnail ?? ""
                            maskSelected: layerEntry.modelData.selected && win.paintTarget === "mask"
                            onMaskClicked: { canvas.run("layer.select", JSON.stringify({ layer: layerEntry.modelData.id })); win.setPaintTarget("mask"); }
                            depth: layerEntry.modelData.depth
                            detail: layerEntry.modelData.opacity < 1 ? Math.round(layerEntry.modelData.opacity * 100) + " %" : ""
                            selected: layerEntry.modelData.selected
                            layerVisible: layerEntry.modelData.visible
                            onClicked: { canvas.run("layer.select", JSON.stringify({ layer: layerEntry.modelData.id })); win.setPaintTarget("pixels"); }
                            onVisibilityToggled: shown => win.setLayer(layerEntry.modelData.id, { visible: shown })
                        }
                        // Smart filters under a smart object, as the effects are
                        Repeater {
                            model: layerEntry.modelData.smartFilters ? layerEntry.modelData.smartFilters : []
                            Item {
                                id: sfRow
                                required property var modelData
                                required property int index
                                width: layerEntry.width
                                height: 24
                                Rectangle { anchors { fill: parent; leftMargin: FiliTheme.space2 + 2; rightMargin: FiliTheme.space2 + 2 } radius: FiliTheme.radiusControl; color: sfArea.containsMouse ? FiliTheme.surfaceHover : "transparent" }
                                FiliIcon { x: FiliTheme.margin + (layerEntry.modelData.depth + 1) * FiliTheme.space3 + 18; anchors.verticalCenter: parent.verticalCenter; size: 12; name: "sliders-horizontal"; color: FiliTheme.muted }
                                Text {
                                    anchors { left: parent.left; leftMargin: FiliTheme.margin + (layerEntry.modelData.depth + 1) * FiliTheme.space3 + 38; right: parent.right; rightMargin: FiliTheme.space3 + 56; verticalCenter: parent.verticalCenter }
                                    text: Fili.tr(win.filterName(sfRow.modelData))
                                    elide: Text.ElideRight
                                    font.family: FiliTheme.font; font.pixelSize: FiliTheme.sizeSmall
                                    color: sfRow.modelData.visible === false ? FiliTheme.muted : FiliTheme.textSecondary
                                }
                                MouseArea { id: sfArea; anchors { fill: parent; rightMargin: 52 } hoverEnabled: true; onClicked: win.editSmartFilter(layerEntry.modelData, sfRow.index) }
                                Row {
                                    anchors { right: parent.right; rightMargin: FiliTheme.space3 + 2; verticalCenter: parent.verticalCenter }
                                    spacing: 6
                                    Item {
                                        width: 20; height: 20
                                        FiliIcon { anchors.centerIn: parent; size: 13; name: sfRow.modelData.visible === false ? "eye-off" : "eye"; color: FiliTheme.muted }
                                        MouseArea { anchors.fill: parent; onClicked: win.runCommand("layer.smartFilter.setVisible", { layer: layerEntry.modelData.id, index: sfRow.index }) }
                                    }
                                    Item {
                                        width: 20; height: 20
                                        FiliIcon { anchors.centerIn: parent; size: 13; name: "trash"; color: FiliTheme.muted }
                                        MouseArea { anchors.fill: parent; onClicked: win.runCommand("layer.smartFilter.delete", { layer: layerEntry.modelData.id, index: sfRow.index }) }
                                    }
                                }
                            }
                        }
                        // Effects under the layer: one row each, a click opens the editor of the effect
                        Repeater {
                            model: layerEntry.modelData.effects && layerEntry.modelData.effects.items ? layerEntry.modelData.effects.items : []
                            Item {
                                id: fxRow
                                required property var modelData
                                required property int index
                                width: layerEntry.width
                                height: 24
                                Rectangle { anchors { fill: parent; leftMargin: FiliTheme.space2 + 2; rightMargin: FiliTheme.space2 + 2 } radius: FiliTheme.radiusControl; color: fxArea.containsMouse ? FiliTheme.surfaceHover : "transparent" }
                                FiliIcon { x: FiliTheme.margin + (layerEntry.modelData.depth + 1) * FiliTheme.space3 + 18; anchors.verticalCenter: parent.verticalCenter; size: 12; name: "sparkles"; color: FiliTheme.muted }
                                Text {
                                    anchors { left: parent.left; leftMargin: FiliTheme.margin + (layerEntry.modelData.depth + 1) * FiliTheme.space3 + 38; right: parent.right; rightMargin: FiliTheme.space3 + 56; verticalCenter: parent.verticalCenter }
                                    text: Fili.tr(fxRow.modelData.kind)
                                    elide: Text.ElideRight
                                    font.family: FiliTheme.font; font.pixelSize: FiliTheme.sizeSmall
                                    color: fxRow.modelData.enabled === false ? FiliTheme.muted : FiliTheme.textSecondary
                                }
                                MouseArea { id: fxArea; anchors { fill: parent; rightMargin: 52 } hoverEnabled: true; onClicked: win.editEffect(layerEntry.modelData, fxRow.index) }
                                Row {
                                    anchors { right: parent.right; rightMargin: FiliTheme.space3 + 2; verticalCenter: parent.verticalCenter }
                                    spacing: 6
                                    Item {
                                        width: 20; height: 20
                                        FiliIcon { anchors.centerIn: parent; size: 13; name: fxRow.modelData.enabled === false ? "eye-off" : "eye"; color: FiliTheme.muted }
                                        MouseArea { anchors.fill: parent; onClicked: win.toggleEffect(layerEntry.modelData, fxRow.index) }
                                    }
                                    Item {
                                        width: 20; height: 20
                                        FiliIcon { anchors.centerIn: parent; size: 13; name: "trash"; color: FiliTheme.muted }
                                        MouseArea { anchors.fill: parent; onClicked: win.runCommand("layer.layerStyle.clear", { layer: layerEntry.modelData.id, effect: fxRow.index }) }
                                    }
                                }
                            }
                        }
                    }
                    FiliScrollBar { flick: layersView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
                }
                Row {
                    id: layerButtons
                    anchors { right: parent.right; bottom: parent.bottom; margins: FiliTheme.space2 }
                    spacing: 2
                    Repeater {
                        model: [{ icon: "link", tip: "Link Layers", cmd: "layer.linkLayers" }, { icon: "sparkles", tip: "Add a Layer Style", cmd: "layer.layerStyle.dropShadow" },
                            { icon: "scan", tip: "Add a Layer Mask", cmd: "layer.layerMask.revealAll" }, { icon: "contrast", tip: "New Adjustment Layer", cmd: "" },
                            { icon: "folder-plus", tip: "Group Layers", cmd: "layer.groupLayers" }, { icon: "copy", tip: "Duplicate Layer", cmd: "layer.duplicate" },
                            { icon: "plus", tip: "New Layer", cmd: "layer.new.layer" }, { icon: "trash", tip: "Delete Layer", cmd: "layer.delete" }]
                        Rectangle {
                            id: layerButton
                            required property var modelData
                            width: 28; height: 28; radius: FiliTheme.radiusControl
                            color: lbArea.containsMouse ? FiliTheme.surfaceHover : "transparent"
                            opacity: canvas.loaded ? 1 : 0.4
                            Accessible.role: Accessible.Button
                            Accessible.name: Fili.tr(modelData.tip)
                            FiliIcon { anchors.centerIn: parent; size: 15; name: layerButton.modelData.icon; color: FiliTheme.textSecondary }
                            MouseArea {
                                id: lbArea
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: canvas.loaded
                                onClicked: { if (layerButton.modelData.cmd === "") { win.propertiesTab = 1; win.dockOpen = true; } else canvas.run(layerButton.modelData.cmd, "{}"); }
                                onEntered: win.showTip(layerButton, Fili.tr(layerButton.modelData.tip))
                                onExited: win.hideTip(layerButton)
                            }
                        }
                    }
                }
            }
            Item {
                ListView {
                    id: channelsView
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: channelButtons.top }
                    clip: true
                    model: win.channelList
                    KineticScroll {}
                    delegate: FiliLayerRow {
                        required property var modelData
                        width: channelsView.width
                        label: modelData.name
                        layerVisible: modelData.visible !== false
                        selected: modelData.alphaIndex !== undefined ? JSON.stringify(win.paintTarget) === JSON.stringify({ channel: modelData.alphaIndex }) : modelData.composite === true && win.paintTarget === "pixels"
                        onClicked: {
                            if (modelData.alphaIndex !== undefined) win.setPaintTarget({ channel: modelData.alphaIndex });
                            else { win.paintTarget = "pixels"; canvas.run("channel.target", JSON.stringify({ channel: modelData.composite ? "composite" : modelData.name })); }
                        }
                        onVisibilityToggled: canvas.run("channel.setVisible", JSON.stringify({ channel: modelData.composite ? "composite" : modelData.name }))
                    }
                    FiliScrollBar { flick: channelsView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
                }
                Row {
                    id: channelButtons
                    anchors { left: parent.left; bottom: parent.bottom; margins: FiliTheme.space2 }
                    spacing: FiliTheme.space2
                    FiliButton { label: Fili.tr("Save Selection"); enabled: win.selectionEdges.length > 0; onClicked: win.runAction("select-save") }
                    FiliButton { label: Fili.tr("Load Selection"); onClicked: win.runAction("select-load") }
                }
            }
            Item {
                ListView {
                    id: pathsView
                    anchors { fill: parent; bottomMargin: pathButtons.height }
                    clip: true
                    model: win.pathList
                    KineticScroll {}
                    delegate: FiliSidebarRow {
                        required property var modelData
                        width: pathsView.width
                        label: modelData.name
                        selected: win.pathName === modelData.name
                        onClicked: win.pathName = modelData.name
                    }
                    FiliScrollBar { flick: pathsView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
                }
                Text {
                    anchors.centerIn: parent
                    visible: win.pathList.length === 0
                    text: Fili.tr("No paths. The Pen tool makes shapes.")
                    font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.textSecondary
                }
                Row {
                    id: pathButtons
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: FiliTheme.space2 }
                    spacing: FiliTheme.space2
                    FiliButton { label: Fili.tr("Make Selection"); enabledState: win.pathName !== ""; onClicked: canvas.run("path.toSelection", JSON.stringify({ name: win.pathName })) }
                    FiliButton { label: Fili.tr("Delete"); enabledState: win.pathName !== ""; onClicked: { canvas.run("path.delete", JSON.stringify({ name: win.pathName })); win.pathName = ""; } }
                }
            }
            Item {
                ListView {
                    id: snapshotView
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: Math.min(contentHeight, 84)
                    clip: true
                    model: win.historyState.snapshots ?? []
                    delegate: FiliSidebarRow {
                        required property var modelData
                        width: snapshotView.width
                        glyph: ""
                        label: modelData.name
                        selected: win.snapshotId === modelData.id
                        onClicked: { win.snapshotId = modelData.id; win.runCommand("history.selectSnapshot", { snapshot: modelData.id }); }
                    }
                }
                ListView {
                    id: historyView
                    anchors { left: parent.left; right: parent.right; top: snapshotView.bottom; bottom: historyButtons.top }
                    clip: true
                    model: win.historyState.names
                    KineticScroll {}
                    onCountChanged: positionViewAtEnd()
                    delegate: FiliSidebarRow {
                        required property string modelData
                        required property int index
                        width: historyView.width
                        label: modelData
                        selected: index === win.historyState.names.length - 1
                        onClicked: canvas.historyGoto(index)
                    }
                    FiliScrollBar { flick: historyView; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
                }
                Row {
                    id: historyButtons
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: FiliTheme.space2 }
                    spacing: FiliTheme.space2
                    FiliButton { label: Fili.tr("New Snapshot"); enabledState: canvas.loaded; onClicked: win.runCommand("history.newSnapshot", {}) }
                    FiliButton { label: Fili.tr("Delete Snapshot"); enabledState: canvas.loaded && win.snapshotId !== -1; onClicked: { win.runCommand("history.deleteSnapshot", { snapshot: win.snapshotId }); win.snapshotId = -1; } }
                }
            }
        }
    }

    // Tab of the document over the canvas
    FiliTabBar {
        id: documentTab
        anchors { left: toolStrip.right; right: panelBar.left; top: optionsBar.bottom }
        height: implicitHeight
        maxTabWidth: 360
        closable: true
        detachable: false
        model: canvas.loaded ? win.sessionInfo.documents.map((d, i) => (d.dirty ? "\u2022 " : "") + d.name + (i === win.sessionInfo.active ? " @ " + Math.round(canvas.zoom * 100) + "% (RGB/8)" : "")) : []
        currentIndex: win.sessionInfo.active
        onTabClicked: i => { if (i !== win.sessionInfo.active) win.activateDocument(i); }
        onTabDropped: (i, drop) => {
            const urls = drop.urls.map(u => u.toString()), layers = urls.filter(u => u.indexOf("fili-layer://") === 0);
            if (layers.length > 0) win.copyLayerToDocument(Number(layers[0].slice(13)), i);
            else urls.forEach(u => win.openFile(decodeURIComponent(u.replace("file://", ""))));
        }
        onCloseRequested: i => win.closeDocument(i)
    }
    // Rulers in document pixels along the top and the left of the canvas: a tick every step chosen to be at least 70 px apart
    Repeater {
        model: [true, false]
        Canvas {
            id: ruler
            required property bool modelData
            x: modelData ? canvasArea.x : canvasArea.x - win.rulerSize
            y: modelData ? canvasArea.y - win.rulerSize : canvasArea.y
            width: modelData ? canvasArea.width : win.rulerSize
            height: modelData ? win.rulerSize : canvasArea.height
            visible: canvas.loaded && win.showRulers
            Connections { target: canvas; function onViewKeyChanged() { ruler.requestPaint(); } }
            Connections { target: win; function onRulerUnitChanged() { ruler.requestPaint(); } }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.fillStyle = FiliTheme.background.toString();
                c.fillRect(0, 0, width, height);
                const horizontal = modelData, zoom = canvas.zoom;
                if (!canvas.loaded || zoom <= 0) return;
                const pu = win.pxPerUnit, origin = JSON.parse(canvas.toDoc(0, 0))[horizontal ? 0 : 1] / pu, scale = zoom * pu;
                const length = horizontal ? width : height;
                const steps = [0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000];
                const step = steps.find(v => v * scale >= 70 && (win.rulerUnit !== "px" || v >= 1)) ?? 10000;
                const minor = step / 5;
                const label = d => win.rulerUnit === "px" ? String(Math.round(d)) : String(Math.round(d * 100) / 100);
                c.strokeStyle = FiliTheme.muted.toString();
                c.fillStyle = FiliTheme.textSecondary.toString();
                c.font = "9px sans-serif";
                c.lineWidth = 1;
                c.beginPath();
                for (let d = Math.floor(origin / minor) * minor; (d - origin) * scale < length; d += minor) {
                    const p = Math.round((d - origin) * scale) + 0.5;
                    if (p < 0) continue;
                    const major = Math.abs(d / step - Math.round(d / step)) < 1e-6;
                    const len = major ? win.rulerSize : 5;
                    if (horizontal) { c.moveTo(p, win.rulerSize - len); c.lineTo(p, win.rulerSize); } else { c.moveTo(win.rulerSize - len, p); c.lineTo(win.rulerSize, p); }
                }
                c.stroke();
                for (let d = Math.ceil(origin / step) * step; (d - origin) * scale < length; d += step) {
                    const p = (d - origin) * scale;
                    if (p < 0) continue;
                    if (horizontal) c.fillText(label(d), p + 3, 9);
                    else { c.save(); c.translate(9, p + 3); c.rotate(-Math.PI / 2); c.textAlign = "right"; c.fillText(label(d), 0, 0); c.restore(); }
                }
            }
        }
    }

    Rectangle {
        anchors { left: toolStrip.right; leftMargin: win.rulerSize; right: panelBar.left; top: documentTab.bottom; topMargin: win.rulerSize; bottom: debug.top }
        id: canvasArea
        color: FiliTheme.backgroundDeep

        PhotoCanvas {
            id: canvas
            anchors.fill: parent
            clip: true
            readonly property real pixelRatio: win.screen ? win.screen.devicePixelRatio : 1
            onWidthChanged: viewport(width, height, pixelRatio)
            onHeightChanged: viewport(width, height, pixelRatio)
            onPixelRatioChanged: viewport(width, height, pixelRatio)
            Component.onCompleted: {
                viewport(width, height, pixelRatio);
                const f = Fili.startFile();
                if (f !== "") open(f);
            }
        }
        // The Hand drags the image, the Zoom clicks into it (Alt: out); the wheel zooms at the pointer with either
        MouseArea {
            anchors.fill: parent
            enabled: canvas.loaded
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: win.tool === "direct" ? Qt.ArrowCursor : win.tool === "text" ? Qt.IBeamCursor : win.shapeTool ? Qt.CrossCursor : win.tool === "move" ? Qt.SizeAllCursor : win.painting || win.tool === "bucket" || win.tool === "gradient" || win.tool === "eyedropper" || win.tool === "zoom" || win.dragTools[win.tool] || win.tool === "lasso" || win.tool === "wand" ? Qt.CrossCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: e => win.pointerPress({ x: e.x, y: e.y, button: e.button, modifiers: e.modifiers, buttons: pressedButtons })
            onReleased: e => win.pointerRelease({ x: e.x, y: e.y, button: e.button, modifiers: e.modifiers, buttons: 0 })
            onPositionChanged: e => win.pointerMove({ x: e.x, y: e.y, button: 0, modifiers: e.modifiers, buttons: pressedButtons })
            onClicked: e => { if (win.tool === "zoom") canvas.zoomAt(e.modifiers & Qt.AltModifier ? 1 / 1.5 : 1.5, e.x, e.y); }
            onDoubleClicked: { if (win.tool === "hand") canvas.zoomFit(); else if (win.tool === "pen") win.finishPen(); }
            onWheel: e => canvas.zoomAt(Math.pow(1.0015, e.angleDelta.y), e.x, e.y)
        }
        // The outline of the selection (dashed, over the image) and of the rectangle being dragged
        Rectangle {
            readonly property var r: { canvas.viewKey; return win.drag ? Qt.rect(Math.min(win.drag.x, win.drag.x + win.drag.width), Math.min(win.drag.y, win.drag.y + win.drag.height), Math.abs(win.drag.width), Math.abs(win.drag.height)) : win.marquee && win.selectionEdges.length === 0 ? win.itemRect(win.marquee) : null; }
            visible: r !== null
            x: r ? r.x : 0; y: r ? r.y : 0; width: r ? r.width : 0; height: r ? r.height : 0
            color: "transparent"
            border { width: 1; color: FiliTheme.accentColor }
        }
        // Marching ants: the edges of the selection, black and white dashes that crawl
        Canvas {
            id: ants
            anchors.fill: parent
            visible: win.selectionEdges.length > 0 && win.drag === null
            property real phase: 0
            Connections { target: win; function onSelectionEdgesChanged() { ants.requestPaint(); } }
            Connections { target: canvas; function onViewKeyChanged() { ants.requestPaint(); } }
            Timer { interval: 120; repeat: true; running: ants.visible; onTriggered: { ants.phase = (ants.phase + 1) % 8; ants.requestPaint(); } }
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                const e = win.selectionEdges;
                if (e.length === 0) return;
                const a = JSON.parse(canvas.toItem(0, 0)), b = JSON.parse(canvas.toItem(1, 1)), sx = b[0] - a[0], sy = b[1] - a[1];
                c.lineWidth = 1;
                c.beginPath();
                e.forEach(r => { c.moveTo(a[0] + r[0] * sx + 0.5, a[1] + r[1] * sy + 0.5); c.lineTo(a[0] + r[2] * sx + 0.5, a[1] + r[3] * sy + 0.5); });
                c.strokeStyle = "#ffffff";
                c.setLineDash([]);
                c.stroke();
                c.setLineDash([4, 4]);
                c.lineDashOffset = phase;
                c.strokeStyle = "#000000";
                c.stroke();
            }
        }
        // Scroll bars of the view: the thumb is the part of the document shown, it appears once the image is larger than the canvas
        Repeater {
            model: [true, false]
            Rectangle {
                id: bar
                required property bool modelData
                readonly property var span: {
                    canvas.viewKey;
                    if (!canvas.loaded || win.docSize.w <= 0 || canvas.width <= 0) return null;
                    const a = JSON.parse(canvas.toDoc(0, 0)), b = JSON.parse(canvas.toDoc(canvas.width, canvas.height));
                    const d = modelData ? win.docSize.w : win.docSize.h;
                    const lo = Math.max(0, modelData ? a[0] : a[1]), hi = Math.min(d, modelData ? b[0] : b[1]);
                    return hi - lo >= d - 0.5 ? null : { lo: lo / d, hi: hi / d };
                }
                visible: span !== null
                color: "transparent"
                x: modelData ? 0 : parent.width - 10
                y: modelData ? parent.height - 10 : 0
                width: modelData ? parent.width - 10 : 10
                height: modelData ? 10 : parent.height - 10
                Rectangle {
                    readonly property real len: bar.modelData ? bar.width : bar.height
                    x: bar.modelData && bar.span ? bar.span.lo * len : 2
                    y: !bar.modelData && bar.span ? bar.span.lo * len : 2
                    width: bar.modelData ? (bar.span ? Math.max(24, (bar.span.hi - bar.span.lo) * len) : 0) : 6
                    height: bar.modelData ? 6 : (bar.span ? Math.max(24, (bar.span.hi - bar.span.lo) * len) : 0)
                    radius: 3
                    color: barArea.containsMouse || barArea.pressed ? FiliTheme.textSecondary : FiliTheme.muted
                    opacity: 0.7
                }
                MouseArea {
                    id: barArea
                    anchors.fill: parent
                    hoverEnabled: true
                    function go(e) {
                        const f = Math.max(0, Math.min(1, (bar.modelData ? e.x / width : e.y / height)));
                        const c = JSON.parse(canvas.toDoc(canvas.width / 2, canvas.height / 2));
                        if (bar.modelData) canvas.centerOn(f * win.docSize.w, c[1]); else canvas.centerOn(c[0], f * win.docSize.h);
                    }
                    onPressed: e => go(e)
                    onPositionChanged: e => { if (pressed) go(e); }
                }
            }
        }
        FiliTextField {
            id: textInput
            visible: win.textAt !== null
            x: win.textAt ? win.textAt.x : 0
            y: win.textAt ? win.textAt.y : 0
            width: 240
            placeholder: Fili.tr("Type, then press Enter")
            Keys.onEscapePressed: win.textAt = null
            onAccepted: {
                if (text !== "" && win.textAt && win.textAt.layer !== null)
                    canvas.run("type.edit", JSON.stringify({ layer: win.textAt.layer, text: text }));
                else if (text !== "" && win.textAt)
                    canvas.run("type.create", JSON.stringify(Object.assign(win.textAt.box ? { box: win.textAt.box } : {}, { x: Math.round(win.textAt.doc[0]), y: Math.round(win.textAt.doc[1]), text: text, size: win.textSize, color: win.brushColor, font: win.textFont, weight: win.textBold ? 700 : 400, italic: win.textItalic })));
                win.textAt = null;
            }
        }
        Canvas {
            id: anchorsView
            anchors.fill: parent
            visible: win.shapeAnchors.length > 0
            Connections { target: win; function onShapeAnchorsChanged() { anchorsView.requestPaint(); } }
            Connections { target: canvas; function onViewKeyChanged() { anchorsView.requestPaint(); } }
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.strokeStyle = FiliTheme.accentColor.toString();
                c.fillStyle = "#ffffff";
                win.shapeAnchors.forEach(a => { const q = JSON.parse(canvas.toItem(a.x, a.y)); c.fillRect(q[0] - 3, q[1] - 3, 7, 7); c.strokeRect(q[0] - 3, q[1] - 3, 7, 7); });
            }
        }
        Canvas {
            id: puppetView
            anchors.fill: parent
            visible: win.puppet !== null
            Connections { target: win; function onPuppetChanged() { puppetView.requestPaint(); } }
            Connections { target: canvas; function onViewKeyChanged() { puppetView.requestPaint(); } }
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                if (!win.puppet) return;
                win.puppet.pins.forEach(p => {
                    const a = JSON.parse(canvas.toItem(p.src[0], p.src[1])), b = JSON.parse(canvas.toItem(p.dst[0], p.dst[1]));
                    c.strokeStyle = FiliTheme.accentColor.toString(); c.lineWidth = 1;
                    c.beginPath(); c.moveTo(a[0], a[1]); c.lineTo(b[0], b[1]); c.stroke();
                    c.fillStyle = "#ffffff"; c.beginPath(); c.arc(b[0], b[1], 5, 0, 2 * Math.PI); c.fill(); c.stroke();
                });
            }
        }
        Canvas {
            id: xformView
            anchors.fill: parent
            visible: win.xform !== null
            Connections { target: win; function onXformChanged() { xformView.requestPaint(); } }
            Connections { target: canvas; function onViewKeyChanged() { xformView.requestPaint(); } }
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                if (!win.xform) return;
                const h = win.xformHandles(), q = h.slice(0, 4);
                c.strokeStyle = FiliTheme.accentColor.toString();
                c.lineWidth = 1;
                c.beginPath();
                q.forEach((k, i) => { if (i === 0) c.moveTo(k[0], k[1]); else c.lineTo(k[0], k[1]); });
                c.closePath();
                c.stroke();
                c.fillStyle = "#ffffff";
                h.forEach(k => { c.fillRect(k[0] - 4, k[1] - 4, 8, 8); c.strokeRect(k[0] - 4, k[1] - 4, 8, 8); });
            }
        }
        Canvas {
            id: penPath
            anchors.fill: parent
            visible: win.penPoints.length > 0
            Connections { target: win; function onPenPointsChanged() { penPath.requestPaint(); } }
            Connections { target: canvas; function onViewKeyChanged() { penPath.requestPaint(); } }
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                if (win.penPoints.length === 0) return;
                c.strokeStyle = FiliTheme.accentColor.toString();
                c.fillStyle = FiliTheme.accentColor.toString();
                c.lineWidth = 1;
                c.beginPath();
                win.penPoints.forEach((p, i) => { const q = JSON.parse(canvas.toItem(p[0], p[1])); if (i === 0) c.moveTo(q[0], q[1]); else c.lineTo(q[0], q[1]); });
                c.stroke();
                win.penPoints.forEach(p => { const q = JSON.parse(canvas.toItem(p[0], p[1])); c.fillRect(q[0] - 2, q[1] - 2, 5, 5); });
            }
        }
        Canvas {
            id: lassoPath
            anchors.fill: parent
            visible: win.lasso.length > 0
            onVisibleChanged: requestPaint()
            Connections { target: win; function onLassoChanged() { lassoPath.requestPaint(); } }
            onPaint: {
                const c = getContext("2d");
                c.reset();
                if (win.lasso.length < 2) return;
                c.strokeStyle = FiliTheme.accentColor.toString();
                c.lineWidth = 1;
                c.beginPath();
                c.moveTo(win.lasso[0].x, win.lasso[0].y);
                for (let i = 1; i < win.lasso.length; i++) c.lineTo(win.lasso[i].x, win.lasso[i].y);
                c.stroke();
            }
        }
        Text {
            anchors.centerIn: parent
            visible: !canvas.loaded
            text: Fili.tr("Drop an image here, or press Ctrl+O")
            font.family: FiliTheme.font
            font.pixelSize: FiliTheme.sizeList
            color: FiliTheme.textSecondary
        }
        DropArea {
            anchors.fill: parent
            onDropped: drop => { if (drop.hasUrls) { canvas.open(drop.urls[0].toString()); drop.accept(); } }
        }
    }

    // Debug panel (View > Debug Logs, Ctrl+Shift+L): the log of the window above the footer
    FiliDebugPanel {
        id: debug
        anchors { bottom: footer.top; left: parent.left; right: parent.right }
    }

    // Status bar of PhotoCraft: zoom, size, layers on the left; the label of the hovered tool or the render time on the right
    FiliFooter {
        id: footer
        visible: win.footerShown
        height: win.footerShown ? implicitHeight : 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        error: canvas.error !== ""
        leftText: canvas.error !== "" ? canvas.error : (canvas.loaded ? Math.round(canvas.zoom * 100) + " %   ·   " + canvas.info : Fili.tr("No image"))
        rightText: win.tipText !== "" ? win.tipText : (canvas.loaded ? canvas.timing : "")
    }
}
