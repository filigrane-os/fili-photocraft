// Objects exposed to QML (module Fili.Photocraft): Fili, the environment the kit reads (live theme), and PhotoCanvas, the
// painted item that shows the composite of the PhotoCraft engine (no shader: the session renders Qt Quick in software).
#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("cxx-qt-lib/qpainter.h");
        type QPainter = cxx_qt_lib::QPainter;
        include!(<QtQuick/QQuickPaintedItem>);
        type QQuickPaintedItem;
    }

    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qml_singleton]
        #[qproperty(bool, light, READ, NOTIFY = theme_changed)]
        #[qproperty(QString, accent, READ, NOTIFY = theme_changed)]
        #[qproperty(i32, settings_rev, cxx_name = "settingsRev", READ, NOTIFY = theme_changed)]
        #[qproperty(bool, key_nav, cxx_name = "keyNav")]
        type Fili = super::FiliRust;

        #[qsignal]
        #[cxx_name = "themeChanged"]
        fn theme_changed(self: Pin<&mut Fili>);
        #[qinvokable]
        #[cxx_name = "themeJson"]
        fn theme_json(self: &Fili) -> QString;
        #[qinvokable]
        fn tr(self: &Fili, text: &QString) -> QString;
        // Command of `fili-photocraft ctl` (the menu of the fili-bar, the assistant): number to reply with, verb, argument
        #[qsignal]
        fn command(self: Pin<&mut Fili>, id: i32, verb: &QString, arg: &QString);
        // Answer to a command (see Main.qml, onCommand)
        #[qinvokable]
        fn reply(self: &Fili, id: i32, answer: &QString);
        // About card: rows [[label, value]] as JSON
        #[qinvokable]
        #[cxx_name = "aboutRows"]
        fn about_rows(self: &Fili) -> QString;
        // Window state kept between runs (the height of the Debug panel…): key=value lines in the state folder
        #[qinvokable]
        #[cxx_name = "uiState"]
        fn ui_state(self: &Fili, key: &QString) -> QString;
        #[qinvokable]
        #[cxx_name = "setUiState"]
        fn set_ui_state(self: &Fili, key: &QString, value: &QString);
        #[qinvokable]
        #[cxx_name = "copyText"]
        fn copy_text(self: &Fili, text: &QString);
        // Debug panel (src/logs.rs): the log entries after number `since` as JSON {"seq": last number, "entries": [[level,
        // text], ...]} (level 0 debug, 1 info, 2 warning, 3 error), the file of the log, a way to empty the panel, the file
        // opened by its application, and "Ask Lia": records an incident and asks Lia to look at it (its id, "" on failure)
        #[qinvokable]
        fn logs(self: &Fili, since: i32) -> QString;
        #[qinvokable]
        #[cxx_name = "logFile"]
        fn log_file(self: &Fili) -> QString;
        #[qinvokable]
        #[cxx_name = "clearLogs"]
        fn clear_logs(self: &Fili);
        #[qinvokable]
        #[cxx_name = "openPath"]
        fn open_path(self: &Fili, path: &QString);
        #[qinvokable]
        #[cxx_name = "recentFiles"]
        fn recent_files(self: &Fili) -> QString;
        // File > Batch: runs `photocraft-cli batch` in the background (an action list over a folder of images), then notifies; false when it cannot start
        #[qinvokable]
        #[cxx_name = "runBatch"]
        fn run_batch(self: &Fili, actions: &QString, input: &QString, output: &QString, format: &QString, quality: i32) -> bool;
        // The folder of the autosaved copies (created when asked)
        #[qinvokable]
        #[cxx_name = "autosaveDir"]
        fn autosave_dir(self: &Fili) -> QString;
        // Opens ~/.config/filigrane/fili-photocraft.toml (a commented one is written the first time)
        #[qinvokable]
        #[cxx_name = "openSettings"]
        fn open_settings(self: &Fili);
        // A plain setting of that file ("" when absent): section, key
        #[qinvokable]
        fn setting(self: &Fili, section: &QString, key: &QString) -> QString;
        #[qinvokable]
        #[cxx_name = "askLia"]
        fn ask_lia(self: &Fili);
        #[qinvokable]
        #[cxx_name = "liaAvailable"]
        fn lia_available(self: &Fili) -> bool;
        #[qinvokable]
        #[cxx_name = "reportProblem"]
        fn report_problem(self: &Fili, text: &QString) -> QString;
        // Footer (status bar): false = hidden until it has something to say (settings and --no-footer)
        #[qinvokable]
        fn footer(self: &Fili) -> bool;
        // The file named on the command line, empty when there is none
        #[qinvokable]
        #[cxx_name = "startFile"]
        fn start_file(self: &Fili) -> QString;
    }

    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[base = QQuickPaintedItem]
        #[qproperty(QString, title, READ, NOTIFY = changed)]
        #[qproperty(QString, info, READ, NOTIFY = changed)]
        #[qproperty(QString, timing, READ, NOTIFY = changed)]
        #[qproperty(QString, error, READ, NOTIFY = changed)]
        #[qproperty(QString, layers, READ, NOTIFY = changed)]
        // Bounding box of the selection as JSON [x, y, width, height], empty when nothing is selected
        // The picture of the Navigator panel (a file URL, new at every change of the document) and its size in the document
        #[qproperty(QString, navigator, READ, NOTIFY = changed)]
        #[qproperty(QString, selection, READ, NOTIFY = changed)]
        // The edges of the selection as JSON [[x0, y0, x1, y1], …] in document pixels (the marching ants)
        #[qproperty(QString, selection_outline, cxx_name = "selectionOutline", READ, NOTIFY = changed)]
        // The states of the history as JSON {"names":[…],"applied":n}: the last one is the current state
        #[qproperty(QString, history, READ, NOTIFY = changed)]
        #[qproperty(bool, loaded, READ, NOTIFY = changed)]
        #[qproperty(bool, can_undo, cxx_name = "canUndo", READ, NOTIFY = changed)]
        #[qproperty(bool, can_redo, cxx_name = "canRedo", READ, NOTIFY = changed)]
        #[qproperty(f64, zoom, READ, NOTIFY = changed)]
        // Changes with the zoom and the pan: what an overlay drawn over the image binds to
        #[qproperty(QString, view_key, cxx_name = "viewKey", READ, NOTIFY = changed)]
        type PhotoCanvas = super::PhotoCanvasRust;

        #[qsignal]
        fn changed(self: Pin<&mut PhotoCanvas>);
        #[qinvokable]
        fn open(self: Pin<&mut PhotoCanvas>, path: &QString);
        // Runs a command of the engine: its id and its parameters as JSON
        #[qinvokable]
        fn run(self: Pin<&mut PhotoCanvas>, id: &QString, params: &QString);
        // Writes the document over its own file and marks it as saved
        // Like `preview`, for a command that changes the selection: the outline of the selection follows
        #[qinvokable]
        #[cxx_name = "previewSelection"]
        fn preview_selection(self: Pin<&mut PhotoCanvas>, id: &QString, params: &QString);
        #[qinvokable]
        #[cxx_name = "saveInPlace"]
        fn save_in_place(self: Pin<&mut PhotoCanvas>, path: &QString);
        // The curve of the engine through these points ([[input, output], …] 0..255): 129 outputs 0..1 at evenly spaced inputs, JSON
        #[qinvokable]
        #[cxx_name = "curveSamples"]
        fn curve_samples(self: &PhotoCanvas, points: &QString) -> QString;
        // Live preview while a control is dragged: applies the command, replacing the previous preview; the layers list and the
        // history are left alone. `endPreview` drops the preview (the final `run` follows, so the history gets one entry)
        #[qinvokable]
        fn preview(self: Pin<&mut PhotoCanvas>, id: &QString, params: &QString);
        #[qinvokable]
        #[cxx_name = "endPreview"]
        fn end_preview(self: Pin<&mut PhotoCanvas>);
        #[qinvokable]
        fn undo(self: Pin<&mut PhotoCanvas>);
        #[qinvokable]
        fn redo(self: Pin<&mut PhotoCanvas>);
        // Size of the item and device pixel ratio, whenever they change
        #[qinvokable]
        fn viewport(self: Pin<&mut PhotoCanvas>, width: f64, height: f64, dpr: f64);
        // A point of the item in the coordinates of the document, as JSON [x, y]
        // The answer of a command that only reads (channel.list, path.list, swatches.list…), as JSON; "null" when it fails
        #[qinvokable]
        fn ask(self: Pin<&mut PhotoCanvas>, id: &QString, params: &QString) -> QString;
        // Goes back to the state `index` of the history ({names, applied} in `history`)
        #[qinvokable]
        #[cxx_name = "historyGoto"]
        fn history_goto(self: Pin<&mut PhotoCanvas>, index: i32);
        #[qinvokable]
        #[cxx_name = "toDoc"]
        fn to_doc(self: &PhotoCanvas, x: f64, y: f64) -> QString;
        // The colour of the composite at a point of the document, "#rrggbb" (empty outside)
        // Histogram of the picture for the graph of the curves: 256 values 0..1 (channel "points" is the luminosity, or "red", "green", "blue")
        #[qinvokable]
        fn histogram(self: &PhotoCanvas, channel: &QString) -> QString;
        #[qinvokable]
        #[cxx_name = "pixelAt"]
        fn pixel_at(self: &PhotoCanvas, x: f64, y: f64) -> QString;
        #[qinvokable]
        #[cxx_name = "toItem"]
        fn to_item(self: &PhotoCanvas, x: f64, y: f64) -> QString;
        #[qinvokable]
        #[cxx_name = "centerOn"]
        fn center_on(self: Pin<&mut PhotoCanvas>, x: f64, y: f64);
        #[qinvokable]
        #[cxx_name = "zoomAt"]
        fn zoom_at(self: Pin<&mut PhotoCanvas>, factor: f64, x: f64, y: f64);
        #[qinvokable]
        #[cxx_name = "zoomFit"]
        fn zoom_fit(self: Pin<&mut PhotoCanvas>);
        #[qinvokable]
        #[cxx_name = "zoomActual"]
        fn zoom_actual(self: Pin<&mut PhotoCanvas>);
        #[qinvokable]
        #[cxx_name = "panBy"]
        fn pan_by(self: Pin<&mut PhotoCanvas>, dx: f64, dy: f64);

        #[cxx_override]
        unsafe fn paint(self: Pin<&mut PhotoCanvas>, painter: *mut QPainter);
    }

    unsafe extern "RustQt" {
        #[inherit]
        fn update(self: Pin<&mut PhotoCanvas>);
    }

    impl cxx_qt::Threading for Fili {}
    impl cxx_qt::Constructor<()> for Fili {}
    // QQuickPaintedItem takes a QQuickItem parent, not the QObject of the default constructor; QML sets the parent itself
    impl cxx_qt::Constructor<()> for PhotoCanvas {}
    impl cxx_qt::Threading for PhotoCanvas {}
}

use std::{path::PathBuf, pin::Pin};

use cxx_qt::{CxxQtType, Threading};
use photocraft_engine::doc::adjust::CurvePoint;
use serde_json::json;
use cxx_qt_lib::{QColor, QImage, QImageFormat, QPainterRenderHint, QRect, QRectF, QString, c_void};

use crate::{
    document::{Document, flat_layers},
    render::{Frame, Renderer, Request},
    theme,
    view::View,
};

fn state_dir() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_default();
    PathBuf::from(std::env::var("XDG_STATE_HOME").unwrap_or_else(|_| format!("{home}/.local/state"))).join("filigrane")
}

/// The images opened last, newest first, in `recent.json` of the state folder of the application
fn recent_path() -> PathBuf {
    state_dir().join("fili-photocraft").join("recent.json")
}

fn read_recent() -> Vec<String> {
    std::fs::read_to_string(recent_path()).ok().and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default()
}

fn remember_recent(path: &str) {
    let mut list = read_recent();
    list.retain(|p| p != path);
    list.insert(0, path.to_string());
    list.truncate(12);
    let file = recent_path();
    if let Some(dir) = file.parent() {
        let _ = std::fs::create_dir_all(dir);
    }
    let _ = std::fs::write(file, serde_json::to_string(&list).unwrap_or_default());
}

fn read_light() -> bool {
    std::fs::read_to_string(state_dir().join("theme")).is_ok_and(|t| t.trim() == "light")
}

fn read_accent() -> String {
    std::fs::read_to_string(state_dir().join("accent")).map_or_else(|_| "default".into(), |t| t.trim().to_string())
}

/// Waits for changes in a directory (inotify, blocked on read: nothing wakes up while nothing changes) and calls `then`
/// until it returns false.
fn watch_dir(dir: PathBuf, then: impl Fn() -> bool + Send + 'static) {
    std::thread::spawn(move || {
        let _ = std::fs::create_dir_all(&dir);
        let Some(mut events) = crate::sys::inotify(&dir, libc::IN_CLOSE_WRITE | libc::IN_MOVED_TO | libc::IN_CREATE) else {
            return;
        };
        let mut buf = [0u8; 4096];
        while matches!(std::io::Read::read(&mut events, &mut buf), Ok(n) if n > 0) && then() {}
    });
}

#[derive(Default)]
pub struct FiliRust {
    light: bool,
    accent: QString,
    settings_rev: i32,
    key_nav: bool,
}

impl cxx_qt::Initialize for qobject::Fili {
    fn initialize(mut self: Pin<&mut Self>) {
        self.as_mut().rust_mut().light = read_light();
        self.as_mut().rust_mut().accent = QString::from(&read_accent());
        let qt = self.qt_thread();
        if let Some(dir) = theme::path().parent() {
            watch_dir(dir.to_path_buf(), move || {
                qt.queue(|mut f| {
                    let rev = f.settings_rev.wrapping_add(1);
                    f.as_mut().rust_mut().settings_rev = rev;
                    f.as_mut().theme_changed();
                })
                .is_ok()
            });
        }
        let qt = self.qt_thread();
        watch_dir(state_dir(), move || {
            let (light, accent) = (read_light(), read_accent());
            qt.queue(move |mut f| {
                if f.light != light || f.accent.to_string() != accent {
                    f.as_mut().rust_mut().light = light;
                    f.as_mut().rust_mut().accent = QString::from(&accent);
                    f.as_mut().theme_changed();
                }
            })
            .is_ok()
        });
        // Commands from `fili-photocraft ctl`
        let qt = self.qt_thread();
        crate::ctl::serve(move |id, verb, arg| {
            let _ = qt.queue(move |mut f| f.as_mut().command(id, &QString::from(&verb), &QString::from(&arg)));
        });
    }
}

fn ui_file() -> PathBuf {
    state_dir().join("fili-photocraft").join("ui")
}

fn ui_get(text: &str, key: &str) -> String {
    text.lines().find_map(|l| l.split_once('=').filter(|(k, _)| *k == key).map(|(_, v)| v.trim().to_string())).unwrap_or_default()
}

// The same text with the key set (or removed when the value is empty)
fn ui_set(text: &str, key: &str, value: &str) -> String {
    let clean = |s: &str| s.replace(['\n', '\r'], " ");
    let (key, value) = (clean(key).replace('=', "-"), clean(value));
    let mut lines: Vec<String> = text.lines().filter(|l| l.split_once('=').is_none_or(|(k, _)| k != key)).map(String::from).collect();
    if !value.trim().is_empty() {
        lines.push(format!("{key}={}", value.trim()));
    }
    lines.sort();
    if lines.is_empty() { String::new() } else { lines.join("\n") + "\n" }
}

fn ui_store(key: &str, value: &str) {
    let path = ui_file();
    let text = ui_set(&std::fs::read_to_string(&path).unwrap_or_default(), key, value);
    if let Some(dir) = path.parent() {
        let _ = std::fs::create_dir_all(dir);
    }
    let _ = std::fs::write(path, text);
}

fn spawn_quiet(command: &mut std::process::Command) -> Option<std::process::Child> {
    command.stdin(std::process::Stdio::null()).stdout(std::process::Stdio::null()).stderr(std::process::Stdio::null()).spawn().ok()
}

// QML invokables: cxx-qt exposes them as methods of the object, used or not
#[expect(clippy::unused_self)]
impl qobject::Fili {
    pub fn footer(&self) -> bool {
        theme::window_part("footer", &std::env::args().skip(1).collect::<Vec<_>>())
    }

    pub fn ui_state(&self, key: &QString) -> QString {
        QString::from(&ui_get(&std::fs::read_to_string(ui_file()).unwrap_or_default(), &key.to_string()))
    }

    pub fn set_ui_state(&self, key: &QString, value: &QString) {
        ui_store(&key.to_string(), &value.to_string());
    }

    pub fn copy_text(&self, text: &QString) {
        use std::io::Write;
        if let Ok(mut c) = std::process::Command::new("wl-copy").stdin(std::process::Stdio::piped()).stdout(std::process::Stdio::null()).stderr(std::process::Stdio::null()).spawn()
            && let Some(mut stdin) = c.stdin.take()
        {
            let _ = stdin.write_all(text.to_string().as_bytes());
        }
    }

    pub fn logs(&self, since: i32) -> QString {
        let (seq, entries) = crate::logs::since(u64::from(since.max(0).unsigned_abs()));
        QString::from(&json!({ "seq": seq, "entries": entries }).to_string())
    }

    pub fn log_file(&self) -> QString {
        QString::from(&crate::logs::path().display().to_string())
    }

    pub fn clear_logs(&self) {
        crate::logs::clear();
    }

    /// The files opened last (newest first) as JSON, the ones that are gone left out
    pub fn recent_files(&self) -> QString {
        let list: Vec<String> = read_recent().into_iter().filter(|p| std::path::Path::new(p).is_file()).collect();
        QString::from(&serde_json::to_string(&list).unwrap_or_else(|_| "[]".into()))
    }

    pub fn run_batch(&self, actions: &QString, input: &QString, output: &QString, format: &QString, quality: i32) -> bool {
        let (actions, input, output, format) = (actions.to_string(), input.to_string(), output.to_string(), format.to_string());
        if actions.is_empty() || input.is_empty() || output.is_empty() {
            return false;
        }
        let mut cmd = std::process::Command::new("photocraft-cli");
        cmd.args(["batch", "--actions", &actions, "--in", &input, "--out", &output]);
        if !format.is_empty() {
            cmd.args(["--format", &format]);
        }
        if quality > 0 {
            cmd.args(["--quality", &quality.to_string()]);
        }
        let Some(mut child) = spawn_quiet(&mut cmd) else { return false };
        std::thread::spawn(move || {
            let ok = child.wait().is_ok_and(|s| s.success());
            let (title, body) = if ok { ("PhotoCraft", format!("Batch finished: {output}")) } else { ("PhotoCraft", "Batch failed (see photocraft-cli batch)".to_string()) };
            let _ = std::process::Command::new("notify-send").args([title, &body]).status();
        });
        true
    }

    pub fn autosave_dir(&self) -> QString {
        let dir = state_dir().join("fili-photocraft").join("autosave");
        let _ = std::fs::create_dir_all(&dir);
        QString::from(&dir.display().to_string())
    }

    pub fn open_settings(&self) {
        // The file is optional: a first opening writes a commented one so that there is something to edit
        let file = crate::theme::path();
        if !file.exists() {
            if let Some(dir) = file.parent() {
                let _ = std::fs::create_dir_all(dir);
            }
            let _ = std::fs::write(
                &file,
                "# PhotoCraft settings (optional). The theme keys live in [theme], see ~/.config/filigrane/theme.toml.\n\n[brush]\n# Starting values of the painting tools\n# size = 24        # pixels, 1 to 200\n# hardness = 80    # percent\n# opacity = 100    # percent\n# flow = 100       # percent\n\n[view]\n# Rulers along the top and the left of the image (View > Rulers)\n# rulers = true\n# units = \"px\"   # rulers in px, in, cm or mm\n\n[autosave]\n# A copy of the document in hand is saved this often (minutes) in ~/.local/state/filigrane/fili-photocraft/autosave; 0 or absent: off\n# minutes = 5\n",
            );
        }
        spawn_quiet(std::process::Command::new("xdg-open").arg(file));
    }

    pub fn setting(&self, section: &QString, key: &QString) -> QString {
        QString::from(&crate::theme::setting(&section.to_string(), &key.to_string()))
    }

    pub fn open_path(&self, path: &QString) {
        spawn_quiet(std::process::Command::new("xdg-open").arg(path.to_string()));
    }

    pub fn ask_lia(&self) {
        if let Some(mut child) = spawn_quiet(std::process::Command::new("fili-ai").arg("here")) {
            std::thread::spawn(move || child.wait());
        }
    }

    pub fn lia_available(&self) -> bool {
        std::env::var_os("PATH").is_some_and(|p| std::env::split_paths(&p).any(|d| d.join("fili-ai-daemon").is_file()))
    }

    pub fn report_problem(&self, text: &QString) -> QString {
        let said = text.to_string();
        let message = if said.trim().is_empty() { "Problem reported from the Debug panel".to_string() } else { said };
        QString::from(&crate::logs::incident("manual", &message, true).unwrap_or_default())
    }

    pub fn reply(&self, id: i32, answer: &QString) {
        crate::ctl::reply(id, &answer.to_string());
    }

    pub fn about_rows(&self) -> QString {
        let version = option_env!("FILI_PHOTOCRAFT_GIT").map(str::to_string).unwrap_or_else(|| env!("CARGO_PKG_VERSION").to_string());
        let rows = [
            ("Also known as", "fili-photocraft".to_string()),
            ("Part of", "Filigrane".to_string()),
            ("Version", version),
            ("Engine", "PhotoCraft (MIT or Apache-2.0)".to_string()),
        ];
        let json: Vec<String> = rows.iter().map(|(k, v)| format!("[{k:?},{v:?}]")).collect();
        QString::from(&format!("[{}]", json.join(",")))
    }

    pub fn theme_json(&self) -> QString {
        QString::from(&theme::theme_json())
    }

    pub fn tr(&self, text: &QString) -> QString {
        QString::from(crate::i18n::tr(&text.to_string()))
    }

    pub fn start_file(&self) -> QString {
        QString::from(&std::env::args().nth(1).unwrap_or_default())
    }
}

#[derive(Default)]
// Independent flags of the canvas state, not a state machine
#[allow(clippy::struct_excessive_bools)]
pub struct PhotoCanvasRust {
    doc: Document,
    view: View,
    renderer: Option<Renderer>,
    frame: Option<Frame>,
    generation: u64,
    // What the last request asked for: a repaint that changes nothing composites nothing
    last_request: Option<(u64, crate::view::Rect, u32, u32)>,
    previewing: bool,
    preview_selects: bool,
    // The rows of the layers list without their pictures, the picture files made so far (layer id → URL) and which run made them
    rows: serde_json::Value,
    thumbs: std::collections::HashMap<u64, String>,
    thumb_run: u64,
    revision: u64,
    title: QString,
    info: QString,
    timing: QString,
    error: QString,
    layers: QString,
    selection: QString,
    selection_outline: QString,
    navigator: QString,
    history: QString,
    loaded: bool,
    can_undo: bool,
    can_redo: bool,
    zoom: f64,
    view_key: QString,
}

impl cxx_qt::Initialize for qobject::PhotoCanvas {
    fn initialize(self: Pin<&mut Self>) {}
}

// The QImage only borrows the pixels of the frame for the time of one paint
extern "C" fn keep_pixels(_: *mut c_void) {}

// QML invokables: cxx-qt exposes them as methods of the object, used or not
#[expect(clippy::unused_self)]
impl qobject::PhotoCanvas {
    /// Asks the render thread for what the view shows now
    fn schedule(mut self: Pin<&mut Self>) {
        let Some((rect, w, h)) = self.view.visible() else { return };
        let wanted = (self.revision, rect, w, h);
        if self.last_request == Some(wanted) {
            return;
        }
        let Some(doc) = self.doc.snapshot() else { return };
        if self.renderer.is_none() {
            let qt = self.qt_thread();
            let renderer = Renderer::start(move |frame| qt.queue(move |canvas| canvas.frame_ready(frame)).is_ok());
            self.as_mut().rust_mut().renderer = Some(renderer);
        }
        let generation = self.generation + 1;
        {
            let mut r = self.as_mut().rust_mut();
            r.generation = generation;
            r.last_request = Some(wanted);
        }
        if let Some(renderer) = &self.renderer {
            renderer.request(Request { generation, doc, rect, w, h });
        }
    }

    fn frame_ready(mut self: Pin<&mut Self>, frame: Frame) {
        if self.frame.as_ref().is_some_and(|f| f.generation > frame.generation) {
            return;
        }
        let timing = format!("composite {} ms", frame.ms);
        {
            let mut r = self.as_mut().rust_mut();
            r.timing = QString::from(&timing);
            r.frame = Some(frame);
        }
        self.as_mut().changed();
        self.update();
    }

    /// The view moved: the old frame is drawn at its new place at once, the sharp one follows
    fn view_changed(mut self: Pin<&mut Self>) {
        let zoom = self.view.zoom();
        let key = format!("{zoom}:{:?}", self.view.to_doc(0.0, 0.0));
        self.as_mut().rust_mut().zoom = zoom;
        self.as_mut().rust_mut().view_key = QString::from(&key);
        self.as_mut().changed();
        self.as_mut().update();
        self.schedule();
    }

    fn refresh(mut self: Pin<&mut Self>, error: Option<String>) {
        let detail = self.doc.detail();
        let layers = flat_layers(&detail["layers"]);
        let count = layers.as_array().map_or(0, Vec::len);
        let info = format!("{} × {} · {count} {}", detail["width"], detail["height"], if count == 1 { "layer" } else { "layers" });
        let (w, h) = (detail["width"].as_f64().unwrap_or(0.0), detail["height"].as_f64().unwrap_or(0.0));
        let bounds = self.doc.selection_bounds();
        {
            let mut r = self.as_mut().rust_mut();
            r.view.keep_document(w, h);
            r.revision = detail["revision"].as_u64().unwrap_or(r.revision + 1);
            r.title = QString::from(detail["name"].as_str().unwrap_or(""));
            r.info = QString::from(&info);
            r.error = QString::from(&error.unwrap_or_default());
            r.rows = layers;
            let (names, applied) = r.doc.history();
            r.history = QString::from(&json!({"names": names, "applied": applied, "snapshots": detail["snapshots"]}).to_string());
            r.selection = QString::from(&bounds.map(|b| format!("{b:?}")).unwrap_or_default());
            r.selection_outline = QString::from(&if bounds.is_some() { serde_json::to_string(&r.doc.selection_outline()).unwrap_or_default() } else { String::new() });
            r.loaded = !detail.as_object().is_none_or(serde_json::Map::is_empty);
            r.can_undo = detail["canUndo"].as_bool().unwrap_or(false);
            r.can_redo = detail["canRedo"].as_bool().unwrap_or(false);
        }
        self.as_mut().publish_layers();
        self.as_mut().make_thumbnails();
        self.view_changed();
    }

    /// The rows of the list with the pictures known so far
    fn publish_layers(mut self: Pin<&mut Self>) {
        // A copy: the stored rows stay without the pictures, which change on their own
        let mut rows = self.rows.clone();
        let mut locks = self.doc.snapshot().map(|d| crate::document::layer_locks(&d)).unwrap_or_default();
        for row in rows.as_array_mut().into_iter().flatten() {
            if let Some(l) = row["id"].as_u64().and_then(|id| locks.remove(&id)) {
                row["locks"] = l;
            }
            if let Some(url) = row["id"].as_u64().and_then(|id| self.thumbs.get(&id)) {
                row["thumbnail"] = serde_json::Value::String(url.clone());
            }
            if let Some(url) = row["id"].as_u64().and_then(|id| self.thumbs.get(&(crate::document::MASK_BIT | id))) {
                row["maskThumbnail"] = serde_json::Value::String(url.clone());
            }
        }
        self.as_mut().rust_mut().layers = QString::from(&rows.to_string());
    }

    /// Draws the pictures of the layers on another thread (the previous run is dropped when it is no longer the latest)
    fn make_thumbnails(mut self: Pin<&mut Self>) {
        let Some(doc) = self.doc.snapshot() else { return };
        let run = self.thumb_run + 1;
        self.as_mut().rust_mut().thumb_run = run;
        let qt = self.qt_thread();
        std::thread::spawn(move || {
            let dir = state_dir().join("fili-photocraft").join("thumbnails");
            let _ = std::fs::create_dir_all(&dir);
            // Pictures of earlier runs: the ones still shown stay readable until the new list replaces them (older than a minute go)
            for old in std::fs::read_dir(&dir).into_iter().flatten().flatten() {
                if old.metadata().and_then(|m| m.modified()).ok().and_then(|t| t.elapsed().ok()).is_some_and(|age| age.as_secs() > 60) {
                    let _ = std::fs::remove_file(old.path());
                }
            }
            let mut made = std::collections::HashMap::new();
            for (id, w, h, pixels) in crate::document::layer_thumbnails(&doc, 64).into_iter().chain(crate::document::mask_thumbnails(&doc, 64)) {
                let path = dir.join(format!("{id}-{run}.bmp"));
                if std::fs::write(&path, crate::document::bmp(w, h, &pixels)).is_ok() {
                    made.insert(id, format!("file://{}", path.display()));
                }
            }
            let picture = photocraft_compose::thumbnail(&doc, 220);
            let nav = dir.join(format!("navigator-{run}.bmp"));
            let nav = std::fs::write(&nav, crate::document::bmp(picture.width, picture.height, &picture.pixels)).ok().map(|()| format!("file://{}", nav.display()));
            let _ = qt.queue(move |mut canvas| {
                if canvas.thumb_run == run {
                    canvas.as_mut().rust_mut().navigator = QString::from(&nav.unwrap_or_default());
                    canvas.as_mut().rust_mut().thumbs = made;
                    canvas.as_mut().publish_layers();
                    canvas.changed();
                }
            });
        });
    }

    pub fn open(mut self: Pin<&mut Self>, path: &QString) {
        let path = path.to_string();
        let path = path.strip_prefix("file://").unwrap_or(&path).to_string();
        let result = self.as_mut().rust_mut().doc.open(std::path::Path::new(&path));
        if result.is_ok() {
            remember_recent(&path);
            let detail = self.doc.detail();
            let (w, h) = (detail["width"].as_f64().unwrap_or(0.0), detail["height"].as_f64().unwrap_or(0.0));
            let mut r = self.as_mut().rust_mut();
            r.view.set_document(w, h);
            r.frame = None;
            r.last_request = None;
        }
        self.refresh(result.err());
    }

    pub fn run(mut self: Pin<&mut Self>, id: &QString, params: &QString) {
        let result = serde_json::from_str(&params.to_string())
            .map_err(|e| e.to_string())
            .and_then(|p| self.as_mut().rust_mut().doc.execute(&id.to_string(), p));
        self.refresh(result.err());
    }

    pub fn save_in_place(mut self: Pin<&mut Self>, path: &QString) {
        let params = serde_json::json!({ "path": path.to_string(), "overwrite": true });
        let result = self.as_mut().rust_mut().doc.execute("file.saveACopy", params).map(|()| self.as_mut().rust_mut().doc.mark_saved());
        self.refresh(result.err());
    }

    pub fn curve_samples(&self, points: &QString) -> QString {
        let pairs: Vec<[f64; 2]> = serde_json::from_str(&points.to_string()).unwrap_or_default();
        // 0..=255 scaled to 0..=1: f32 is precise enough for a curve point
        #[allow(clippy::cast_possible_truncation)]
        let points: Vec<CurvePoint> = pairs.iter().map(|p| CurvePoint { input: (p[0] / 255.0) as f32, output: (p[1] / 255.0) as f32 }).collect();
        let samples = photocraft_compose::adjust::curve_samples::<129>(&points);
        QString::from(&serde_json::to_string(&samples).unwrap_or_else(|_| "[]".into()))
    }

    pub fn preview(mut self: Pin<&mut Self>, id: &QString, params: &QString) {
        self.as_mut().drop_preview();
        let Ok(params) = serde_json::from_str(&params.to_string()) else { return };
        if self.as_mut().rust_mut().doc.execute(&id.to_string(), params).is_ok() {
            self.as_mut().rust_mut().previewing = true;
            self.sync_revision();
        }
    }

    pub fn end_preview(mut self: Pin<&mut Self>) {
        if self.as_mut().drop_preview() {
            self.as_mut().sync_revision();
            if self.preview_selects {
                self.as_mut().rust_mut().preview_selects = false;
                self.publish_selection();
            }
        }
    }

    pub fn preview_selection(mut self: Pin<&mut Self>, id: &QString, params: &QString) {
        self.as_mut().preview(id, params);
        if self.previewing {
            self.as_mut().rust_mut().preview_selects = true;
            self.publish_selection();
        }
    }

    /// The bounds and the edges of the selection as they are now
    fn publish_selection(mut self: Pin<&mut Self>) {
        let bounds = self.doc.selection_bounds();
        {
            let mut r = self.as_mut().rust_mut();
            r.selection = QString::from(&bounds.map(|b| format!("{b:?}")).unwrap_or_default());
            r.selection_outline = QString::from(&if bounds.is_some() { serde_json::to_string(&r.doc.selection_outline()).unwrap_or_default() } else { String::new() });
        }
        self.as_mut().changed();
    }

    /// Undoes the preview in progress, if any
    fn drop_preview(mut self: Pin<&mut Self>) -> bool {
        if !self.previewing {
            return false;
        }
        let mut r = self.as_mut().rust_mut();
        r.previewing = false;
        r.doc.undo();
        true
    }

    /// The picture changed without a refresh of the lists: new revision, new frame
    fn sync_revision(mut self: Pin<&mut Self>) {
        let revision = self.doc.detail()["revision"].as_u64().unwrap_or(self.revision + 1);
        self.as_mut().rust_mut().revision = revision;
        self.view_changed();
    }

    pub fn undo(mut self: Pin<&mut Self>) {
        self.as_mut().rust_mut().doc.undo();
        self.refresh(None);
    }

    pub fn redo(mut self: Pin<&mut Self>) {
        self.as_mut().rust_mut().doc.redo();
        self.refresh(None);
    }

    pub fn viewport(mut self: Pin<&mut Self>, width: f64, height: f64, dpr: f64) {
        self.as_mut().rust_mut().view.set_item(width, height, dpr);
        self.view_changed();
    }

    pub fn histogram(&self, channel: &QString) -> QString {
        let Some(doc) = self.doc.snapshot() else { return QString::from("[]") };
        let image = photocraft_compose::thumbnail(&doc, 400);
        let channel = channel.to_string();
        let mut bins = [0u32; 256];
        for p in image.pixels.as_chunks::<4>().0 {
            if p[3] == 0 {
                continue;
            }
            let v = match channel.as_str() {
                "red" => u32::from(p[0]),
                "green" => u32::from(p[1]),
                "blue" => u32::from(p[2]),
                _ => (u32::from(p[0]) * 299 + u32::from(p[1]) * 587 + u32::from(p[2]) * 114) / 1000,
            };
            bins[v.min(255) as usize] += 1;
        }
        // The tallest bin would flatten the rest: the graph is scaled to the 99th percentile
        let mut sorted = bins;
        sorted.sort_unstable();
        // Bars of a graph: f32 precision is plenty for a count of pixels
        #[allow(clippy::cast_precision_loss)]
        let values: Vec<f32> = {
            let top = (sorted[252] as f32).max(1.0);
            bins.iter().map(|&b| (b as f32 / top).min(1.0)).collect()
        };
        QString::from(&json!(values).to_string())
    }

    pub fn pixel_at(&self, x: f64, y: f64) -> QString {
        let Some(doc) = self.doc.snapshot() else { return QString::default() };
        // `as` saturates: a point far off the image stays off it
        #[allow(clippy::cast_possible_truncation)]
        let (x, y) = (x.floor() as i32, y.floor() as i32);
        let b = doc.bounds();
        if x < b.x0 || y < b.y0 || x >= b.x1 || y >= b.y1 {
            return QString::default();
        }
        let image = photocraft_compose::render_reduced_rect(&doc, photocraft_engine::doc::Rect::new(x, y, x + 1, y + 1), 1, 1).to_rgba8();
        match image.pixels.get(0..3) {
            Some(p) => QString::from(&format!("#{:02x}{:02x}{:02x}", p[0], p[1], p[2])),
            None => QString::default(),
        }
    }

    pub fn to_item(&self, x: f64, y: f64) -> QString {
        let (x, y) = self.view.to_item(x, y);
        QString::from(&format!("[{x},{y}]"))
    }

    pub fn ask(mut self: Pin<&mut Self>, id: &QString, params: &QString) -> QString {
        let params = serde_json::from_str(&params.to_string()).unwrap_or_else(|_| json!({}));
        let answer = self.as_mut().rust_mut().doc.query(&id.to_string(), params);
        QString::from(&answer.map_or_else(|_| "null".to_string(), |v| v.to_string()))
    }

    /// The history keeps the states already applied: going back is undoing down to the one asked for
    pub fn history_goto(mut self: Pin<&mut Self>, index: i32) {
        let (names, _) = self.doc.history();
        let last = i32::try_from(names.as_array().map_or(0, Vec::len)).unwrap_or(i32::MAX) - 1;
        for _ in index.max(0)..last {
            self.as_mut().rust_mut().doc.undo();
        }
        self.refresh(None);
    }

    pub fn to_doc(&self, x: f64, y: f64) -> QString {
        let (x, y) = self.view.to_doc(x, y);
        QString::from(&format!("[{x},{y}]"))
    }

    pub fn center_on(mut self: Pin<&mut Self>, x: f64, y: f64) {
        self.as_mut().rust_mut().view.center_on(x, y);
        self.view_changed();
    }

    pub fn zoom_at(mut self: Pin<&mut Self>, factor: f64, x: f64, y: f64) {
        self.as_mut().rust_mut().view.zoom_at(factor, x, y);
        self.view_changed();
    }

    pub fn zoom_fit(mut self: Pin<&mut Self>) {
        self.as_mut().rust_mut().view.zoom_fit();
        self.view_changed();
    }

    pub fn zoom_actual(mut self: Pin<&mut Self>) {
        self.as_mut().rust_mut().view.zoom_actual();
        self.view_changed();
    }

    pub fn pan_by(mut self: Pin<&mut Self>, dx: f64, dy: f64) {
        self.as_mut().rust_mut().view.pan(dx, dy);
        self.view_changed();
    }

    /// # Safety
    /// Qt calls it with a painter that is active for the whole call.
    pub unsafe fn paint(self: Pin<&mut Self>, painter: *mut qobject::QPainter) {
        let Some(frame) = &self.frame else { return };
        // Sizes in usize: w * h * 4 overflows an i32 from 23 megapixels
        let (Ok(w), Ok(h)) = (usize::try_from(frame.w), usize::try_from(frame.h)) else { return };
        if w == 0 || h == 0 || w.checked_mul(h).and_then(|n| n.checked_mul(4)).is_none_or(|n| frame.pixels.len() < n) {
            return;
        }
        // SAFETY: Qt passes a valid painter, or null (handled by as_mut), active and not aliased for the whole call
        let Some(painter) = (unsafe { painter.as_mut() }) else { return };
        // SAFETY: the QPainter is owned by Qt and never moved while we hold it
        let mut painter = unsafe { Pin::new_unchecked(painter) };
        let (x0, y0, x1, y1) = frame.rect;
        let a = self.view.to_item(f64::from(x0), f64::from(y0));
        let b = self.view.to_item(f64::from(x1), f64::from(y1));
        // Item coordinates on screen: `as` saturates, far outside the item is still outside
        #[allow(clippy::cast_possible_truncation)]
        let (left, top, right, bottom) = (a.0.round() as i32, a.1.round() as i32, b.0.round() as i32, b.1.round() as i32);
        let target = QRect::new(left, top, right - left, bottom - top);
        if !frame.opaque {
            // Transparency: the usual checkerboard, only where the image is
            const CELL: i32 = 10;
            let (light, dark) = (QColor::from_rgb(200, 200, 200), QColor::from_rgb(156, 156, 156));
            let (w, h) = (target.width(), target.height());
            for row in 0..=(h / CELL) {
                for col in 0..=(w / CELL) {
                    let (cw, ch) = (CELL.min(w - col * CELL), CELL.min(h - row * CELL));
                    if cw > 0 && ch > 0 {
                        let cell = QRectF::new(f64::from(left + col * CELL), f64::from(top + row * CELL), f64::from(cw), f64::from(ch));
                        painter.as_mut().fill_rect(&cell, if (row + col) % 2 == 0 { &light } else { &dark });
                    }
                }
            }
        }
        // Pixels stay square from 200 %, so that they can be read
        painter.as_mut().set_render_hint(QPainterRenderHint::SmoothPixmapTransform, self.view.zoom() < 2.0);
        // SAFETY: the pixels outlive `image`, dropped at the end of this call, and are tightly packed RGBA8 (length checked
        // above)
        let image = unsafe { QImage::from_raw_parts(frame.pixels.as_ptr(), frame.w, frame.h, QImageFormat::Format_RGBA8888, keep_pixels, std::ptr::null_mut()) };
        painter.as_mut().draw_image(&target, &image);
    }
}
