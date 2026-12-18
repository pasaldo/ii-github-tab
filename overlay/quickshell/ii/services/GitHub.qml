pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

/**
 * GitHub account data for the GitHub tab of the ii left sidebar.
 *
 * - Own config (no Config.qml changes):
 *     ~/.config/illogical-impulse/github/config.json
 * - Cache:
 *     ~/.local/state/quickshell/user/github/cache.json
 * - Token:
 *     stored in the login keyring via secret-tool (service "ii-github-tab").
 *     The fallback `gh auth token` is handled by scripts/github/fetch.py.
 */
Singleton {
    id: root

    // ── Paths ────────────────────────────────────────────────────────────
    readonly property string configDir: `${Directories.shellConfig}/github`
    readonly property string configPath: `${root.configDir}/config.json`
    readonly property string cacheDir: `${Directories.state}/user/github`
    readonly property string cachePath: `${root.cacheDir}/cache.json`
    readonly property string fetchScript: Quickshell.shellPath("scripts/github/fetch.py")

    // ── User config (mirrors config.json) ────────────────────────────────
    property bool enabled: true
    property string username: ""
    property int refreshInterval: 10 // minutes

    // ── Runtime state ────────────────────────────────────────────────────
    property bool ready: false
    property bool loading: false
    property bool authenticated: false
    property string error: ""        // "", no-token, auth, rate-limit, not-found, network, http, unknown
    property string errorDetail: ""
    property var profile: ({})
    property var repos: []
    property var events: []
    property var contributions: null
    property var warnings: []
    property var rate: ({})
    property double lastUpdated: 0   // epoch ms
    property double lastAttempt: 0
    property bool hasCache: false
    property int loadedCacheSchema: 0
    readonly property int cacheSchema: 2

    // ── Keyring / token UI state ─────────────────────────────────────────
    property bool tokenExists: false
    property string tokenFeedback: "" // "", saving, saved, cleared, error
    property string pendingToken: ""

    // ── Derived values ───────────────────────────────────────────────────
    readonly property string displayName: root.profile.name || root.profile.login || root.username || "GitHub"
    readonly property bool hasAccountData: ((root.profile.login ?? "").length > 0)
    readonly property bool hasContributions: root.contributions !== null
        && typeof root.contributions === "object"
        && Array.isArray(root.contributions.weeks)
        && root.contributions.weeks.length > 0

    signal refreshed()

    // ── Config persistence ───────────────────────────────────────────────
    property bool configFinished: false
    property alias configOptions: configAdapter

    function saveConfig() {
        root.configOptions.enabled = root.enabled;
        root.configOptions.username = root.username;
        root.configOptions.refreshInterval = Math.max(1, Math.min(1440, Math.round(root.refreshInterval)));
        configFileView.writeAdapter();
    }

    function setEnabled(value) {
        if (root.enabled === value) return;
        root.enabled = value;
        root.saveConfig();
        if (value) root.ensureFresh();
    }

    function setUsername(value) {
        const name = (value ?? "").trim().replace(/^@+/, "");
        if (name === root.username) return;
        root.username = name;
        root.saveConfig();
        root.refresh();
    }

    function setRefreshInterval(value) {
        const minutes = Math.max(1, Math.min(1440, Math.round(value)));
        if (minutes === root.refreshInterval) return;
        root.refreshInterval = minutes;
        root.saveConfig();
    }

    function beginConfigLoad() {
        if (root.configFinished) return;
        root.configFinished = true;
        cacheFileView.reload();
    }

    Component.onCompleted: {
        dirsProc.running = true;
        tokenCheckProc.running = true;
    }

    Process {
        id: dirsProc
        command: ["mkdir", "-p", root.configDir, root.cacheDir]
        onExited: (exitCode, exitStatus) => configFileView.reload()
    }

    FileView {
        id: configFileView
        path: Qt.resolvedUrl(root.configPath)
        onLoaded: {
            root.enabled = root.configOptions.enabled;
            root.username = root.configOptions.username ?? "";
            root.refreshInterval = Math.max(1, root.configOptions.refreshInterval || 10);
            root.beginConfigLoad();
        }
        onLoadFailed: error => {
            if (error == FileViewError.FileNotFound) {
                configFileView.writeAdapter();
            } else {
                console.error("[GitHub] Could not load config:", error);
            }
            root.beginConfigLoad();
        }
        JsonAdapter {
            id: configAdapter
            property bool enabled: true
            property string username: ""
            property int refreshInterval: 10
        }
    }

    // ── Cache ────────────────────────────────────────────────────────────
    FileView {
        id: cacheFileView
        path: Qt.resolvedUrl(root.cachePath)
        onLoaded: {
            root.applyCache(cacheFileView.text());
            root.ready = true;
        }
        onLoadFailed: error => {
            if (error != FileViewError.FileNotFound)
                console.warn("[GitHub] Could not load cache:", error);
            root.ready = true;
        }
    }

    function applyCache(text) {
        if (!text || text.length === 0) return;
        try {
            const data = JSON.parse(text);
            if (!data || typeof data !== "object") return;
            root.authenticated = !!data.authenticated;
            root.profile = (data.profile && typeof data.profile === "object") ? data.profile : ({});
            root.repos = Array.isArray(data.repos) ? data.repos : [];
            root.events = Array.isArray(data.events) ? data.events : [];
            root.contributions = (data.contributions && typeof data.contributions === "object"
                && Array.isArray(data.contributions.weeks)) ? data.contributions : null;
            root.warnings = Array.isArray(data.warnings) ? data.warnings : [];
            root.rate = (data.rate && typeof data.rate === "object") ? data.rate : ({});
            root.lastUpdated = typeof data.lastUpdated === "number" ? data.lastUpdated : 0;
            root.loadedCacheSchema = typeof data.schema === "number" ? data.schema : 1;
            root.hasCache = ((root.profile.login ?? "").length > 0) || root.repos.length > 0;
        } catch (e) {
            console.warn("[GitHub] Ignoring invalid cache:", e);
        }
    }

    function saveCache(data) {
        try {
            cacheFileView.setText(JSON.stringify(data));
        } catch (e) {
            console.warn("[GitHub] Could not write cache:", e);
        }
    }

    // ── Fetching ─────────────────────────────────────────────────────────
    function refresh() {
        if (!root.ready || root.loading || !root.enabled) return;
        root.loading = true;
        root.error = "";
        root.errorDetail = "";
        root.lastAttempt = Date.now();
        fetchProcess.handled = false;
        fetchProcess.err = "";
        const command = ["python3", root.fetchScript];
        if (root.username.length > 0) {
            command.push("--username", root.username);
        }
        fetchProcess.command = command;
        fetchProcess.running = true;
    }

    function ensureFresh() {
        if (!root.ready || root.loading || !root.enabled) return;
        const now = Date.now();
        if (now - root.lastAttempt < 5000) return;
        const intervalMs = Math.max(1, root.refreshInterval) * 60 * 1000;
        if (root.hasCache && root.loadedCacheSchema >= root.cacheSchema && root.lastUpdated > 0
                && (now - root.lastUpdated) < intervalMs
                && root.error === "") {
            return;
        }
        root.refresh();
    }

    function handleFetchResult(text, stderrText, exitCode) {
        if (!text || text.trim().length === 0) {
            root.error = "network";
            root.errorDetail = stderrText && stderrText.trim().length > 0
                ? stderrText.trim()
                : `El script de consulta terminó con código ${exitCode}`;
            console.error("[GitHub] Fetch failed:", root.errorDetail);
            return;
        }
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            root.error = "unknown";
            root.errorDetail = "Respuesta inválida del script de consulta";
            console.error("[GitHub] Invalid JSON:", text);
            return;
        }
        if (!data.ok) {
            root.error = data.error || "unknown";
            root.errorDetail = data.message || "";
            if (data.rate) root.rate = data.rate;
            if (data.error === "no-token" || data.error === "auth")
                root.authenticated = false;
            return;
        }
        root.error = "";
        root.errorDetail = "";
        root.authenticated = !!data.authenticated;
        root.profile = (data.profile && typeof data.profile === "object") ? data.profile : ({});
        root.repos = Array.isArray(data.repos) ? data.repos : [];
        root.events = Array.isArray(data.events) ? data.events : [];
        root.contributions = (data.contributions && typeof data.contributions === "object"
            && Array.isArray(data.contributions.weeks)) ? data.contributions : null;
        root.warnings = Array.isArray(data.warnings) ? data.warnings : [];
        root.rate = (data.rate && typeof data.rate === "object") ? data.rate : ({});
        root.lastUpdated = data.fetchedAt || Date.now();
        root.loadedCacheSchema = root.cacheSchema;
        root.hasCache = ((root.profile.login ?? "").length > 0) || root.repos.length > 0;
        root.saveCache({
            schema: root.cacheSchema,
            authenticated: root.authenticated,
            profile: root.profile,
            repos: root.repos,
            events: root.events,
            contributions: root.contributions,
            warnings: root.warnings,
            rate: root.rate,
            lastUpdated: root.lastUpdated
        });
        root.refreshed();
    }

    // ── Token management (keyring via secret-tool) ───────────────────────
    Process {
        id: tokenCheckProc
        command: ["bash", "-c", "secret-tool lookup service ii-github-tab >/dev/null 2>&1"]
        onExited: (exitCode, exitStatus) => root.tokenExists = (exitCode === 0)
    }

    Process {
        id: storeTokenProc
        command: ["secret-tool", "store", "--label=ii-github-tab GitHub token", "service", "ii-github-tab"]
        onRunningChanged: {
            if (storeTokenProc.running) {
                storeTokenProc.write(root.pendingToken);
                storeTokenProc.stdinEnabled = false;
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.pendingToken = "";
            if (exitCode === 0) {
                root.tokenExists = true;
                root.tokenFeedback = "saved";
                root.refresh();
            } else {
                root.tokenFeedback = "error";
            }
        }
    }

    Process {
        id: clearTokenProc
        command: ["secret-tool", "clear", "service", "ii-github-tab"]
        onExited: (exitCode, exitStatus) => {
            root.tokenExists = false;
            root.authenticated = false;
            root.tokenFeedback = exitCode === 0 ? "cleared" : "error";
            root.refresh();
        }
    }

    function saveToken(value) {
        const token = (value ?? "").trim();
        if (token.length === 0) return;
        root.pendingToken = token;
        root.tokenFeedback = "saving";
        storeTokenProc.stdinEnabled = true;
        storeTokenProc.running = true;
    }

    function clearToken() {
        root.tokenFeedback = "saving";
        clearTokenProc.running = true;
    }

    Process {
        id: fetchProcess
        property string err: ""
        property bool handled: false
        stdout: StdioCollector {
            id: fetchStdout
            onStreamFinished: {
                if (fetchProcess.handled) return;
                fetchProcess.handled = true;
                root.loading = false;
                root.handleFetchResult(text, fetchProcess.err, 0);
            }
        }
        stderr: StdioCollector {
            id: fetchStderr
            onStreamFinished: fetchProcess.err = text;
        }
        onExited: (exitCode, exitStatus) => {
            if (fetchProcess.handled) return;
            fetchProcess.handled = true;
            root.loading = false;
            root.handleFetchResult(fetchStdout.text, fetchProcess.err, exitCode);
        }
    }

    // ── Formatting helpers ───────────────────────────────────────────────
    function formatRelativeTime(ms) {
        if (!ms || ms <= 0) return "";
        const diff = Math.max(0, Date.now() - ms);
        const minutes = Math.floor(diff / 60000);
        if (minutes < 1) return "ahora mismo";
        if (minutes < 60) return `hace ${minutes} min`;
        const hours = Math.floor(minutes / 60);
        if (hours < 24) return `hace ${hours} h`;
        const days = Math.floor(hours / 24);
        if (days < 30) return `hace ${days} d`;
        const months = Math.floor(days / 30);
        if (months < 12) return `hace ${months} mes${months === 1 ? "" : "es"}`;
        const years = Math.floor(days / 365);
        return `hace ${years} año${years === 1 ? "" : "s"}`;
    }

    function formatNumber(value) {
        const n = Number(value ?? 0);
        if (!isFinite(n)) return "0";
        return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ".");
    }

    function formatDay(iso) {
        const parts = String(iso ?? "").split("-");
        if (parts.length !== 3) return String(iso ?? "");
        const months = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"];
        const month = parseInt(parts[1], 10) - 1;
        const day = parseInt(parts[2], 10);
        return `${day} ${months[month] ?? ""} ${parts[0]}`;
    }

    function rateResetLabel() {
        const reset = root.rate ? root.rate.reset : 0;
        if (!reset) return "";
        const date = new Date(reset * 1000);
        const hours = String(date.getHours()).padStart(2, "0");
        const minutes = String(date.getMinutes()).padStart(2, "0");
        return `${hours}:${minutes}`;
    }
}
