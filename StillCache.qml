import QtQuick
import Quickshell
import Quickshell.Io

// Compact tmpfs still cache keyed by normalized window address. Saves
// downscaled JPEG snapshots on demand so offscreen, minimized, or hidden
// windows keep crisp previews without retaining full GPU textures in RAM.
QtObject {
    id: root

    property string cacheDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/snxz-space/stills"
    property int maxEntries: 32
    property int minSaveIntervalMs: 5000
    property var entries: ({})
    property var order: []
    property int revision: 0
    property int count: 0
    property bool dirReady: false
    property var pendingSaves: []

    function isFresh(address) {
        var addr = root.normalizeAddress(address);
        var entry = addr ? root.entries[addr] : null;
        if (!entry || !(Number(entry.updatedAt) > 0))
            return false;
        return (Date.now() - Number(entry.updatedAt)) < root.minSaveIntervalMs;
    }

    function normalizeAddress(address) {
        var raw = String(address || "").trim();
        if (/^0x[0-9a-fA-F]+$/.test(raw))
            return raw.toLowerCase();
        if (/^[0-9a-fA-F]+$/.test(raw))
            return "0x" + raw.toLowerCase();
        return "";
    }

    function fileUrlForPath(filePath) {
        var path = String(filePath || "");
        if (!path)
            return "";
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function prepare() {
        if (root.dirReady || !root.cacheDir || mkdirProcess.running)
            return;
        mkdirProcess.command = ["mkdir", "-p", "--", root.cacheDir];
        mkdirProcess.running = true;
    }

    function urlFor(address) {
        var rev = root.revision;
        var addr = root.normalizeAddress(address);
        var entry = addr ? root.entries[addr] : null;
        if (!entry || !entry.path || rev < 0)
            return "";
        return root.fileUrlForPath(entry.path) + "?v=" + String(entry.version || 0);
    }

    function saveGrab(address, grabResult, force) {
        var addr = root.normalizeAddress(address);
        if (!addr || !grabResult || typeof grabResult.saveToFile !== "function")
            return false;
        if (!force && root.isFresh(addr))
            return false;
        if (!root.dirReady) {
            var filtered = [];
            for (var i = 0; i < root.pendingSaves.length; i++) {
                if (root.pendingSaves[i].address !== addr)
                    filtered.push(root.pendingSaves[i]);
            }
            filtered.push({ address: addr, result: grabResult });
            if (filtered.length > root.maxEntries)
                filtered.splice(0, filtered.length - root.maxEntries);
            root.pendingSaves = filtered;
            root.prepare();
            return true;
        }
        return root.writeGrab(addr, grabResult);
    }

    function writeGrab(addr, grabResult) {
        var path = root.cacheDir + "/" + addr + ".jpg";
        var ok = false;
        try {
            ok = Boolean(grabResult.saveToFile(path));
        } catch (error) {
            ok = false;
        }
        if (!ok)
            return false;

        var nextEntries = Object.assign({}, root.entries);
        var prev = nextEntries[addr];
        var nextVersion = prev ? (Number(prev.version) || 0) + 1 : 1;
        nextEntries[addr] = { path: path, version: nextVersion, updatedAt: Date.now() };

        var nextOrder = root.order.filter(function (item) { return item !== addr; });
        nextOrder.push(addr);

        var evictedPaths = [];
        while (nextOrder.length > Math.max(1, root.maxEntries)) {
            var oldest = nextOrder.shift();
            if (nextEntries[oldest] && nextEntries[oldest].path)
                evictedPaths.push(nextEntries[oldest].path);
            delete nextEntries[oldest];
        }

        root.entries = nextEntries;
        root.order = nextOrder;
        root.count = nextOrder.length;
        root.revision++;

        if (evictedPaths.length > 0)
            Quickshell.execDetached(["rm", "-f", "--"].concat(evictedPaths));
        return true;
    }

    function prune(liveAddresses) {
        var live = liveAddresses || {};
        var removedPaths = [];
        var nextEntries = {};
        var nextOrder = [];
        for (var i = 0; i < root.order.length; i++) {
            var addr = root.order[i];
            var entry = root.entries[addr];
            if (live[addr]) {
                nextOrder.push(addr);
                if (entry)
                    nextEntries[addr] = entry;
            } else if (entry && entry.path) {
                removedPaths.push(entry.path);
            }
        }
        if (removedPaths.length === 0)
            return;
        root.entries = nextEntries;
        root.order = nextOrder;
        root.count = nextOrder.length;
        root.revision++;
        Quickshell.execDetached(["rm", "-f", "--"].concat(removedPaths));
    }

    function clearAll() {
        var paths = [];
        for (var i = 0; i < root.order.length; i++) {
            var entry = root.entries[root.order[i]];
            if (entry && entry.path)
                paths.push(entry.path);
        }
        root.entries = ({});
        root.order = [];
        root.count = 0;
        root.revision++;
        if (paths.length > 0)
            Quickshell.execDetached(["rm", "-f", "--"].concat(paths));
    }

    property Process mkdirProcess: Process {
        onExited: function (exitCode) {
            if (exitCode !== 0) {
                root.pendingSaves = [];
                return;
            }
            root.dirReady = true;
            var batch = root.pendingSaves;
            root.pendingSaves = [];
            for (var i = 0; i < batch.length; i++)
                root.writeGrab(batch[i].address, batch[i].result);
        }
    }
}
