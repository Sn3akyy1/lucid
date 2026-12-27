import QtQuick
import Quickshell
import Quickshell.Io
pragma Singleton

Singleton {
    id: root

    property string themeName: "matugen"
    // false until the palette file has actually been parsed; every colour below
    // is a fallback until then
    property bool paletteLoaded: false
    // palette swaps crossfade: PaletteFade snapshots each window on
    // recolourRequested, holding the swap until its grab lands, then fades the
    // snapshot out on recoloured. one wallpaper fade long, to move with it
    readonly property int recolourMs: pf.motionScale > 0 ? 1000 : 0
    property int _recolourHolds: 0
    property bool recolourPending: false
    // true from the moment a held swap lands until its colours are all in:
    // every colour Behavior sits it out, so PaletteFade's capture after the swap
    // holds the new colours already rather than ones still on their way
    property bool paletteSwap: false
    property bool _fading: false

    signal recolourRequested()
    // the new palette's colours are in place and not yet drawn
    signal paletteSwapped()
    signal recoloured()

    function holdRecolour() {
        root._recolourHolds++;
    }

    function releaseRecolour() {
        root._recolourHolds--;
        if (root._recolourHolds <= 0 && root.recolourPending)
            root._commitRecolour();
    }

    function _beginRecolour() {
        if (!root.paletteLoaded || root.recolourMs <= 0) {
            paletteFile.reload();
            return;
        }
        root.recolourPending = true;
        root._recolourHolds = 0;
        root.recolourRequested();
        // a window fading across the swap holds it, synchronously, above
        root._fading = root._recolourHolds > 0;
        if (root._recolourHolds <= 0)
            root._commitRecolour();
        else
            recolourTimeout.restart();
    }

    function _swapped() {
        root.paletteSwap = false;
        root._fading = false;
        root.recoloured();
    }

    function _commitRecolour() {
        recolourTimeout.stop();
        root.recolourPending = false;
        root._recolourHolds = 0;
        // set before the colours move, so no Behavior reads it late
        root.paletteSwap = root._fading;
        paletteFile.reload();
    }
    // read off the palette, never off the pref: whatever is in the cache decides,
    // so the shell never renders light rules against a palette still being regenerated
    readonly property bool isLight: root.toneOf(root.cSurface) > 50
    // +1 dark, -1 light. every "lighter means more elevated" derivation flips on it
    readonly property int _dir: root.isLight ? -1 : 1
    property real pillDarkness: pf.surfaceDarkness >= 0 ? pf.surfaceDarkness : 0
    // light surfaces come out of matugen near-white, so the accent is what keeps
    // them from reading as flat paper. k also sets how far `surface()` walks off
    // white (k * _tintLift); below ~0.6 the ramp never leaves the tones where no hue can exist
    // the installer's seed tints the surfaces too, dark mode included
    readonly property real surfaceTint: Math.max(root._seeded ? 0.7 : 0, pf.surfaceTint >= 0 ? pf.surfaceTint : (root.isLight ? 0.7 : 0))
    property real accentPunch: pf.accentPunch
    readonly property real motionBaseline: 1.125
    readonly property real motionScale: pf.motionScale * root.motionBaseline
    // Settings > General > Liquid edges: how far the bar, its panels and the
    // screen edges melt together, 0 while it is off or nothing animates
    readonly property real liquid: pf.liquidMotion && pf.motionScale > 0 ? Math.max(0.5, Math.min(2, pf.liquidAmount === undefined ? 1 : pf.liquidAmount)) : 0
    // the old spring wobble is retired; every easing stays on its plain curve
    readonly property real jelly: 0
    // the ramp below is authored a step large; 1.00x renders it at 0.9
    readonly property real typeBaseline: 0.9
    // the interface size setting. every authored pixel in the shell goes
    // through dp(), so 1.00x is the shipped layout exactly
    readonly property real uiScale: Math.max(0.7, Math.min(1.3, pf.uiScale || 1))
    // Settings > General > Corner rounding: 0 is square, 1 as shipped, 1.5 rounder
    readonly property real cornerScale: Math.max(0, Math.min(1.5, pf.cornerScale === undefined ? 1 : pf.cornerScale))
    readonly property real fontScale: pf.fontScale * root.typeBaseline * root.uiScale
    // Settings > Bar > Content size: what the modules draw on the bar, apart from
    // the bar's own height. their open panels keep dp() and fs()
    readonly property real barContent: Math.max(0.8, Math.min(1.4, pf.barContentScale || 1))
    readonly property real blurAmount: blurAdapter.value || 0

    function setBlurAmount(v) {
        blurAdapter.value = v;
    }
    readonly property real _toneShift: root.pillDarkness * 3
    readonly property real _tintLift: 10
    readonly property real _tintTarget: 0.13
    // the raw containers come back as muddy mid-tones, so the family is rebuilt:
    // hue and chroma from the palette's own container - not the surface, which on
    // pywal can sit a quadrant off the accent and put a violet card beside rose
    // digits - dropped to a deep tone with pale ink over it
    readonly property color _containerSeed: m.primary_container !== "" ? root.cPrimaryContainer : root.cSurface
    readonly property real _containerHue: 0
    // the card has to beat the panel it lands on, and a palette that keeps its
    // colour in the surface family rather than the accent leaves a fixed tone and
    // chroma reading as a dark dull patch on a bright one. both are held a step
    // off the ramp's own top rung instead, which lands back on the old constants
    // wherever that ramp is the near-neutral dark one the shell assumes
    readonly property real _containerSatFloor: 0.22
    // only the card fill has to keep up with a vivid panel. the same lift applied
    // to everything containerFill builds sent tertiary neon at tone 80
    readonly property real _cardSatFloor: root.isLight ? root._containerSatFloor : Math.min(1, Math.max(root._containerSatFloor, root.mHigh.hslSaturation * 1.15))
    readonly property real _containerTone: root.isLight ? 30 : Math.max(30, root.toneOf(root.mHigh) + 2)
    readonly property real _containerInkTone: Math.min(98, Math.max(90, root._containerTone + 45))
    // tertiary keeps its own identity a step warm of the accent, so the three
    // container roles are still telling apart without leaving the pinks
    readonly property real _tertiaryHue: 14
    // the accent families still fan out for anything drawn as ink or a mark, but
    // every filled container is one colour: three hues of card on one screen is
    // what made the badge, the button and the card look unrelated
    readonly property real _secondaryHue: -20
    readonly property real _rampShift: root.surfaceTint <= 0 ? 0 : (root.isLight ? Math.max(0, root.toneOf(root.cLowest) - (100 - root.surfaceTint * root._tintLift)) : -(root.surfaceTint * root._tintLift))

    // set by the graphical installer to tint the accent from its screenshots; unset in the shell
    property color seed: "transparent"
    // the scheme the colours come from; the installer points it at its own light or dark one
    property string palettePath: Quickshell.env("HOME") + "/.cache/quickshell/matugen.json"
    readonly property bool _seeded: root.seed.a > 0
    readonly property color cPrimary: root._seeded ? root.atTone(root.seed, root.isLight ? 40 : 80) : m.primary
    readonly property color cOnPrimary: root._seeded ? root.atTone(root.seed, root.isLight ? 100 : 20) : m.on_primary
    readonly property color cPrimaryContainer: root._seeded ? root.atTone(root.seed, root.isLight ? 90 : 30) : m.primary_container
    readonly property color cOnPrimaryContainer: root._seeded ? root.atTone(root.seed, root.isLight ? 10 : 90) : m.on_primary_container
    readonly property color cSecondary: m.secondary
    readonly property color cSecondaryContainer: m.secondary_container
    readonly property color cTertiary: m.tertiary
    readonly property color cOnTertiary: m.on_tertiary
    readonly property color cError: m.error
    readonly property color cOnError: m.on_error
    readonly property color cErrorContainer: m.error_container
    readonly property color cSurface: m.surface
    readonly property color cOnSurface: m.on_surface
    readonly property color cSurfaceVariant: m.surface_variant
    readonly property color cOnSurfaceVariant: m.on_surface_variant
    readonly property color cLowest: m.surface_container_lowest
    readonly property color cLow: m.surface_container_low
    readonly property color cContainer: m.surface_container
    readonly property color cHigh: m.surface_container_high
    readonly property color cHighest: m.surface_container_highest
    readonly property color cOutline: m.outline
    readonly property color cOutlineVariant: m.outline_variant
    readonly property color cInverseSurface: m.inverse_surface
    readonly property color cShadow: m.shadow
    readonly property color cScrim: m.scrim
    readonly property color cOnSecondary: m.on_secondary !== "" ? m.on_secondary : root.atTone(root.cSecondary, root.isLight ? 100 : 20)
    readonly property color cOnSecondaryContainer: m.on_secondary_container !== "" ? m.on_secondary_container : root.atTone(root.cSecondary, root.isLight ? 10 : 90)
    readonly property color cTertiaryContainer: m.tertiary_container !== "" ? m.tertiary_container : root.atTone(root.cTertiary, root.isLight ? 90 : 30)
    readonly property color cOnTertiaryContainer: m.on_tertiary_container !== "" ? m.on_tertiary_container : root.atTone(root.cTertiary, root.isLight ? 10 : 90)
    readonly property color cOnErrorContainer: m.on_error_container !== "" ? m.on_error_container : root.atTone(root.cError, root.isLight ? 10 : 90)
    readonly property color cSurfaceBright: m.surface_bright !== "" ? m.surface_bright : root.isLight ? root.atTone(root.cLowest, root.toneOf(root.cLowest) - 2) : root.atTone(root.cHighest, root.toneOf(root.cHighest) + 2)
    readonly property color cInverseOnSurface: m.inverse_on_surface !== "" ? m.inverse_on_surface : root.atTone(root.cSurface, root.isLight ? 95 : 20)
    readonly property color cInversePrimary: m.inverse_primary !== "" ? m.inverse_primary : root.atTone(root.cPrimary, root.isLight ? 80 : 40)

    // the m3 surface ladder, after the darkness shift and the light-mode tint.
    // the shell's own panels sit on `container`; what they hold climbs from there
    readonly property color mSurface: root.surface(root.cSurface, root._toneShift)
    readonly property color mLowest: root.surface(root.cLowest, root._toneShift)
    readonly property color mLow: root.surface(root.cLow, root._toneShift)
    readonly property color mContainer: root.surface(root.cContainer, root._toneShift)
    readonly property color mHigh: root.surface(root.cHigh, root._toneShift)
    readonly property color mHighest: root.surface(root.cHighest, root._toneShift)
    readonly property color mBright: root.surface(root.cSurfaceBright, root._toneShift)

    readonly property color bg: root.alpha(root.mContainer, 1 - root.blurAmount * 0.85)
    readonly property color bgTransparent: root.alpha(root.bg, 0)
    readonly property color bgOpaque: root.mContainer
    readonly property color bgSunken: root.mLow
    readonly property color bgTile: root.mHigh
    readonly property color bgHover: root.mHighest
    readonly property color bgActive: root.atTone(root.mHighest, root.toneOf(root.mHighest) + root._dir * 3)
    readonly property color bgHigh: root.mHighest
    readonly property color bgBright: root.mBright
    readonly property color bgTrack: root.mHighest
    readonly property color dockItem: root.atTone(root.bgOpaque, root.toneOf(root.bgOpaque) + root._dir * 4)
    readonly property color text: root.cOnSurface
    readonly property color subtext: root.cOnSurfaceVariant
    readonly property color subtextDim: root.tint(root.atTone(root.cOnSurfaceVariant, root.isLight ? 50 : 65), 1.5)
    readonly property color accent: root.accentPunch === 1 ? root.cPrimary : root.atTone(root.cPrimary, root.toneOf(root.cPrimary) + root._dir * (root.accentPunch - 1) * 9)
    readonly property color accentHover: root.atTone(root.accent, Math.max(0, Math.min(100, root.toneOf(root.accent) + root._dir * 6)))
    readonly property color accentPressed: root.atTone(root.accent, Math.max(0, Math.min(100, root.toneOf(root.accent) - root._dir * 6)))
    // NB: these cannot be named on<Role>. A property `onFoo` declared beside a
    // property `foo` is parsed as a signal-handler assignment, so the binding is
    // silently dropped and the colour stays black. Keep the fg prefix.
    // one ink for everything sitting on a filled surface, so a badge, a chip and
    // the clock all read as the same family. taking it from each fill's own hue
    // gave every one of them a different dark colour. the surface hue at a deep
    // tone, never the raw surface, which is near-black on some palettes
    readonly property color fgOnFill: root.containerFill(root._containerSeed, root.isLight ? 98 : 20)
    readonly property color fgAccent: root.fgOnFill
    readonly property color accentContainer: root.containerFill(root._containerSeed, root._containerTone, root._cardSatFloor)
    readonly property color fgAccentContainer: root.containerInk(root._containerSeed)
    readonly property color accentMuted: root.atTone(root.withSat(root.cPrimary, 0.55), (root.toneOf(root.cPrimary) + root.toneOf(root.cOnSurfaceVariant)) / 2)
    readonly property color accentBorder: root.alpha(root.accent, 0.45)
    readonly property bool hasTonalContainers: m.on_secondary_container !== ""
    readonly property color secondaryContainer: root.accentContainer
    readonly property color fgSecondaryContainer: root.fgAccentContainer
    readonly property color tertiaryContainer: root.accentContainer
    readonly property color fgTertiaryContainer: root.fgAccentContainer
    readonly property color outline: root.tint(root.cOutlineVariant, 1.8)
    // the wallpaper's neutrals come back grey, which is the one thing on screen
    // with no colour in it. pull them onto the accent's hue, tone held
    readonly property color outlineStrong: root.tint(root.cOutline, 1.8)
    readonly property color error: root.cError
    readonly property color fgError: root.fgOnFill
    readonly property color errorContainer: root.containerFill(root.cError, root._containerTone, root._cardSatFloor)
    readonly property color fgErrorContainer: root.containerInk(root.cError)
    readonly property color success: root.isGreenish(root.cTertiary) ? root.cTertiary : root.statusHue(145)
    readonly property color fgSuccess: root.fgOnFill
    readonly property color warning: root.statusHue(45)
    // a refusal (a wrong password) in the palette's own voice: the stock error
    // hue drawn toward the accent's by half the gap, at most 15 degrees (m3's
    // harmonize), then given the lightness and colourfulness of the accent's own
    // roles, so the rose sits beside the accent family at its strength, never
    // louder. (by tone it came back full red: red clips first as it brightens)
    readonly property real wrongHue: {
        var a = root.accent;
        var h = root.cError.hslHue < 0 ? 0 : root.cError.hslHue * 360;
        if (a.hslHue >= 0) {
            var d = ((a.hslHue * 360 - h + 540) % 360) - 180;
            h += (d < 0 ? -1 : 1) * Math.min(Math.abs(d) * 0.5, 15);
        }
        return ((h % 360) + 360) % 360;
    }
    readonly property color wrong: Qt.hsla(root.wrongHue / 360, Math.max(0.3, Math.min(0.55, root.accent.hslSaturation)), root.accent.hslLightness, 1)
    readonly property color wrongContainer: Qt.hsla(root.wrongHue / 360, root.accentContainer.hslSaturation * 0.8, root.accentContainer.hslLightness, 1)
    readonly property color fgWrongContainer: Qt.hsla(root.wrongHue / 360, Math.min(0.6, root.fgAccentContainer.hslSaturation), root.fgAccentContainer.hslLightness, 1)
    readonly property color fgWarning: root.fgOnFill
    readonly property color shadow: root.cShadow
    readonly property color scrim: root.alpha(root.cScrim, 0.5)
    readonly property color inverseSurface: root.cInverseSurface
    readonly property color fgInverseSurface: root.tint(root.cInverseOnSurface, 1.6)
    readonly property color inversePrimary: root.cInversePrimary

    // m3 role names for new code; every surface above is one of these
    readonly property color primary: root.accent
    readonly property color fgPrimary: root.fgAccent
    readonly property color primaryContainer: root.accentContainer
    readonly property color fgPrimaryContainer: root.fgAccentContainer
    readonly property color secondary: root.containerFill(root.withHue(root.cPrimary, root._secondaryHue), root.toneOf(root.cSecondary))
    readonly property color fgSecondary: root.fgOnFill
    readonly property color tertiary: root.containerFill(root.withHue(root.cPrimary, root._tertiaryHue), root.isLight ? 42 : 80)
    readonly property color fgTertiary: root.fgOnFill
    // a hairline between siblings on one surface
    readonly property color divider: root.alpha(root.cOutlineVariant, root.isLight ? 0.7 : 0.55)

    readonly property real stateHover: 0.08
    readonly property real stateFocus: 0.1
    readonly property real statePressed: 0.1
    readonly property real stateDragged: 0.16
    readonly property real disabledContent: 0.38
    readonly property real disabledContainer: 0.12
    readonly property int radiusPill: 999
    readonly property int radiusXs: root.rad(8)
    readonly property int radiusSm: root.rad(12)
    readonly property int radiusMd: root.rad(16)
    readonly property int radiusLg: root.rad(20)
    readonly property int radiusXl: root.rad(28)

    // m3 shape scale, in dp
    readonly property int shapeNone: 0
    readonly property int shapeXs: root.dp(4)
    readonly property int shapeSm: root.rad(8)
    readonly property int shapeMd: root.rad(12)
    readonly property int shapeLg: root.rad(16)
    readonly property int shapeLgInc: root.rad(20)
    readonly property int shapeXl: root.rad(28)
    readonly property int shapeXlInc: root.rad(32)
    readonly property int shapeXxl: root.rad(48)
    readonly property int shapeFull: 999
    // where two members of one group meet
    readonly property int shapeJoin: root.dp(4)

    // m3 surface containers, under their spec names
    readonly property color surfaceLowest: root.mLowest
    readonly property color surfaceLow: root.mLow
    readonly property color surfaceContainer: root.mContainer
    readonly property color surfaceHigh: root.mHigh
    readonly property color surfaceHighest: root.mHighest

    readonly property real barMotionScale: root.motionScale * pf.barMotionScale
    readonly property int barDurQuick: Math.round(120 * root.barMotionScale)
    readonly property int barDurShort: Math.round(180 * root.barMotionScale)
    readonly property int barDurMedium: Math.round(280 * root.barMotionScale)
    readonly property int barDurLong: Math.round(400 * root.barMotionScale)
    readonly property int barDurEnter: Math.round(320 * root.barMotionScale)
    readonly property int barDurExit: Math.round(190 * root.barMotionScale)

    readonly property int durQuick: Math.round(120 * root.motionScale)
    readonly property int durShort: Math.round(180 * root.motionScale)
    readonly property int durMedium: Math.round(280 * root.motionScale)
    readonly property int durLong: Math.round(400 * root.motionScale)
    readonly property var easeEmphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property var easeEmphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]
    readonly property int durEnter: Math.round(320 * root.motionScale)
    readonly property int durExit: Math.round(190 * root.motionScale)
    readonly property int easeStandard: Easing.OutCubic
    readonly property int easeEmphasized: Easing.OutBack
    readonly property real emphasizedOvershoot: 0.7

    // m3 expressive motion. spatial curves overshoot, so they move content and
    // transforms only — never geometry a blur region or input mask tracks
    readonly property var curveStandard: [0.2, 0, 0, 1, 1, 1]
    readonly property var curveFastSpatial: [0.42, 1.67, 0.21, 0.9, 1, 1]
    readonly property var curveDefaultSpatial: [0.38, 1.21, 0.22, 1, 1, 1]
    readonly property var curveSlowSpatial: [0.39, 1.29, 0.35, 0.98, 1, 1]
    readonly property var curveEffects: [0.31, 0.94, 0.34, 1, 1, 1]
    readonly property int durFastSpatial: Math.round(350 * root.motionScale)
    readonly property int durDefaultSpatial: Math.round(500 * root.motionScale)
    readonly property int durSlowSpatial: Math.round(650 * root.motionScale)
    readonly property int durFastEffects: Math.round(150 * root.motionScale)
    readonly property int durDefaultEffects: Math.round(200 * root.motionScale)
    readonly property int durSlowEffects: Math.round(300 * root.motionScale)

    // "Google Sans" was the shipped default before the flex cut was bundled
    readonly property string fontFamily: (pf.fontFamily === "" || pf.fontFamily === "Google Sans") ? root.brandFamily : pf.fontFamily
    readonly property string brandFamily: flexLoader.status === FontLoader.Ready ? flexLoader.name : "Google Sans"
    readonly property bool flexActive: root.fontFamily === root.brandFamily && flexLoader.status === FontLoader.Ready

    readonly property int fontLabel: Math.round(11 * root.fontScale)
    readonly property int fontBody: Math.round(12 * root.fontScale)
    readonly property int fontTitle: Math.round(13 * root.fontScale)
    readonly property int fontHeadline: Math.round(15 * root.fontScale)

    // m3 type scale, trimmed one step for desktop density
    readonly property int fontDisplayLg: Math.round(52 * root.fontScale)
    readonly property int fontDisplayMd: Math.round(42 * root.fontScale)
    readonly property int fontDisplaySm: Math.round(32 * root.fontScale)
    readonly property int fontHeadlineLg: Math.round(30 * root.fontScale)
    readonly property int fontHeadlineMd: Math.round(26 * root.fontScale)
    readonly property int fontHeadlineSm: Math.round(22 * root.fontScale)
    readonly property int fontTitleLg: Math.round(19 * root.fontScale)
    readonly property int fontTitleMd: Math.round(16 * root.fontScale)
    readonly property int fontTitleSm: Math.round(14 * root.fontScale)
    readonly property int fontBodyLg: Math.round(15 * root.fontScale)
    readonly property int fontBodyMd: Math.round(13 * root.fontScale)
    readonly property int fontBodySm: Math.round(12 * root.fontScale)
    readonly property int fontLabelLg: Math.round(13 * root.fontScale)
    readonly property int fontLabelMd: Math.round(12 * root.fontScale)
    readonly property int fontLabelSm: Math.round(11 * root.fontScale)

    // role -> [px at 1.0x, weight, rounded]. emphasized roles go heavier, the
    // way m3 expressive does, and display numerals take the round terminals
    readonly property var typeRoles: ({
        "displayLarge": [52, 500, 100],
        "displayMedium": [42, 500, 100],
        "displaySmall": [32, 500, 60],
        "headlineLarge": [30, 500, 40],
        "headlineMedium": [26, 500, 30],
        "headlineSmall": [22, 500, 20],
        "titleLarge": [19, 500, 0],
        "titleMedium": [16, 560, 0],
        "titleSmall": [14, 560, 0],
        "bodyLarge": [15, 420, 0],
        "bodyMedium": [13, 420, 0],
        "bodySmall": [12, 420, 0],
        "labelLarge": [13, 560, 0],
        "labelMedium": [12, 560, 0],
        "labelSmall": [11, 560, 0]
    })

    function typeSize(role) {
        var r = root.typeRoles[role] || root.typeRoles.bodyMedium;
        return Math.round(r[0] * root.fontScale);
    }

    // typeSize() for a module's face on the bar
    function barType(role) {
        var r = root.typeRoles[role] || root.typeRoles.bodyMedium;
        return Math.round(r[0] * root.fontScale * root.barContent);
    }

    function typeWeight(role) {
        var r = root.typeRoles[role] || root.typeRoles.bodyMedium;
        return r[1];
    }

    function typeRound(role) {
        var r = root.typeRoles[role] || root.typeRoles.bodyMedium;
        return r[2];
    }

    // qt builds a font engine per distinct axis tuple and mmaps the whole flex
    // file for each one, so a free-running opsz costs rss per pixel size in use.
    // opsz only picks the optical master, never the rendered size, so snapping
    // it to a ladder is invisible and collapses the engines. the shipped file is
    // pinned to the three axes below, so GRAD and wdth are no longer asked for
    readonly property var _opszStops: [9, 13, 18, 28, 48, 96]

    function _snap(px) {
        var v = Math.max(6, Math.min(144, px));
        var best = root._opszStops[0];
        for (var i = 1; i < root._opszStops.length; i++) {
            if (Math.abs(root._opszStops[i] - v) < Math.abs(best - v))
                best = root._opszStops[i];

        }
        return best;
    }

    // the variable axes a flex text wants; empty for any other family, whose
    // weight then comes from font.weight as usual
    function axes(px, wght, rond) {
        if (!root.flexActive)
            return ({});

        return ({
            "wght": Math.round((wght || 400) / 25) * 25,
            "opsz": root._snap(px),
            "ROND": Math.round((rond || 0) / 10) * 10
        });
    }

    function fs(px) {
        return Math.round(px * root.fontScale);
    }

    function dp(px) {
        return Math.round(px * root.uiScale);
    }

    // dp() and fs() for a module's face on the bar, through its content size
    function barDp(px) {
        return Math.round(px * root.uiScale * root.barContent);
    }

    function barFs(px) {
        return Math.round(px * root.fontScale * root.barContent);
    }

    // a radius through the corner rounding dial as well as the interface size.
    // the slim ones under 8px are what they draw, and stay
    function rad(px) {
        return px < 8 ? root.dp(px) : Math.round(px * root.uiScale * root.cornerScale);
    }

    // a pill or a round control: half its short side, squaring off with the
    // dial below 100% and never rounder than a pill above it
    function pill(size) {
        return size / 2 * Math.min(1, root.cornerScale);
    }

    function ms(d) {
        return Math.round(d * root.motionScale);
    }

    function barMs(d) {
        return Math.round(d * root.barMotionScale);
    }

    function _lin(c) {
        return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
    }

    function _gam(c) {
        var v = c <= 0.0031308 ? c * 12.92 : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
        return Math.max(0, Math.min(1, v));
    }

    // relative luminance, 0..1
    function _y(c) {
        return 0.2126 * root._lin(c.r) + 0.7152 * root._lin(c.g) + 0.0722 * root._lin(c.b);
    }

    // m3 tone -> luminance
    function _yAt(t) {
        return t <= 8 ? t / 903.2963 : Math.pow((t + 16) / 116, 3);
    }

    // color -> m3 tone (0..100)
    // digits sit on the baseline, so centring a Text's line box leaves a number
    // riding high inside a badge. this is the correction as a fraction of the
    // pixel size, measured off whatever font is loaded
    readonly property real digitCenterOffset: {
        const tight = root._digitInk.tightBoundingRect;
        if (tight.height <= 0)
            return 0;

        return (((root._digitBox.descent - root._digitBox.ascent) / 2) - tight.y - tight.height / 2) / 100;
    }

    property TextMetrics _digitInk: TextMetrics {
        font.family: root.fontFamily
        font.pixelSize: 100
        font.bold: true
        // a flat-bottomed digit: round ones overshoot the baseline by design and
        // would drag the correction the wrong way
        text: "7"
    }

    property FontMetrics _digitBox: FontMetrics {
        font.family: root.fontFamily
        font.pixelSize: 100
        font.bold: true
    }

    function toneOf(c) {
        var y = root._y(c);
        return y <= 0.008856 ? y * 903.2963 : 116 * Math.pow(y, 1 / 3) - 16;
    }

    function atTone(c, t) {
        var tt = Math.max(0, Math.min(100, t));
        var target = root._yAt(tt);
        var y = root._y(c);
        if (y <= 0) {
            var g = root._gam(target);
            return Qt.rgba(g, g, g, c.a);
        }
        var k = target / y;
        var lr = root._lin(c.r) * k;
        var lg = root._lin(c.g) * k;
        var lb = root._lin(c.b) * k;
        var peak = Math.max(lr, lg, lb);
        if (peak > 1) {
            lr /= peak;
            lg /= peak;
            lb /= peak;
            var yb = 0.2126 * lr + 0.7152 * lg + 0.0722 * lb;
            var w = yb >= 1 ? 0 : Math.max(0, Math.min(1, (target - yb) / (1 - yb)));
            lr += (1 - lr) * w;
            lg += (1 - lg) * w;
            lb += (1 - lb) * w;
        }
        return Qt.rgba(root._gam(lr), root._gam(lg), root._gam(lb), c.a);
    }

    // one step of a tonal ramp. atTone on its own scales luminance, which bleeds
    // the colour out as it descends: a pink ends up a grey-brown and then black.
    // rebuilding the hue at mid lightness first keeps the ramp coloured all the
    // way down, and a neutral seed stays neutral because its saturation is kept
    function tonal(c, tone) {
        var h = c.hslHue;
        if (h < 0)
            return root.atTone(c, tone);

        // a faint seed has so little colour left by the bottom of the ramp that
        // it reads as charcoal, so the dark half gets its chroma back. a seed
        // already at full saturation clamps here and is untouched
        var lift = 1 + Math.max(0, (50 - tone) / 50) * 3;
        var s = Math.min(1, c.hslSaturation * lift);
        return root.atTone(Qt.hsla(h, s, 0.5, c.a), tone);
    }

    function shade(c, tones) {
        return tones === 0 ? c : root.atTone(c, root.toneOf(c) - tones);
    }

    // pull a neutral toward the accent's hue without moving it off its tone. the
    // blend is re-pinned afterwards so the elevation ladder keeps its spacing
    function tint(c, k) {
        if (k <= 0)
            return c;

        var h = root.cPrimary.hslHue;
        if (h < 0)
            return c;

        var t = root.toneOf(c);
        // floor the chroma: a wallpaper-derived accent is often nearly grey
        var pure = root.atTone(Qt.hsla(h, Math.max(0.55, Math.min(1, root.cPrimary.hslSaturation)), 0.55, 1), t);
        var head = root.chromaOf(pure);
        if (head <= 0.001)
            return c;

        var f = Math.min(1, k * root._tintTarget / head);
        var mx = root._mix(c, pure, f);
        return root.atTone(Qt.rgba(mx.r, mx.g, mx.b, c.a), t);
    }

    // how much colour a value actually shows, as a 0..1 channel spread
    function chromaOf(c) {
        return Math.max(c.r, c.g, c.b) - Math.min(c.r, c.g, c.b);
    }

    // one rung of the surface ramp. tinting also walks the rung away from the
    // extreme it sits against, because a tone carries no hue there. apps get the
    // same light surfaces from lucid_palette.app_surfaces: keep the two in step
    function surface(c, tones) {
        return root.tint(root.shade(c, tones + root._rampShift), root.surfaceTint);
    }

    // spin a colour round the wheel, holding its tone and chroma
    function withHue(c, deg) {
        var h = c.hslHue;
        if (h < 0 || deg === 0)
            return c;

        var nh = (h + deg / 360) % 1;
        if (nh < 0)
            nh += 1;
        return root.atTone(Qt.hsla(nh, c.hslSaturation, c.hslLightness, c.a), root.toneOf(c));
    }

    // the container family. the colour is rebuilt at full chroma and only then
    // dropped to its tone: scaling a wallpaper colour's saturation in place is
    // what turns these into mud
    function containerFill(c, tone, floor) {
        var h = c.hslHue;
        if (h < 0)
            return root.atTone(c, tone);

        var hh = (h + root._containerHue / 360) % 1;
        if (hh < 0)
            hh += 1;
        // the palette's own colourfulness, floored so a washed-out wallpaper still
        // gets a tinted card instead of a grey one. pinning this at full chroma
        // made the card shout over every surface around it
        var s = Math.max(c.hslSaturation, floor === undefined ? root._containerSatFloor : floor);
        return root.atTone(Qt.hsla(hh, s, 0.5, c.a), tone);
    }

    function containerInk(c) {
        return root.containerFill(c, root._containerInkTone);
    }

    // scale chroma, hold tone
    function withSat(c, k) {
        var h = c.hslHue;
        if (h < 0)
            return c;

        var s = Math.max(0, Math.min(1, c.hslSaturation * k));
        return root.atTone(Qt.hsla(h, s, c.hslLightness, c.a), root.toneOf(c));
    }

    function isGreenish(c) {
        var h = c.hslHue;
        return h >= 0 && h * 360 >= 55 && h * 360 <= 175 && c.hslSaturation > 0.15;
    }

    function statusHue(deg) {
        var s = Math.max(0.35, Math.min(0.75, root.cPrimary.hslSaturation));
        return root.atTone(Qt.hsla(deg / 360, s, 0.55, 1), root.isLight ? 40 : 80);
    }

    // a state layer composited onto its container, for places a second
    // rectangle would fight a blur region or a clip
    function layer(base, over, a) {
        return Qt.rgba(base.r * (1 - a) + over.r * a, base.g * (1 - a) + over.g * a, base.b * (1 - a) + over.b * a, base.a);
    }

    function _mix(a, b, t) {
        return Qt.rgba(a.r * (1 - t) + b.r * t, a.g * (1 - t) + b.g * t, a.b * (1 - t) + b.b * t, 1);
    }

    function _darken(c, t) {
        return root._mix(c, Qt.rgba(0, 0, 0, 1), t);
    }

    function _lighten(c, t) {
        return root._mix(c, Qt.rgba(1, 1, 1, 1), t);
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    function toHex(c) {
        var r = Math.round(c.r * 255).toString(16).padStart(2, "0");
        var g = Math.round(c.g * 255).toString(16).padStart(2, "0");
        var b = Math.round(c.b * 255).toString(16).padStart(2, "0");
        return "#" + r + g + b;
    }

    function withBlur(c) {
        return root.alpha(c, 1 - root.blurAmount * 0.85);
    }

    FontLoader {
        id: flexLoader

        // beside shell.qml: the installed shell, or the source tree the installer runs from
        source: "file://" + Quickshell.shellDir.replace(/\/$/, "") + "/assets/fonts/GoogleSansFlex.ttf"
    }

    // a window whose grab never lands must not hold the palette back
    Timer {
        id: recolourTimeout

        interval: 300
        onTriggered: root._commitRecolour()
    }

    FileView {
        id: paletteFile

        path: root.palettePath
        watchChanges: true
        onFileChanged: root._beginRecolour()
        // the adapter below lands an event loop turn after this singleton is
        // built, so a one-shot reader must wait for this rather than read
        // straight through and get the fallbacks
        onLoaded: {
            const first = !root.paletteLoaded;
            root.paletteLoaded = true;
            if (!first) {
                root.paletteSwapped();
                Qt.callLater(root._swapped);
            }
        }
        onLoadFailed: {
            root.paletteLoaded = true;
            Qt.callLater(root._swapped);
        }

        adapter: JsonAdapter {
            id: m

            property string primary: "#a8c7fa"
            property string on_primary: "#062e6f"
            property string primary_container: "#0842a0"
            property string on_primary_container: "#d3e3fd"
            property string secondary: "#bec6dc"
            property string secondary_container: "#3e4759"
            property string tertiary: "#ddbce0"
            property string on_tertiary: "#3f2844"
            property string error: "#ffb4ab"
            property string on_error: "#690005"
            property string error_container: "#93000a"
            property string surface: "#111318"
            property string on_surface: "#e2e2e9"
            property string surface_variant: "#44474f"
            property string on_surface_variant: "#c4c6d0"
            property string surface_dim: "#111318"
            property string surface_container_lowest: "#0c0e13"
            property string surface_container_low: "#191c20"
            property string surface_container: "#1d2024"
            property string surface_container_high: "#282a2f"
            property string surface_container_highest: "#33353a"
            property string outline: "#8e9099"
            property string outline_variant: "#44474f"
            property string inverse_surface: "#e2e2e9"
            property string shadow: "#000000"
            property string scrim: "#000000"
            property string on_secondary: ""
            property string on_secondary_container: ""
            property string tertiary_container: ""
            property string on_tertiary_container: ""
            property string on_error_container: ""
            property string surface_bright: ""
            property string surface_tint: ""
            property string inverse_on_surface: ""
            property string inverse_primary: ""
            property string source_color: ""
        }

    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/current_theme"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.themeName = text().trim() || "matugen"
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/lucidprefs/prefs.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()

        adapter: JsonAdapter {
            id: pf

            property real accentPunch: 1
            property real surfaceDarkness: -1
            property real surfaceTint: -1
            property real motionScale: 1
            property bool liquidMotion: true
            property real liquidAmount: 1
            property real barMotionScale: 1.35
            property string fontFamily: "Google Sans"
            property real fontScale: 1
            property real uiScale: 1
            property real cornerScale: 1
            property real barContentScale: 1.05
        }

    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/lucidbar/blur.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()

        adapter: JsonAdapter {
            id: blurAdapter

            property real value: 0
        }

    }

}
