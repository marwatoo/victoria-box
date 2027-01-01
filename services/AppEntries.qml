pragma Singleton
import QtQuick
import Quickshell

// Finds the desktop entry behind an id or a window: used by the window list, its menu and the browser remote.
Singleton {
    id: root

    // ---------------------------------------------------------------- installed apps
    readonly property var tables: {
        const byId = {}, byClass = {}, byName = {};
        const list = Launcher.apps;
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            const id = String(e.id || "").toLowerCase();
            if (id !== "") byId[id] = e;
            const sc = String(e.startupClass || "").toLowerCase();
            if (sc !== "" && !byClass[sc]) byClass[sc] = e;
            const nm = String(e.name || "").toLowerCase();
            if (nm !== "" && !byName[nm]) byName[nm] = e;
        }
        return { byId: byId, byClass: byClass, byName: byName };
    }

    function entryById(id) { return tables.byId[String(id || "").toLowerCase()] || null; }

    // the desktop entry that belongs to a window's app id ("firefox", "org.mozilla.firefox", "Alacritty"...)
    // X11: the window class ("Firefox", "Alacritty") first, then its instance name ("Navigator", "alacritty")
    function entryForAppId(appId, instance) {
        return lookupOne(appId) || (instance && String(instance).toLowerCase() !== String(appId || "").toLowerCase() ? lookupOne(instance) : null);
    }
    function lookupOne(name) {
        const a = String(name || "").toLowerCase();
        if (a === "") return null;
        const t = tables;
        if (t.byId[a]) return t.byId[a];
        if (t.byClass[a]) return t.byClass[a];
        for (const id in t.byId) if (id.endsWith("." + a) || a.endsWith("." + id)) return t.byId[id];
        if (t.byName[a]) return t.byName[a];
        if (typeof DesktopEntries.heuristicLookup === "function") {
            const h = DesktopEntries.heuristicLookup(String(name));
            if (h) return h;
        }
        return null;
    }
}
