import QtQuick
import qs

// the colour roles one card wears: neutral, fresh (on the accent container)
// or critical (on the error container). every part of a card reads these
QtObject {
    id: tones

    property bool fresh: false
    property bool critical: false
    // false where the card sits on someone else's surface (a popup is the
    // bar pill itself): the marks still turn, the ground stays neutral
    property bool tonalSurface: true
    property color base: Theme.bgHover

    readonly property bool tonal: tones.tonalSurface && (tones.critical || tones.fresh)
    readonly property color surface: !tones.tonalSurface ? tones.base : (tones.critical ? Theme.errorContainer : (tones.fresh ? Theme.accentContainer : tones.base))
    readonly property color ink: !tones.tonal ? Theme.text : (tones.critical ? Theme.fgErrorContainer : Theme.fgAccentContainer)
    readonly property color subInk: tones.tonal ? Theme._mix(tones.ink, tones.surface, 0.2) : Theme.subtext
    readonly property color dimInk: tones.tonal ? Theme._mix(tones.ink, tones.surface, 0.38) : Theme.subtextDim
    // the app name reads in the card's own accent
    readonly property color tint: tones.critical ? (tones.tonal ? tones.ink : Theme.error) : (tones.tonal ? tones.ink : Theme.accent)
    // the card's own colour a step towards the middle: reads on any card
    // without bringing a colour of its own
    readonly property real surfaceTone: Theme.toneOf(tones.surface)
    readonly property color step: Theme.atTone(Theme.alpha(tones.surface, 1), tones.surfaceTone + (tones.surfaceTone < 50 ? 7 : -7))
    // the inks are fooInk, never onFoo: beside a `foo` an `onFoo` parses as
    // a change handler, loses its binding and reads black
    // pills (actions, the count): the step with the accent on it; on a tonal
    // card they turn the card inside out, which holds in light mode too
    readonly property color fill: tones.tonal ? tones.ink : (tones.critical ? Theme.error : tones.step)
    readonly property color fillInk: tones.tonal ? tones.surface : (tones.critical ? Theme.fgError : Theme.accent)
    // the circle the app's icon sits in
    readonly property color disc: tones.step
    readonly property color discInk: tones.tonal ? tones.ink : (tones.critical ? Theme.error : Theme.accent)
    // a commit (send): the solid accent, or the card turned inside out on a tonal one
    readonly property color commit: tones.tonal ? tones.ink : (tones.critical ? Theme.error : Theme.accent)
    readonly property color commitInk: tones.tonal ? tones.surface : (tones.critical ? Theme.fgError : Theme.fgAccent)
    readonly property color track: tones.tonal ? Theme._mix(tones.surface, tones.ink, 0.16) : Theme.bgActive
    readonly property color progress: tones.critical ? (tones.tonal ? tones.ink : Theme.error) : (tones.tonal ? tones.ink : Theme.accent)
}
