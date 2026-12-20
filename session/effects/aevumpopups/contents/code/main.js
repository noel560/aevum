/*
    Aevum popups: opening and closing of the shell's panels (control center).

    KWin animates the whole window, so blur and content move and fade together. This does
    not work on the client side: the blur strength cannot be set from there, and the blurred
    area can lag one frame behind the content. So the shell does not animate, it only shows
    or hides the window.

    No scaling, only a fade and a few pixels of sliding: behind a scaled window both the blur
    and the glass effect scale towards the corner of the blurred area, not of the window, so
    the blur would drift behind a panel in the top right corner of a full-screen window.

    Which window: Quickshell's layer window with the "utility" namespace (KWin gives it the
    Utility type, which the built-in effects do not animate).

    The window switcher (Alt+Tab, theme/switcher/) has two windows of KWin's own, recognized by
    their titles: the card gets the same fade and slide, the full-screen dimming only a fade.
    Without this the built-in scale effect grew the dimming from the middle (with the glass
    edge of its forced blur), and fadingpopups faded the card. They give the window up when we
    take it (forced grab).

    When opening and closing quickly, the closing window does not linger behind the opening
    one: the new one starts where the old one was, and the old one disappears at once. The
    same the other way round.
*/
"use strict";

var openDuration = 170;
var closeDuration = 130;
var slide = -6;

// The window that is currently closing.
var closing = null;

function isPopup(w) {
    return w.windowClass === "quickshell quickshell" && w.utility;
}

// "card" or "dim" for the switcher's windows, otherwise null.
function switcherPart(w) {
    if (w.managed && !w.normalWindow)
        return null;
    if (w.caption === "aevum-switcher")
        return "card";
    if (w.caption === "aevum-switcher-dim")
        return "dim";
    return null;
}

// The visible value (0 = hidden, 1 = open) during a running animation, following the curve.
function level(w) {
    var t = Math.min(1, (Date.now() - w.aevumStart) / w.aevumDuration);
    var p = w.aevumOpening ? 1 - Math.pow(1 - t, 3) : 1 - Math.pow(1 - t, 2);
    var to = w.aevumOpening ? 1 : 0;
    return w.aevumFrom + (to - w.aevumFrom) * p;
}

function release(w) {
    // Only the popups' and the card's blur was forced; the dimming must not be blurred.
    if (w.aevumPart === "dim")
        return;
    // A closing window ceases to exist at the end; then there is nothing to restore.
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
    // A partial path is proportionally shorter, so the speed does not jump.
    var full = opening ? openDuration : closeDuration;
    w.aevumOpening = opening;
    w.aevumFrom = from;
    w.aevumStart = Date.now();
    w.aevumDuration = animationTime(Math.max(40, full * Math.abs(to - from)));
    // Behind a shifted window KWin blurs only on request.
    if (w.aevumPart !== "dim") {
        w.setData(Effect.WindowForceBlurRole, true);
        w.setData(Effect.WindowForceBackgroundContrastRole, true);
    }
    var animations = [{
        type: Effect.Opacity,
        from: from,
        to: to
    }];
    if (w.aevumPart !== "dim")
        animations.push({
            type: Effect.Translation,
            from: { value1: 0, value2: slide * (1 - from) },
            to: { value1: 0, value2: slide * (1 - to) }
        });
    w.aevumAnimation = animate({
        window: w,
        duration: w.aevumDuration,
        curve: opening ? QEasingCurve.OutCubic : QEasingCurve.OutQuad,
        animations: animations
    });
}

effects.windowAdded.connect(function (w) {
    var part = switcherPart(w);
    if (part) {
        if (!w.visible || effects.hasActiveFullScreenEffect || !effect.grab(w, Effect.WindowAddedGrabRole, true))
            return;
        w.aevumPart = part;
        run(w, true, 0);
        return;
    }
    if (!isPopup(w) || !w.visible || effects.hasActiveFullScreenEffect)
        return;
    if (!effect.grab(w, Effect.WindowAddedGrabRole))
        return;
    var from = 0;
    // Only a window of the same size can continue: the small key indicator is not the panel.
    if (closing && closing.width === w.width && closing.height === w.height) {
        from = level(closing);
        stop(closing);
        closing = null;
    }
    run(w, true, from);
});

effects.windowClosed.connect(function (w) {
    if (w.aevumPart) {
        if (!w.visible || w.skipsCloseAnimation || effects.hasActiveFullScreenEffect)
            return;
        var level0 = w.aevumStart !== undefined && w.aevumAnimation !== undefined ? level(w) : 1;
        stop(w);
        if (!effect.grab(w, Effect.WindowClosedGrabRole, true))
            return;
        run(w, false, level0);
        return;
    }
    if (!isPopup(w) || !w.visible || w.skipsCloseAnimation || effects.hasActiveFullScreenEffect)
        return;
    // The animation id can be 0 too, so the state is derived from the start time.
    var from = w.aevumStart !== undefined ? level(w) : 1;
    stop(w);
    if (!effect.grab(w, Effect.WindowClosedGrabRole))
        return;
    // Only one closing window is visible at a time.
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

// If another effect takes over the window, ours should stop.
effects.windowDataChanged.connect(function (w, role) {
    if ((role === Effect.WindowAddedGrabRole || role === Effect.WindowClosedGrabRole)
            && w.aevumAnimation !== undefined && effect.isGrabbed(w, role))
        stop(w);
});
