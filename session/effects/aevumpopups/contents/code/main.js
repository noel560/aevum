/*
    Aevum felugrók: a shell paneljeinek (vezérlőközpont) nyitása és zárása.

    A KWin animálja az egész ablakot, így az elmosás és a tartalom együtt mozog és
    halványul. Kliensoldalon ez nem megy: az elmosás erőssége onnan nem állítható, és az
    elmosott terület egy képkockát késhet a tartalomhoz képest. A shell ezért nem animál,
    csak megjeleníti vagy eltünteti az ablakot.

    Nagyítás nincs, csak áttűnés és pár képpontos csúszás: a nagyított ablak mögött a blur
    és a glass effekt is az elmosott terület sarkához skáláz, nem az ablakéhoz, így a
    teljes képernyős ablak jobb felső sarkában lévő panel mögött elcsúszna az elmosás.

    Melyik ablak: a Quickshell „utility” névterű rétegablaka (a KWin Utility típust ad neki,
    amit a beépített effektek nem animálnak).

    Gyors nyitás-zárásnál a záródó ablak nem marad a nyíló mögött: az új onnan indul, ahol
    a régi tartott, a régi pedig azonnal eltűnik. Ugyanígy fordítva.
*/
"use strict";

var openDuration = 170;
var closeDuration = 130;
var slide = -6;

// Az éppen záródó ablak.
var closing = null;

function isPopup(w) {
    return w.windowClass === "quickshell quickshell" && w.utility;
}

// A látszó érték (0 = rejtett, 1 = nyitott) egy futó animáció közben, a görbe szerint.
function level(w) {
    var t = Math.min(1, (Date.now() - w.aevumStart) / w.aevumDuration);
    var p = w.aevumOpening ? 1 - Math.pow(1 - t, 3) : 1 - Math.pow(1 - t, 2);
    var to = w.aevumOpening ? 1 : 0;
    return w.aevumFrom + (to - w.aevumFrom) * p;
}

function release(w) {
    // A záródó ablak a végén megszűnik; akkor már nincs mit visszaállítani.
    try {
        w.setData(Effect.WindowForceBlurRole, null);
        w.setData(Effect.WindowForceBackgroundContrastRole, null);
    } catch (e) {
    }
}

function stop(w) {
    if (w && w.aevumAnimation !== undefined) {
        cancel(w.aevumAnimation);
        delete w.aevumAnimation;
        release(w);
    }
}

function run(w, opening, from) {
    var to = opening ? 1 : 0;
    // Részleges útnál arányosan rövidebb, így a sebesség nem ugrik.
    var full = opening ? openDuration : closeDuration;
    w.aevumOpening = opening;
    w.aevumFrom = from;
    w.aevumStart = Date.now();
    w.aevumDuration = animationTime(Math.max(40, full * Math.abs(to - from)));
    // Eltolt ablak mögött a KWin csak kérésre mos el.
    w.setData(Effect.WindowForceBlurRole, true);
    w.setData(Effect.WindowForceBackgroundContrastRole, true);
    w.aevumAnimation = animate({
        window: w,
        duration: w.aevumDuration,
        curve: opening ? QEasingCurve.OutCubic : QEasingCurve.OutQuad,
        animations: [{
            type: Effect.Opacity,
            from: from,
            to: to
        }, {
            type: Effect.Translation,
            from: { value1: 0, value2: slide * (1 - from) },
            to: { value1: 0, value2: slide * (1 - to) }
        }]
    });
}

effects.windowAdded.connect(function (w) {
    if (!isPopup(w) || !w.visible || effects.hasActiveFullScreenEffect)
        return;
    if (!effect.grab(w, Effect.WindowAddedGrabRole))
        return;
    var from = 0;
    // Csak ugyanakkora ablak folytathatja: a billentyűk kis visszajelzője nem a panel.
    if (closing && closing.width === w.width && closing.height === w.height) {
        from = level(closing);
        stop(closing);
        closing = null;
    }
    run(w, true, from);
});

effects.windowClosed.connect(function (w) {
    if (!isPopup(w) || !w.visible || w.skipsCloseAnimation || effects.hasActiveFullScreenEffect)
        return;
    // Az animáció azonosítója 0 is lehet, ezért az állapot a kezdési időből derül ki.
    var from = w.aevumStart !== undefined ? level(w) : 1;
    stop(w);
    if (!effect.grab(w, Effect.WindowClosedGrabRole))
        return;
    // Egyszerre csak egy záródó ablak látszik.
    if (closing)
        stop(closing);
    closing = w;
    run(w, false, from);
});

effect.animationEnded.connect(function (w) {
    delete w.aevumAnimation;
    release(w);
    if (closing === w)
        closing = null;
});

effects.windowDeleted.connect(function (w) {
    if (closing === w)
        closing = null;
});

// Ha más effekt veszi át az ablakot, a sajátunk álljon le.
effects.windowDataChanged.connect(function (w, role) {
    if ((role === Effect.WindowAddedGrabRole || role === Effect.WindowClosedGrabRole)
            && w.aevumAnimation !== undefined && effect.isGrabbed(w, role))
        stop(w);
});
