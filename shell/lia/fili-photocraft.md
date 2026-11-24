# PhotoCraft (`fili-photocraft`)

PhotoCraft edits images with layers, masks, adjustment layers, layer styles, type and shapes (the PhotoCraft engine). Several images are open as tabs.
- `fili-photocraft ctl [--pid PID] action NAME [ARG]`: the same actions as its menu (`ctl actions` lists all of them, `ctl state` tells what is open: name, size, layers, active layer, selection, tool, documents, last history step, error).
- Fast path: `ctl action NAME` directly when you know the name (`open-file PATH`, `undo`, `redo`, `zoom-fit`, `tool-brush` and every `tool-NAME`, `select-all`, `deselect`, `select-inverse`, `select-subject`, `adjust-curves`, `adjust-levels`, `layer-new`, `layer-style-drop-shadow`, `filter-gaussian-blur`, `panel-history`…); `ctl actions` only for an unknown one.
- The image on screen is a copy in memory until it is saved: undo is always available (`ctl action undo`), so say what you changed and that Undo reverts it.
- Never overwrite an original file: work on a copy (`save-copy`, `file-quick-export`), or on the open document without saving. `file-save` asks the user a question in the window: do not use it unless asked.
- Several images or a folder in one go: use `photocraft-cli batch` or `photocraft-cli run` (headless), not the window.

## Drawing with the pointer (no mouse needed)

`pointer-press X,Y`, `pointer-move X,Y` and `pointer-release X,Y` act on the tool in hand, with X,Y in window pixels of the canvas (`ctl state` gives `view` = its size; a modifier can follow: `X,Y,shift` or `X,Y,alt`). Pick the tool first.
- A rectangle shape: `action tool-rect`, `action pointer-press 100,100`, `action pointer-move 200,160`, `action pointer-release 300,220`.
- A brush stroke: `tool-brush`, then press, a few moves, release. A selection: `tool-marquee` (or `tool-ellipse`, `tool-lasso`), the same three steps; `ctl state` then shows `selection`.
- Text: `tool-text`, press and release on the canvas, then `action text-enter "Hello"`; a drag with the Type tool makes paragraph text.
- Clone stamp: `pointer-press X,Y,alt` takes the source, then a stroke paints.

## Dialogs and panels as actions

- `adjustment-set '{"colors":"reds","cyan":25}'` edits the adjustment layer in hand (the keys of `layer.setAdjustment`); `adjust-selective-color`, `adjust-channel-mixer`, `adjust-gradient-map`, `adjust-color-lookup` create one.
- `type-style '{"size":32,"align":"center","underline":true}'` changes the type layer in hand (`type.setStyle` keys: font, size, color, tracking, leading, weight, italic, align, spaceBefore…).
- Layer styles: a style action (`layer-style-drop-shadow`) adds the effect with its defaults; `effect-edit 0` opens the editor of the first effect of the layer, `effect-set '{"distance":20,"size":9}'` fills it and applies.
- A dialog that asks for numbers (`image-size`, `filter-gaussian-blur`…) opens in the window: the user fills it; to avoid it, ask the user or use `photocraft-cli`.
- Masks and channels: `layer-mask-reveal-all` adds a mask, `paint-target mask` makes strokes, bucket and gradient write to it (`paint-target pixels` goes back; a number targets that alpha channel); `select-quick-mask` toggles Quick Mask (painting then edits the selection).
- Free Transform: `edit-free-transform` shows the box (Ctrl+T), then `transform-apply` or `transform-cancel`; the pointer drags its handles (`ctl state` has `transform`: the 8 handle positions).
- `view-rulers`, `settings` (opens `~/.config/filigrane/fili-photocraft.toml`).

Do not simulate keystrokes (no `wtype`): every command has an action.
