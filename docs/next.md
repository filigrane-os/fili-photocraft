# fili-photocraft: where things stand and what is left

Read this first when resuming (the previous conversation was cleared). Repository: `~/Projects/fili-photocraft` (branch `develop`,
remote `git@github.com:filigrane-os/fili-photocraft.git`, public). The interface kit is `~/Projects/fili-ui` (branch `layer-row`).
Memory notes of the assistant: `fili-photocraft-project` (in the Filigrane project memory).

## What it is

An image editor: a Qt Quick window (module `Fili.UI`) on the PhotoCraft engine (crates `photocraft-engine|io|compose|raster`, pinned
by commit in `Cargo.toml`, no egui). The interface follows PhotoCraft's own (captures in `~/.cache/photocraft-ref/repo/docs/images/`,
the installed original is `photocraft`): options bar, tool strip, document tab with rulers and scroll bars, dock of panels, strip of
panel icons, status bar. The menu lives in the fili-bar (fallback menu `shell/appmenu/fili-photocraft.json`, actions through
`fili-photocraft ctl --pid PID action NAME`).

## Done (2026-11-24/25, commits on local `develop`, **not pushed**)

Functions exist and are driven by `make test-tools` (off screen, through `ctl`), but **nobody has looked at the result on a screen**:
my captures grabbed another window, and Thomas's first look (2026-11-25) shows the interface is far from PhotoCraft's. Treat every
panel below as "works, looks wrong until checked on a capture".

- Tools (all of PhotoCraft's main ones), shape live options, colour dialog, on-screen Free Transform (layer and selection), Show
  Transform Controls, Puppet and Perspective Warp, Warp.
- Panels: Color, Swatches, Gradients, Patterns, Properties (shape, type character/paragraph, adjustments, curves), Adjustments,
  Navigator, Layers (thumbnails, mask picture, effect and smart-filter rows), Channels, Paths, History, Debug.
- Layer styles editor, masks and alpha channels as paint targets, Quick Mask, marching ants, Save/Load Selection, Select and Mask,
  smart object and smart filter commands, Camera Raw Filter (7 panels), adjustment layers (all kinds).
- Documents as tabs (layers can be dragged onto a tab), Save, Open Recent, Open Autosaved, drop files, Export As with presets, Quick
  Export, Save for Web, Batch, settings file (`[brush]`, `[view]` rulers and units, `[autosave]`), French catalog (window and menu).

## How to work on it

- `make dev` (release profile without link-time optimisation, ~1 min after a Rust change) then `make run ARGS=image.jpg`: the QML is
  read from `qml/` and `../fili-ui/qml`, so a QML change needs no build. **Never `make install` to iterate.**
- `make test`: unit tests, `scripts/check-shell-menu.py` (menu = window) and the ctl catalog lint (`scripts/fili-api-lint`).
  The first run compiles the test profile (minutes).
- Actions that exist only for tests and Lia (`text-enter`, `effect-set`, `raw-set`, `adjustment-set`, `paint-target`, `batch-run`...) are
  listed in `without_menu` of `scripts/check-shell-menu.py`; hand-written File/Edit actions that need a menu entry go in the `lab` list
  of `scripts/gen-menu.py` (it rebuilds the File menu: edit it there, not in the JSON).
- `make test-tools`: drives every tool without a mouse (`ctl action pointer-press|pointer-move|pointer-release X,Y`) on a generated
  image, off screen, and checks `ctl state` (`lastStep`, `layers`, `selection`). Run it after any change to the pointer code.
- `target/fast/fili-photocraft probe FILE`: opens FILE and runs, on the engine alone, the commands every tool and every menu sends,
  with the parameters the window sends. A new command goes in `probe_menu`/`probe_selection` (`src/document.rs`) first.
- `scripts/gen-menu.py`: the menus File/Edit/Image/Layer/Select/Filter come from two tables in it (`simple` = a command with fixed
  parameters, `dialogs` = a command that asks for numbers). It rewrites the `BEGIN/END generated` blocks of `qml/Main.qml`, the ctl
  catalog and the menu file; idempotent. Tools (`tool-NAME`) and panels (`panel-NAME`) are written by hand in `Main.qml`: an action
  name is lowercase letters and dashes only (the checker refuses digits).
- Seeing it: `scripts/niri-shot.sh fili-photocraft NAME` (captures go to `~/Screenshots/`). **It picks the first window of that app id:
  close every other fili-photocraft/photocraft window first, or select the window by pid (`niri msg --json windows`), otherwise the capture
  shows another instance (this misled the previous session).** niri cannot capture a window that is off
  screen or a locked session (swaylock): close the original `photocraft` window, `niri msg action focus-window --id N` and
  `set-window-width --id N 1900` first. **Check the dock structure on a capture after any edit near `FiliDockGroup`**: the offscreen
  load does not notice a group nested in the previous one (it happened once).
- The engine's command list with parameters: run `FILI_COMMANDS_OUT=/some/file target/fast/fili-photocraft probe FILE`, it writes the
  whole `command.list` there (1000+ commands).
- Commits: no attribution line to Claude, English messages. The repository is public: scan the diff first.

## Plan: what is missing (Thomas, 2026-11-25, after the first look)

Method for every item: look at the reference capture first (`~/.cache/photocraft-ref/repo/docs/images/photocraft-*.jpg`, the
installed `photocraft` for behaviour), compose with `Fili.UI`, add to the kit what is missing (with its demo page and test), then check
**on a capture of the real window** (`scripts/niri-shot.sh`, see "How to work") before committing. One commit per item, English
messages, no attribution line. Thomas tests at the end.

### A. Interface fidelity (the reported problems, start here)

1. **Text that should be icons.** Go through `qml/Main.qml` for `FiliButton { label: ...}`, `FiliCheckBox`, `Text` used as a command:
   in the options bars, the Properties/Layers/Channels/Paths panels, the layer buttons, the dialogs. Use `FiliIcon` buttons with a
   tooltip like PhotoCraft does (look at each reference capture). Missing icons are added to the kit (`FiliIcon`, 94 names today).
   Known text-only spots: "Foreground", "Color", "None" next to shape/type paints, Save/Load Selection in Channels, Fill/Stroke
   checkboxes, Bold/Italic/Underline/Strikethrough (should be a row of icon toggles), alignment select (should be 4 icon toggles),
   "Use the current gradient", Reset buttons, smart filter and effect rows.
2. **Tool strip on 1 or 2 columns** (PhotoCraft's toolbar can be collapsed to a single or a double column): a button at its top,
   remembered in `~/.local/state/filigrane/fili-photocraft/ui`, `FiliToolStrip` gets a `columns` property (kit change + demo).
   Also check groups (a tool with variants shows its corner mark and a flyout in PhotoCraft, not only click-to-cycle).
3. **Swatches, Gradients, Patterns tabs**: their content is wrong or empty today. Compare with the capture: swatch grid with
   groups, a way to add the foreground colour as a swatch and delete one; gradient presets as bars with the editor
   (`gradient.presets.*`, `gradient.fill.stop` for stops), new/duplicate/delete; patterns as thumbnails (`pattern.list` gives size
   only: render the tile, or use `photocraft_compose::pattern`), define pattern from selection. Right-click menus where PhotoCraft has them.
4. **Review every panel against the captures** (Color, Properties, Adjustments, Navigator, Layers, Channels, Paths, History,
   Character/Paragraph, Camera Raw dialog, layer style dialog, Export As, Batch, Select and Mask): spacing (tokens 8/12/4, read
   `agents/skills/filigrane-ui/references/tokens.md` in the filigrane repository first), alignment, sizes, text never overflowing (elide
   and size on content), dock widths, scroll bars (`KineticScroll` + `FiliScrollBar`), light theme.
5. **Options bar per tool** as in PhotoCraft (brush: preset picker with a preview, size/hardness/opacity/flow, mode; selections: new /
   add / subtract / intersect, feather, anti-alias, style; crop: ratio, overlay, delete cropped pixels; text: font, style, size,
   alignment, colour; gradient: type buttons; etc.). Today several tools show a minimal row.
6. **Status bar and document tab**: zoom field editable, document size/profile, scratch/timing, tab context menu (Close Others,
   Duplicate...), detach not offered.
7. **Dock behaviour**: panel strip icons show/hide groups, groups collapse, resize memory, drag a panel to another group
   (PhotoCraft allows it; decide how much).
8. **Context menus**: layer rows (duplicate, delete, merge, convert, rasterize, link...), channel/path/history rows, canvas right-click
   (tool options), as PhotoCraft has them.
9. **Cursors**: per-tool cursor (brush size circle, crosshair, hand, zoom +/-), currently the default arrow.
10. **Keyboard**: all PhotoCraft shortcuts that are free (Ctrl+J duplicate layer, Ctrl+G group, [ ] brush size, X swap colours, D defaults,
    Alt+Backspace fill...). Check that each is in the fallback menu and has its `Shortcut`.

### B. Behaviour that still needs a real test (nothing below was seen by a person)

Walk through with a real image and fix what breaks: painting on masks and alpha channels, Quick Mask, marching ants speed on big
selections, Select and Mask preview, Free Transform handles (rotation zone, Shift), Puppet/Perspective Warp, Camera Raw preview
latency, layer drag onto a tab (Qt `Drag.Automatic` may need a pixmap), drop of files, Save in place (formats that lose layers),
autosave, batch notification, French texts that overflow.

### C. Features still not done

- Smart objects: Place Embedded/Linked (`file.placeEmbedded|placeLinked`), Edit Contents round trip, Replace on drop.
- Layer comps, artboards, frames (`frame` tool), 3D/video: no entry. Decide per feature, drop what PhotoCraft's own UI hides.
- Brush: preset picker, brush settings panel (spacing, dynamics), tablet pressure (`crates/tablet`), symmetry.
- Selection: Magnetic Lasso, Select Subject/Sky buttons in the options bar, Focus Area dialog, Color Range with the eyedropper and
  preview, Grow/Similar tolerance.
- Text: character styles panel, OpenType features, text warp dialog (`type.warpText`), vertical text, convert to shape.
- Paths panel: new/duplicate/delete/rename path, stroke/fill path, make selection from path, path operations.
- Channels: new/duplicate/delete/split/merge, spot channels, channel options.
- History: snapshot rename, "create document from state", linear vs non-linear history option.
- Filters: the other filter families (render, distort, pixelate, artistic...: `photocraft-cli commands --filter filter.`), filter
  gallery-like preview dialog, Liquify (`distort_cmds.rs`, strokes), lens correction.
- Colour management: assign/convert profile, soft proof, mode changes dialogs (today menu entries without dialog).
- Preferences: units and rulers already in the toml, add cursors, performance (history states), interface theme link.
- Actions panel and Batch from recorded actions (`actions.*` commands), record/play, droplets.
- fili-bar menu in French is done; keep `i18n/fr.json` in step with every new `Fili.tr` string and menu label.

### D. Publishing (outward: ask Thomas first, he tests everything before any tag)

15. Merge `layer-row` of **fili-ui** into its `main` (0.5.0: image editor parts, `FiliTabBar.maxTabWidth`, icons, now also
    `FiliLayerRow.maskThumbnail`; plus whatever A.1-A.3 add: bump to 0.6.0 if the kit API grows). `make check` of the kit with
    `QMAKE=/usr/lib/qt6/bin/qmake6`; the CI of `main` then creates the tag. The kit demo (`make demo TAB=Editor` in `~/Projects/fili-ui`)
    must show every new component.
16. In `Cargo.toml` replace `fili-ui = { path = "../fili-ui" }` by the kit tag (see how fili-recorder pins it).
17. CI (`.github/workflows/ci.yml`), `CHANGELOG.md` and version 0.1.0 are written locally; create `main`, push, the CI tags `v0.1.0`.
18. In `~/Projects/filigrane`: `apps/fili-photocraft/upstream` (url + tag), the xbps package (as `apps/fili-recorder` and `packages/`),
    README table of versions with CPU and RAM, alias name if wanted. Do not write `upstream` before the tag exists.
19. README and `docs/` for users.

## Known limits and traps

- cxx-qt watches the whole folder (`rerun-if-changed`): adding a file triggers a full rebuild. Run the app with
  `QT_QUICK_BACKEND=software`. No C++ in the project, ever (Rust only, `cxx-qt` bridge in `src/bridge.rs`).
- `history` only holds the applied states (no redo states in the list): `historyGoto` undoes down to the chosen state.
- The live preview of a drag applies the command, then undoes it at the next move (`preview`/`endPreview` in the bridge), so a
  slow command makes the drag slow; `paint.remove` is a background job and has no preview.
- Strokes on a Shape or Type layer are refused by the engine (`is not available right now`): the message shows in the footer.
- `paint.stroke`-like commands take `layer`, `points`, `size`, `hardness`, `opacity`, `flow`; `select.quick` takes only `points`,
  `size`, `mode`, `sampleAllLayers`: the parameters are built per tool in `strokeParams()`.
