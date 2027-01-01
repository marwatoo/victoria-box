pragma Singleton
import QtQuick
import Quickshell

// Where the panel sits and how much room it takes: a flat panel across the bottom of the screen, like Linux Mint / Cinnamon
// (Menu button, desktops, the window list in the middle, tray + indicators, the clock at the far right). Popups open upwards from it.
//
// Everything that has to know where the panel is (the panel itself, the popup cards, toasts, the OSD) reads the numbers
// below instead of assuming a position.
Singleton {
    id: root

    // ---------------------------------------------------------------- geometry
    readonly property bool atBottom: true        // the panel is on the bottom edge: popups open upwards from it
    // Settings > Appearance > Bar height rules; the Mint panel is a little taller than that
    readonly property int barH: Math.round(Settings.barHeight * 1.15)
    readonly property int marginEdge: 0          // gap between the panel and the screen edge
    readonly property int marginSide: 0          // gap at the left and right ends

    readonly property int edgeInset: marginEdge + barH   // how much of the bottom edge the panel uses
    readonly property int topInset: 0
    readonly property int bottomInset: edgeInset
    readonly property int popupInset: edgeInset + 6      // where popup cards start, measured from the bottom edge

    // toasts stay in the top right corner, near the corner
    readonly property int toastTop: 12
}
