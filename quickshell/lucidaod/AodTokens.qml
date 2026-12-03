import QtQuick
import qs

// the lock's token names (LockTokens), toned for a black screen: the shared
// clock and date parts draw from this, so the face reads the same in light
// mode as in dark
QtObject {
    id: tk

    readonly property color _hue: Theme.cPrimary
    readonly property color _alt: Theme.tertiary
    readonly property bool isLight: false
    readonly property color clockHour: Theme.atTone(tk._hue, 92)
    readonly property color accent: Theme.atTone(tk._hue, 80)
    readonly property color accentMuted: Theme.atTone(tk._hue, 64)
    readonly property color accentContainer: Theme.atTone(tk._hue, 22)
    readonly property color fgAccentContainer: Theme.atTone(tk._hue, 88)
    readonly property color altAccent: Theme.atTone(tk._alt, 78)
    readonly property color altContainer: Theme.atTone(tk._alt, 20)
    readonly property color fgAltContainer: Theme.atTone(tk._alt, 88)
    readonly property color text: Theme.atTone(Theme.cOnSurface, 88)
    readonly property color subtext: Theme.atTone(Theme.cOnSurfaceVariant, 70)
    readonly property color subtextDim: Theme.atTone(Theme.cOnSurfaceVariant, 50)
    readonly property color card: Theme.atTone(Theme.cOnSurfaceVariant, 9)
    readonly property color cardHigh: Theme.atTone(Theme.cOnSurfaceVariant, 15)
    readonly property color error: Theme.atTone(Theme.error, 70)

    readonly property string fontFamily: Theme.fontFamily
    readonly property int fontBodyMd: Theme.fontBodyMd
    readonly property int fontBodyLg: Theme.fontBodyLg
    readonly property int fontTitleMd: Theme.fontTitleMd
    readonly property int fontTitleLg: Theme.fontTitleLg
    readonly property int fontHeadlineMd: Theme.fontHeadlineMd

    function dp(px) {
        return Theme.dp(px);
    }

    function ms(d) {
        return Theme.ms(d);
    }

    function axes(px, wght, rond) {
        return Theme.axes(px, wght, rond);
    }

    function alpha(c, a) {
        return Theme.alpha(c, a);
    }

}
