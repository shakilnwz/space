import QtQuick
import Quickshell
import Quickshell.Io
import "WindowModel.js" as WindowModel

// Queries Hyprland's native IPC in a single batched call so Space always sees
// current geometry, tiled layout (including scrolling workspaces), hidden tab
// state, and monitor rectangles even before Quickshell's bindings settle.
QtObject {
    id: root

    property var clientsByAddress: ({})
    property var workspaceLayouts: ({})
    property var workspaceMeta: ({})
    property var monitors: []
    property int revision: 0
    property bool queued: false
    property string lastRawBatch: ""

    function clearRawCache() {
        root.lastRawBatch = "";
    }

    function splitJsonValues(raw) {
        var text = String(raw || "");
        var parts = [];
        var depth = 0;
        var inString = false;
        var escape = false;
        var start = -1;
        for (var i = 0; i < text.length; i++) {
            var ch = text.charAt(i);
            if (inString) {
                if (escape)
                    escape = false;
                else if (ch === "\\")
                    escape = true;
                else if (ch === "\"")
                    inString = false;
                continue;
            }
            if (ch === "\"") {
                inString = true;
                continue;
            }
            if (ch === "[" || ch === "{") {
                if (depth === 0)
                    start = i;
                depth++;
            } else if (ch === "]" || ch === "}") {
                if (depth > 0) {
                    depth--;
                    if (depth === 0 && start >= 0) {
                        parts.push(text.slice(start, i + 1));
                        start = -1;
                    }
                }
            }
        }
        return parts;
    }

    function applyBatch(raw) {
        try {
            var payload = String(raw || "");
            if (payload === root.lastRawBatch && root.revision > 0)
                return false;
            var chunks = root.splitJsonValues(payload);
            if (chunks.length < 3)
                return false;
            var clients = JSON.parse(chunks[0]);
            var workspaces = JSON.parse(chunks[1]);
            var monitors = JSON.parse(chunks[2]);
            if (!Array.isArray(clients) || !Array.isArray(workspaces) || !Array.isArray(monitors))
                return false;

            var nextClients = {};
            for (var c = 0; c < clients.length; c++) {
                var client = clients[c];
                if (!client || typeof client !== "object")
                    continue;
                var addr = WindowModel.normalizeAddress(client.address);
                if (addr)
                    nextClients[addr] = client;
            }

            var nextLayouts = {};
            var nextMeta = {};
            for (var w = 0; w < workspaces.length; w++) {
                var ws = workspaces[w];
                if (!ws || typeof ws !== "object")
                    continue;
                var idKey = String(ws.id);
                var layout = String(ws.tiledLayout || "").toLowerCase();
                nextLayouts[idKey] = layout;
                nextMeta[idKey] = {
                    id: Number(ws.id),
                    name: String(ws.name || ws.id || ""),
                    monitor: String(ws.monitor || ""),
                    tiledLayout: layout,
                    windows: Number(ws.windows) || 0,
                    hasfullscreen: Boolean(ws.hasfullscreen)
                };
            }

            root.clientsByAddress = nextClients;
            root.workspaceLayouts = nextLayouts;
            root.workspaceMeta = nextMeta;
            root.monitors = monitors;
            root.lastRawBatch = payload;
            root.revision++;
            return true;
        } catch (error) {
            return false;
        }
    }

    function refresh() {
        if (!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
            return;
        refreshTimer.restart();
    }

    function refreshNow() {
        if (!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
            return;
        refreshTimer.stop();
        if (query.running) {
            root.queued = true;
            return;
        }
        query.running = true;
    }

    property Timer refreshTimer: Timer {
        interval: 40
        onTriggered: root.refreshNow()
    }

    property Process query: Process {
        command: ["hyprctl", "-j", "--batch", "clients; workspaces; monitors"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.applyBatch(text)
        }
        onExited: function () {
            if (root.queued) {
                root.queued = false;
                root.refreshNow();
            }
        }
    }
}
