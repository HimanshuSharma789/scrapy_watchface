import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Small deterministic LCG: same seed -> same collage.
class Rng {
    hidden var s as Number;
    function initialize(seed as Number) {
        s = (seed * 747796405 + 12345) & 0x7fffffff;
        for (var i = 0; i < 4; i++) { next(); }
    }
    function next() as Number {
        s = (s * 1103515245 + 12345) & 0x7fffffff;
        return (s >> 8) & 0xffff;
    }
    function rand(n as Number) as Number { return (n <= 1) ? 0 : next() % n; }       // 0..n-1
    function sgn(a as Float) as Float { return (a <= 0) ? 0.0 : (next() / 32767.5 - 1.0) * a; } // -a..a
    function chance(pct as Number) as Boolean { return rand(100) < pct; }
}

// Local (centre-origin) -> screen transform with rotation. pts() is THE rotate-points helper.
class Xf {
    hidden var cx as Float;
    hidden var cy as Float;
    hidden var c as Float;
    hidden var s as Float;
    function initialize(x as Numeric, y as Numeric, rad as Float) {
        cx = x.toFloat(); cy = y.toFloat(); c = Math.cos(rad).toFloat(); s = Math.sin(rad).toFloat();
    }
    function x(lx as Numeric, ly as Numeric) as Float { return cx + lx * c - ly * s; }
    function y(lx as Numeric, ly as Numeric) as Float { return cy + lx * s + ly * c; }
    function line(dc as Dc, x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric) as Void {
        dc.drawLine(x(x1, y1), y(x1, y1), x(x2, y2), y(x2, y2));
    }
    function pts(a as Array, dx as Numeric, dy as Numeric) as Array<[Float, Float]> {
        var o = [] as Array<[Float, Float]>;
        for (var i = 0; i < a.size(); i++) {
            var p = a[i] as Array<Numeric>;
            o.add([x(p[0], p[1]) + dx, y(p[0], p[1]) + dy]);
        }
        return o;
    }
}

module Scrap {
    const T = Graphics.COLOR_TRANSPARENT;
    const DEG = 0.017453292;
    // drawAngledText direction: flip to -1 if the simulator shows text tilting the wrong way
    const ANG_SIGN = -1;

    function rad(deg as Numeric) as Float { return (deg * DEG).toFloat(); }

    function rectPts(w as Number, h as Number) as Array<[Number, Number]> {
        return [[-w / 2, -h / 2], [w / 2, -h / 2], [w / 2, h / 2], [-w / 2, h / 2]];
    }

    // rect with jittered (torn) edge, centre-origin local coords
    function tornPts(w as Number, h as Number, step as Number, j as Number, rng as Rng) as Array<[Number, Number]> {
        var p = [] as Array<[Number, Number]>;
        var hw = w / 2, hh = h / 2, mn = (w + h) / 28 + 1;
        if (step < mn) { step = mn; }   // keeps the polygon under 64 points
        for (var i = 0; i <= w; i += step) { p.add([i - hw, -hh + rng.rand(j + 1)]); }
        for (var i = 0; i <= h; i += step) { p.add([hw - rng.rand(j + 1), i - hh]); }
        for (var i = w; i >= 0; i -= step) { p.add([i - hw, hh - rng.rand(j + 1)]); }
        for (var i = h; i >= 0; i -= step) { p.add([-hw + rng.rand(j + 1), i - hh]); }
        return p;
    }

    // diagonal stripes inside local rect [x0,x1]x[y0,y1] (manually clipped)
    function stripes(dc as Dc, xf as Xf, x0 as Number, y0 as Number, x1 as Number, y1 as Number, sp as Number) as Void {
        var iw = x1 - x0, ih = y1 - y0;
        for (var d = -ih; d < iw; d += sp) {
            var lo = (d < 0) ? -d : 0, hi = (iw - d < ih) ? iw - d : ih;
            if (lo < hi) { xf.line(dc, x0 + d + lo, y1 - lo, x0 + d + hi, y1 - hi); }
        }
    }

    // styles: 0 torn, 1 notebook, 2 polka, 3 stripes, 4 graph, 5 newsprint, 6 solid+shadow
    // col = [paper, pattern, shadow, margin]
    // g = [cx, cy, angle(rad), w, h, tornStep, tornJitter]
    function scrap(dc as Dc, g as Array<Numeric>, st as Number, col as Array<Number>, rng as Rng) as Void {
        var w = g[3].toNumber(), h = g[4].toNumber(), step = g[5].toNumber(), j = g[6].toNumber();
        var xf = new Xf(g[0], g[1], g[2].toFloat());
        var sh = (w / 40) + 1;
        if (st == 6) {
            dc.setColor(col[2], T);
            dc.fillPolygon(xf.pts(rectPts(w, h), sh, sh));
        }
        var pp = (st == 6) ? rectPts(w, h) : tornPts(w, h, step, j, rng);
        if (g.size() > 7) {   // g[7..9] = soft shadow colour, dx, dy: same torn shape, offset
            dc.setColor(g[7].toNumber(), T);
            dc.fillPolygon(xf.pts(pp, g[8], g[9]));
        }
        dc.setColor(col[0], T);
        dc.fillPolygon(xf.pts(pp, 0, 0));
        var ins = (w / 10) + 1;
        var x0 = -w / 2 + ins, x1 = w / 2 - ins, y0 = -h / 2 + ins, y1 = h / 2 - ins;
        dc.setPenWidth(1);
        dc.setColor(col[1], T);
        if (st == 1) {
            var sp = h / 7;
            for (var y = y0 + sp / 2; y <= y1; y += sp) { xf.line(dc, x0, y, x1, y); }
            dc.setColor(col[3], T);
            xf.line(dc, x0 + w / 6, y0 - ins / 2, x0 + w / 6, y1 + ins / 2);
        } else if (st == 2) {
            var sp = w / 4, r = (w / 24) + 1, row = 0;
            for (var y = y0 + sp / 2; y <= y1; y += sp * 3 / 4) {
                for (var x = x0 + (row % 2) * sp / 2 + sp / 3; x <= x1; x += sp) { dc.fillCircle(xf.x(x, y), xf.y(x, y), r); }
                row++;
            }
        } else if (st == 3) {
            dc.setPenWidth(2);
            stripes(dc, xf, x0, y0, x1, y1, w / 5);
        } else if (st == 4) {
            var sp = w / 6;
            for (var x = x0; x <= x1; x += sp) { xf.line(dc, x, y0, x, y1); }
            for (var y = y0; y <= y1; y += sp) { xf.line(dc, x0, y, x1, y); }
        } else if (st == 5) {
            var sp = h / 10;
            for (var y = y0; y <= y1; y += sp) {
                var x = x0 + rng.rand(4);
                while (x < x1 - 4) {
                    var l = 3 + rng.rand(w / 5);
                    if (x + l > x1) { l = x1 - x; }
                    xf.line(dc, x, y, x + l, y);
                    x += l + 3;
                }
            }
        }
        dc.setPenWidth(1);
    }

    // text with optional fake bold; vec => drawAngledText (vector font), else bitmap font
    function put(dc as Dc, x as Number, y as Number, font as Object, vec as Boolean, tilt as Float,
                 s as String, col as Number, bold as Number) as Void {
        dc.setColor(col, T);
        var jf = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        for (var b = 0; b < bold; b++) {
            if (vec) {
                dc.drawAngledText(x + b, y, font as Graphics.VectorFont, s, jf, ANG_SIGN * tilt * 57.29578);
            } else {
                dc.drawText(x + b, y, font as Graphics.FontType, s, jf);
            }
        }
    }

    // digit styles: 0 plain, 1 outlined (alt=fill), 2 drop shadow (alt=shadow), 3 double print (alt=2nd colour)
    // fnt = [font, vec, tilt]; sty = [style, ink, alt, bold, outlineOffset]
    function digit(dc as Dc, x as Number, y as Number, fnt as Array, s as String, sty as Array<Number>) as Void {
        var font = fnt[0] as Object, vec = fnt[1] as Boolean, tilt = fnt[2] as Float;
        var st = sty[0], ink = sty[1], alt = sty[2], bold = sty[3], o = sty[4];
        if (st == 1) {
            for (var i = 0; i < 4; i++) {   // 4 diagonal passes
                put(dc, x + (((i & 1) == 0) ? -o : o), y + ((i < 2) ? -o : o), font, vec, tilt, s, ink, 1);
            }
            put(dc, x, y, font, vec, tilt, s, alt, bold);
            return;
        }
        if (st == 2) { put(dc, x + o, y + o, font, vec, tilt, s, alt, bold); }
        if (st == 3) { put(dc, x + o, y - o, font, vec, tilt, s, alt, bold); }
        put(dc, x, y, font, vec, tilt, s, ink, bold);
    }

    // washi tape strip: translucent on AMOLED, solid + diagonal stripes elsewhere
    function tape(dc as Dc, cx as Number, cy as Number, ang as Float, len as Number, h as Number,
                  colr as Number, stripeCol as Number, rng as Rng) as Void {
        var xf = new Xf(cx, cy, ang);
        var hl = len / 2, hh = h / 2, m = (h / 3) + 1;
        var p = [[-hl, -hh], [hl, -hh], [hl - rng.rand(m), -hh / 2], [hl, 0], [hl - rng.rand(m), hh / 2], [hl, hh],
                 [-hl, hh], [-hl + rng.rand(m), hh / 2], [-hl, 0], [-hl + rng.rand(m), -hh / 2]];
        var alpha = Graphics has :createColor;
        if (alpha) {
            dc.setColor(Graphics.createColor(170, (colr >> 16) & 255, (colr >> 8) & 255, colr & 255), T);
        } else {
            dc.setColor(colr, T);
        }
        dc.fillPolygon(xf.pts(p, 0, 0));
        if (!alpha) {
            dc.setColor(stripeCol, T);
            dc.setPenWidth(1);
            stripes(dc, xf, -hl + m, -hh + 1, hl - m, hh - 1, (h / 2) + 2);
        }
    }

    // paperclip hanging over the top edge at (x, y)
    function clip(dc as Dc, x as Number, y as Number, w as Number, h as Number, pen as Number) as Void {
        dc.setPenWidth(pen);
        dc.setColor(0xAAAAAA, T);
        dc.drawRoundedRectangle(x - w / 2, y, w, h, w / 2);
        dc.drawRoundedRectangle(x - w / 4, y + h / 5, w / 2, h * 4 / 5 - 1, w / 4);
        dc.setColor(0xFFFFFF, T);
        dc.drawLine(x - w / 2 + 1, y + h / 4, x - w / 2 + 1, y + h / 2);
        dc.setPenWidth(1);
    }

    function pin(dc as Dc, x as Number, y as Number, r as Number, col as Number, shadow as Number) as Void {
        dc.setColor(shadow, T);
        dc.fillCircle(x + 2, y + 2, r);
        dc.setColor(col, T);
        dc.fillCircle(x, y, r);
        dc.setColor(0xFFFFFF, T);
        dc.fillCircle(x - r / 3, y - r / 3, (r / 4) + 1);
    }

    function staples(dc as Dc, x as Number, y as Number, len as Number) as Void {
        dc.setColor(0xCCCCCC, T);
        dc.setPenWidth(2);
        for (var i = 0; i < 2; i++) {
            var sx = x + i * (len + len / 2);
            dc.drawLine(sx, y, sx + len, y);
            dc.drawLine(sx, y, sx, y + 3);
            dc.drawLine(sx + len, y, sx + len, y + 3);
        }
        dc.setPenWidth(1);
    }

    // flat [x,y,x,y..] in -1..1 units -> wobbly polyline/polygon at (cx,cy) scale s
    function pl(dc as Dc, cx as Number, cy as Number, s as Numeric, a0 as Array<Float> or String, closed as Boolean,
                fill as Boolean, wb as Float, rng as Rng) as Void {
        var a = a0 as Array<Float>;
        if (a0 instanceof String) {
            var b = a0.toUtf8Array();
            a = [] as Array<Float>;
            for (var i = 0; i < b.size(); i++) { a.add((b[i] - 80) / 40.0); }
        }
        var p = [] as Array<[Number, Number]>;
        for (var i = 0; i + 1 < a.size(); i += 2) {
            p.add([(cx + (a[i] + rng.sgn(wb)) * s).toNumber(), (cy + (a[i + 1] + rng.sgn(wb)) * s).toNumber()]);
        }
        if (fill) { dc.fillPolygon(p); return; }
        var n = p.size();
        for (var i = 0; i + 1 < n; i++) { dc.drawLine(p[i][0], p[i][1], p[i + 1][0], p[i + 1][1]); }
        if (closed) { dc.drawLine(p[n - 1][0], p[n - 1][1], p[0][0], p[0][1]); }
    }

    function ring(dc as Dc, cx as Numeric, cy as Numeric, r as Numeric, a0 as Number, a1 as Number) as Void {
        dc.drawArc(cx.toNumber(), cy.toNumber(), r.toNumber(), Graphics.ARC_COUNTER_CLOCKWISE, a0, a1);
    }

    // 12 doodles, s = half size in px
    function doodle(dc as Dc, id as Number, cx as Number, cy as Number, s as Number, col as Number, rng as Rng) as Void {
        dc.setColor(col, T);
        dc.setPenWidth((s > 14) ? 3 : 2);
        var a = [] as Array<Float>;
        var wb = 0.07;
        switch (id) {
            case 0: // star
                for (var i = 0; i < 10; i++) {
                    var r = (i % 2 == 0) ? 1.0 : 0.42, t = rad(i * 36 - 90);
                    a.add(r * Math.cos(t)); a.add(r * Math.sin(t));
                }
                pl(dc, cx, cy, s, a, true, false, wb, rng);
                break;
            case 1: // scribbled heart
                for (var i = 0; i <= 16; i++) {
                    var t = i * 0.3927;
                    a.add(Math.pow(Math.sin(t), 3) * 1.0);
                    a.add(-(13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t)) / 15.0);
                }
                pl(dc, cx, cy, s, a, true, false, wb, rng);
                pl(dc, cx, cy, s * 0.6, "0@d,8PlD", false, false, wb, rng);
                break;
            case 2: // lightning
                pl(dc, cx, cy, s, "\\(<TPTDxdHPH", true, false, wb, rng);
                break;
            case 3: // sun
                dc.drawCircle(cx, cy, s * 0.42);
                for (var i = 0; i < 8; i++) {
                    var t = rad(i * 45);
                    dc.drawLine(cx + s * 0.65 * Math.cos(t), cy + s * 0.65 * Math.sin(t),
                                cx + s * (0.95 + rng.sgn(0.08)) * Math.cos(t), cy + s * (0.95 + rng.sgn(0.08)) * Math.sin(t));
                }
                break;
            case 4: // smiley
                dc.drawCircle(cx, cy, s);
                dc.fillCircle(cx - s * 0.35, cy - s * 0.25, s * 0.12 + 1);
                dc.fillCircle(cx + s * 0.35, cy - s * 0.25, s * 0.12 + 1);
                ring(dc, cx, cy, s * 0.55, 205, 335);
                break;
            case 5: // zigzag
                for (var i = 0; i < 6; i++) { a.add(-1.0 + i * 0.4); a.add((i % 2 == 0) ? 0.4 : -0.4); }
                pl(dc, cx, cy, s, a, false, false, wb, rng);
                break;
            case 6: // wave
                for (var i = 0; i <= 12; i++) { a.add(-1.0 + i / 6.0); a.add(0.4 * Math.sin(i * 0.9)); }
                pl(dc, cx, cy, s, a, false, false, 0.03, rng);
                break;
            case 7: // curly arrow
                for (var i = 0; i <= 14; i++) {
                    var t = i / 14.0;
                    a.add(-0.9 + 1.7 * t - 0.35 * Math.sin(t * 9.4));
                    a.add(0.35 * Math.cos(t * 9.4) - 0.2);
                }
                pl(dc, cx, cy, s, a, false, false, 0.02, rng);
                pl(dc, cx, cy, s, "d8rH\\N", false, false, 0.02, rng);
                break;
            case 8: // sparkle
                pl(dc, cx, cy, s, "P(WIxPWWPxIW(PII", true, false, wb, rng);
                break;
            case 9: // cloud
                dc.drawLine(cx - s * 0.6, cy + s * 0.45, cx + s * 0.6, cy + s * 0.45);
                ring(dc, cx - s * 0.55, cy + s * 0.1, s * 0.35, 90, 270);
                ring(dc, cx, cy - s * 0.1, s * 0.5, 10, 170);
                ring(dc, cx + s * 0.55, cy + s * 0.1, s * 0.35, 270, 90);
                break;
            case 10: // music note
                dc.fillCircle(cx - s * 0.4, cy + s * 0.6, s * 0.3);
                dc.drawLine(cx - s * 0.1, cy + s * 0.6, cx - s * 0.1, cy - s * 0.8);
                dc.drawLine(cx - s * 0.1, cy - s * 0.8, cx + s * 0.5, cy - s * 0.3);
                break;
            default: // crown
                pl(dc, cx, cy, s, "(h(@<TP4dTx@xh", true, false, wb, rng);
        }
        dc.setPenWidth(1);
    }

    // stat icons, s = half size. 1 steps 2 heart 3 flame 4 battery 5 distance 6 floors 7 active min
    // 8 goal target 9 bell 10 body battery 11 stress 12 thermometer 13 breath 14 mountain 15 clock 16 phone 17 alarm
    function icon(dc as Dc, id as Number, cx as Number, cy as Number, s as Number, col as Number, lvl as Number, rng as Rng) as Void {
        dc.setColor(col, T);
        dc.setPenWidth(2);
        switch (id) {
            case 1:
                pl(dc, cx, cy, s, "04L4LH\\PtXth0h", true, true, 0.0, rng);
                dc.setColor(0x000000, T);
                dc.drawLine(cx - s * 0.7, cy + s * 0.4, cx + s * 0.8, cy + s * 0.4);
                break;
            case 2:
                dc.fillCircle(cx - s * 0.42, cy - s * 0.25, s * 0.48);
                dc.fillCircle(cx + s * 0.42, cy - s * 0.25, s * 0.48);
                pl(dc, cx, cy, s, "-NsNPt", true, true, 0.0, rng);
                break;
            case 3:
                pl(dc, cx, cy, s, "P(dDnXdpPx<p2X@DHL", true, true, 0.0, rng);
                dc.setColor(0x000000, T);
                pl(dc, cx, cy, s, "PXZfPrFf", true, true, 0.0, rng);
                break;
            case 4:
                dc.setPenWidth(1);
                dc.drawRectangle(cx - s, cy - s * 0.5, s * 1.8, s);
                dc.fillRectangle(cx + s * 0.8, cy - s * 0.2, s * 0.25 + 1, s * 0.4 + 1);
                dc.fillRectangle(cx - s + 2, cy - s * 0.5 + 2, (s * 1.8 - 4) * lvl / 100, s - 3);
                break;
            case 5:
                pl(dc, cx, cy, s, "(d<@P`d@tX", false, false, 0.0, rng);
                dc.fillCircle(cx - s, cy + s * 0.5, 2);
                dc.drawCircle(cx + s * 0.9, cy + s * 0.2, 3);
                break;
            case 6:
                pl(dc, cx, cy, s, "(p(`@`@PXPX@p@pp", true, true, 0.0, rng);
                break;
            case 7:
                dc.drawCircle(cx, cy + s * 0.15, s * 0.7);
                dc.fillRectangle(cx - 2, cy - s * 0.95, 4, s * 0.25);
                dc.drawLine(cx, cy + s * 0.15, cx + s * 0.35, cy - s * 0.25);
                break;
            case 8:
                dc.setPenWidth(1);
                dc.drawCircle(cx, cy, s * 0.9);
                dc.drawCircle(cx, cy, s * 0.5);
                dc.fillCircle(cx, cy, s * 0.2 + 1);
                break;
            case 9:
                pl(dc, cx, (cy - s * 0.1).toNumber(), s * 0.9, "4d>HH4X4bHld", true, true, 0.0, rng);
                dc.fillCircle(cx, cy + s * 0.75, s * 0.2 + 1);
                break;
            case 10:
                dc.setPenWidth(1);
                dc.drawRectangle(cx - s, cy - s * 0.5, s * 1.8, s);
                dc.fillRectangle(cx + s * 0.8, cy - s * 0.2, s * 0.25 + 1, s * 0.4 + 1);
                pl(dc, (cx - s * 0.1).toNumber(), cy, s * 0.9, "T>DRPRLb\\NPN", true, true, 0.0, rng);
                break;
            case 11:
                pl(dc, cx, cy, s, "(P8P@0LpX0dXhPxP", false, false, 0.0, rng);
                break;
            case 12:
                dc.setPenWidth(3);
                dc.drawLine(cx, cy - s * 0.85, cx, cy + s * 0.3);
                dc.fillCircle(cx, cy + s * 0.55, s * 0.4);
                dc.setPenWidth(1);
                dc.drawLine(cx + s * 0.3, cy - s * 0.6, cx + s * 0.6, cy - s * 0.6);
                dc.drawLine(cx + s * 0.3, cy - s * 0.2, cx + s * 0.6, cy - s * 0.2);
                break;
            case 13:
                pl(dc, cx, cy, s, "(<d<p0", false, false, 0.0, rng);
                pl(dc, cx, cy, s, "(PtP", false, false, 0.0, rng);
                pl(dc, cx, cy, s, "(dddpp", false, false, 0.0, rng);
                break;
            case 14:
                pl(dc, cx, cy, s, "(lD8TP`Dxl", true, true, 0.0, rng);
                break;
            case 15:
                dc.setPenWidth(1);
                dc.drawCircle(cx, cy, s * 0.8);
                dc.drawLine(cx, cy, cx, cy - s * 0.55);
                dc.drawLine(cx, cy, cx + s * 0.4, cy);
                break;
            case 16:
                // phone: outline + filled screen + home button (reads as a phone, not a "0")
                dc.drawRoundedRectangle(cx - s * 0.5, cy - s * 0.9, s * 1.0, s * 1.8, 3);
                dc.fillRectangle(cx - s * 0.32, cy - s * 0.62, s * 0.64, s * 1.05);
                dc.fillCircle(cx, cy + s * 0.68, 1);
                break;
            case 17:
                dc.setPenWidth(1);
                dc.drawCircle(cx, cy + s * 0.1, s * 0.7);
                dc.drawLine(cx, cy + s * 0.1, cx, cy - s * 0.35);
                dc.drawLine(cx, cy + s * 0.1, cx + s * 0.3, cy + s * 0.1);
                dc.fillCircle(cx - s * 0.7, cy - s * 0.65, s * 0.25 + 1);
                dc.fillCircle(cx + s * 0.7, cy - s * 0.65, s * 0.25 + 1);
                break;
        }
        dc.setPenWidth(1);
    }

    // date label shapes: 0 label-maker (dark, notches), 1 ticket stub, 2 torn tape. returns nothing; text drawn by caller
    // g as in scrap()
    function label(dc as Dc, g as Array<Numeric>, st as Number, colr as Number, perf as Number, rng as Rng) as Void {
        var w = g[3].toNumber(), h = g[4].toNumber(), step = g[5].toNumber(), j = g[6].toNumber();
        var xf = new Xf(g[0], g[1], g[2].toFloat());
        var hw = w / 2, hh = h / 2, n = (h / 5) + 1;
        dc.setColor(colr, T);
        if (st == 2) {
            dc.fillPolygon(xf.pts(tornPts(w, h, step, j, rng), 0, 0));
            return;
        }
        var p = [] as Array;
        if (st == 0) {
            p = [[-hw, -hh], [hw, -hh], [hw - n, 0], [hw, hh], [-hw, hh], [-hw + n, 0]];
        } else {
            var r = h * 0.3;
            p.add([-hw, -hh]); p.add([hw, -hh]);
            for (var k = -3; k <= 3; k++) { p.add([hw - r * Math.cos(k * 0.5236), r * Math.sin(k * 0.5236)]); }
            p.add([hw, hh]); p.add([-hw, hh]);
            for (var k = 3; k >= -3; k--) { p.add([-hw + r * Math.cos(k * 0.5236), r * Math.sin(k * 0.5236)]); }
        }
        dc.fillPolygon(xf.pts(p, 0, 0));
        dc.setColor(perf, T);
        if (st == 1) {
            for (var y = -hh + 2; y < hh - 1; y += 4) { dc.fillRectangle(xf.x(-hw + h, y), xf.y(-hw + h, y), 2, 2); }
        } else {
            xf.line(dc, -hw + n + 3, -hh + 2, hw - n - 3, -hh + 2);
            xf.line(dc, -hw + n + 3, hh - 2, hw - n - 3, hh - 2);
        }
    }
}
