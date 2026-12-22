import Toybox.ActivityMonitor;
import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;
import Toybox.WatchUi;

// themes: [bg AMOLED, bg MIP, texture AMOLED, texture MIP, foreground ink, light?]; 0 Classic takes the palette bg
const THEMES = [
    [0x000000, 0x000000, 0x000000, 0x000000, 0xFFFFFF, false],
    [0x000000, 0x000000, 0x000000, 0x000000, 0xFFFFFF, false],
    [0xF2EBDC, 0xFFFFAA, 0xD6CDB6, 0xFFFF55, 0x1E1E1E, true],
    [0xB08A62, 0xAA5500, 0x8A6A46, 0x555500, 0x1E1E1E, true],
    [0xC39A6B, 0xAA5500, 0x8A6240, 0x555500, 0x1E1E1E, true],
    [0x0E1A2B, 0x000055, 0xFFFFFF, 0xFFFFFF, 0xEEEEEE, false],
];
const TILT_DEG = [0.0, 5.0, 10.0, 16.0];
const DATE_STYLE = [0, 1, 0, 2];   // setting -> Scrap.label style (0 label maker, 1 ticket, 2 torn tape)

const FACES = ["RobotoCondensedBold", "RobotoRegular", "PridiRegular", "Swiss721Bold",
               "BionicBold", "KosugiRegular", "NotoSansSCMedium", "Exo2Bold"];

// palette (resources/jsonData/palN.json): [0 bg, 1 tiles [paper, ink] x8, 2 date paper, 3 date ink, 4 stat colours x4,
//           5 doodle colours x5, 6 washi colours x3, 7 [backdrop scrap, confetti],
//           8 [cream, rule, margin, newsprint, news ink, shadow, dark ink]]
// MIP (64 colours) rounds to the nearest 0x55 steps, so accents are kept strong and distinct.

class ScrapyView extends WatchUi.WatchFace {
    hidden var isAsleep = false;
    hidden var digitFont as Graphics.FontType = Graphics.FONT_NUMBER_MILD;
    hidden var statFont as Graphics.FontType = Graphics.FONT_XTINY;
    hidden var vfonts as Array<Object> = [] as Array<Object>;   // resolved vector fonts (may be empty)
    hidden var canAngle as Boolean = false;
    hidden var bfonts as Array<Graphics.FontType> = [] as Array<Graphics.FontType>;   // bundled ransom-note digit fonts
    // settings (see loadSettings)
    hidden var pd as Array = [] as Array;   // selected palette
    hidden var timeFmt as Number = 0;
    hidden var leadZero as Boolean = true;
    hidden var pal as Number = 0;
    hidden var shuffle as Number = 0;
    hidden var theme as Number = 0;
    hidden var paperStyle as Number = 0;
    hidden var digitFace as Number = 0;
    hidden var tiltIdx as Number = 2;
    hidden var doodles as Number = 2;
    hidden var tapeClips as Boolean = true;
    hidden var dateStyle as Number = 0;
    hidden var statMode as Number = 0;
    hidden var showColon as Boolean = true;
    hidden var topNote as Number = 0;
    hidden var dateFmt as Number = 0;
    hidden var rough as Number = 1;
    hidden var fields as Array<Number> = [1, 2, 3, 4];
    // layout (onLayout)
    hidden var boldPx as Number = 1;
    hidden var sw as Number = 0;
    hidden var sh as Number = 0;
    hidden var amoled as Boolean = false;
    hidden var gTw as Number = 0;     // tile w/h, gaps, top of tiles, stat icon size, font height, stat top/bottom
    hidden var gTh as Number = 0;
    hidden var gGap as Number = 0;
    hidden var gColon as Number = 0;
    hidden var gY as Number = 0;
    hidden var gIsz as Number = 0;
    hidden var gFh as Number = 0;
    hidden var gSy as Number = 0;
    hidden var gSb as Number = 0;
    // shuffle / cache state
    hidden var seed as Number = 1;
    hidden var wakes as Number = 0;
    hidden var ver as Number = 0;            // bumped on every settings change
    hidden var hasCache as Boolean = false;
    hidden var buf as Object? = null;        // BufferedBitmapReference of the drawn face (CIQ 4+)
    hidden var cKey as String = "";
    hidden var texBmp as Object? = null;     // pre-rendered theme texture on CIQ 3
    hidden var irng as Rng = new Rng(0);     // icons never draw random numbers (wobble 0), they only need an Rng
    // per-update / per-minute data
    hidden var batt as Number = 0;
    hidden var cMin as Number = -1;
    hidden var dateTxt as String = "";
    hidden var dateW as Number = 0;
    hidden var cBB as Number? = null;
    hidden var cStress as Number? = null;
    hidden var cTemp as String? = null;
    // seconds box (stats row) for onPartialUpdate
    hidden var secX as Number = 0;
    hidden var secY as Number = 0;
    hidden var secW as Number = 0;
    hidden var secCol as Number = 0;

    function initialize() {
        WatchFace.initialize();
        hasCache = (Graphics has :createBufferedBitmap);
        loadSettings();
    }

    hidden function prop(id as String, def as Application.PropertyValueType) as Application.PropertyValueType {
        var v = Application.Properties.getValue(id);
        var ok = (def instanceof Boolean) ? (v instanceof Boolean) : (v instanceof Number);
        return ok ? v : def;
    }

    function loadSettings() as Void {
        timeFmt = prop("TimeFormat", 0) as Number;
        leadZero = prop("LeadingZero", true) as Boolean;
        pal = prop("Palette", 0) as Number;
        if (pal < 0 || pal > 3) { pal = 0; }
        pd = WatchUi.loadResource([Rez.JsonData.Pal0, Rez.JsonData.Pal1, Rez.JsonData.Pal2, Rez.JsonData.Pal3][pal]) as Array;
        shuffle = prop("Shuffle", 0) as Number;
        theme = prop("Theme", 0) as Number;
        if (theme < 0 || theme >= THEMES.size()) { theme = 0; }
        paperStyle = prop("PaperStyle", 0) as Number;
        digitFace = prop("DigitFont", 0) as Number;
        tiltIdx = prop("Tilt", 2) as Number;
        if (tiltIdx < 0 || tiltIdx >= TILT_DEG.size()) { tiltIdx = 2; }
        doodles = prop("Doodles", 2) as Number;
        tapeClips = prop("TapeClips", true) as Boolean;
        dateStyle = prop("DateStyle", 0) as Number;
        if (dateStyle < 0 || dateStyle >= DATE_STYLE.size()) { dateStyle = 0; }
        statMode = prop("StatColor", 0) as Number;
        showColon = prop("ShowColon", true) as Boolean;
        topNote = prop("TopNote", 0) as Number;
        dateFmt = prop("DateFormat", 4) as Number;
        rough = prop("Roughness", 1) as Number;
        fields = [prop("Field1", 1) as Number, prop("Field2", 2) as Number,
                  prop("Field3", 3) as Number, prop("Field4", 4) as Number];
        ver++;
        cMin = -1;
        buildTex();
        reseed();
    }

    // new design on every wake (shuffle 0); consecutive wakes differ via the counter
    hidden function reseed() as Void {
        if (shuffle == 0) { wakes++; seed = (System.getTimer() + wakes * 7919) & 0xFFFFFF; }
    }

    function onShow() as Void { reseed(); }
    function onEnterSleep() as Void { isAsleep = true; WatchUi.requestUpdate(); }
    function onExitSleep() as Void { isAsleep = false; reseed(); WatchUi.requestUpdate(); }

    // tile size shared by layout and drawing
    hidden function tileW(W as Number) as Number { return (W * 0.172).toNumber(); }
    hidden function tileH(H as Number) as Number { return (H * 0.30).toNumber(); }

    function onLayout(dc as Dc) as Void {
        var W = dc.getWidth(), H = dc.getHeight();
        sw = W; sh = H;
        amoled = System.getDeviceSettings().requiresBurnInProtection;
        var tw = tileW(W), th = tileH(H);
        var fonts = [Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT,
                     Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD];
        digitFont = Graphics.FONT_NUMBER_MILD;
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getFontHeight(fonts[i]) <= 1.15 * th && dc.getTextWidthInPixels("8", fonts[i]) <= 0.8 * tw) {
                digitFont = fonts[i];
                break;
            }
        }
        statFont = Graphics.FONT_XTINY;
        boldPx = (W >= 300) ? 3 : 2;

        // vector faces: keep the ones that resolve (getVectorFont returns null for missing faces)
        vfonts = [] as Array<Object>;
        canAngle = (dc has :drawAngledText);
        if (canAngle && (Graphics has :getVectorFont)) {
            for (var i = 0; i < FACES.size(); i++) {
                var px = (th * 0.8).toNumber();
                var f = Graphics.getVectorFont({:face => FACES[i], :size => px});
                for (var k = 0; f != null && k < 3 && dc.getTextWidthInPixels("8", f) > 0.9 * tw; k++) {
                    px = (px * 0.87).toNumber();
                    f = Graphics.getVectorFont({:face => FACES[i], :size => px});
                }
                if (f != null) { vfonts.add(f); }
            }
        }
        bfonts = [WatchUi.loadResource(Rez.Fonts.Dig_serif), WatchUi.loadResource(Rez.Fonts.Dig_cond),
                  WatchUi.loadResource(Rez.Fonts.Dig_ital), WatchUi.loadResource(Rez.Fonts.Dig_round)] as Array<Graphics.FontType>;

        // geometry shared by the face and the stats row
        gTw = tw; gTh = th;
        gGap = (W * 0.02).toNumber(); gColon = (W * 0.04).toNumber();
        gY = (H * 0.21).toNumber();
        gIsz = (W * 0.024).toNumber();
        gFh = dc.getFontHeight(statFont);
        gSy = gY + th + (H * 0.06).toNumber();
        gSb = gSy + 2 * gIsz + 3 + gFh;

        buf = null; cKey = "";
        buildTex();
    }

    // CIQ 3 only: render the fixed theme texture once into a 1-2 bit palette bitmap
    hidden function buildTex() as Void {
        texBmp = null;
        if (hasCache || theme < 2 || sw == 0) { return; }
        try {
            var tc = THEMES[theme];
            var col = (amoled ? tc[2] : tc[3]) as Number, bg = (amoled ? tc[0] : tc[1]) as Number;
            var b = new Graphics.BufferedBitmap({:width => sw, :height => sh,
                :palette => (theme == 5) ? [bg, col, dark(col)] : [bg, col]});
            var d = b.getDc();
            d.setColor(Graphics.COLOR_WHITE, bg);
            d.clear();
            texture(d, sw, sh, col);
            texBmp = b;
        } catch (e) {
            texBmp = null;
        }
    }

    // heart rate with fallback to the latest history sample
    hidden function heartRate() as Number? {
        var act = Activity.getActivityInfo();
        if (act != null && act.currentHeartRate != null) { return act.currentHeartRate; }
        var s = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (s != null && s.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) { return s.heartRate; }
        return null;
    }

    // display value for a field id: 0 none 1 steps 2 hr 3 kcal 4 battery 5 dist 6 floors 7 active min 8 goal % 9 notifs
    // 10 body battery 11 stress 12 temp 13 respiration 14 altitude 15 seconds 16 phone 17 alarms
    // latest body battery (kind 0) / stress (kind 1) sample, null when unsupported or empty
    hidden function sensor(kind as Number) as Number? {
        if (!(Toybox has :SensorHistory)) { return null; }
        var it = null;
        if (kind == 0 && (SensorHistory has :getBodyBatteryHistory)) {
            it = SensorHistory.getBodyBatteryHistory({:period => 1});
        } else if (kind == 1 && (SensorHistory has :getStressHistory)) {
            it = SensorHistory.getStressHistory({:period => 1});
        }
        var smp = (it == null) ? null : it.next();
        return (smp == null || smp.data == null) ? null : smp.data.toNumber();
    }

    hidden function used(id as Number) as Boolean { return fields.indexOf(id) >= 0 || topNote == id; }

    // once a minute: slow-changing data (sensor history, weather, date text)
    hidden function refreshMinute(dc as Dc, ds as System.DeviceSettings) as Void {
        cBB = used(10) ? sensor(0) : null;
        cStress = used(11) ? sensor(1) : null;
        cTemp = null;
        if (used(12) && (Toybox has :Weather)) {
            var wc = Weather.getCurrentConditions();
            if (wc != null && wc.temperature != null) {
                var tp = wc.temperature.toFloat();
                if (ds.temperatureUnits == System.UNIT_STATUTE) { tp = tp * 9 / 5 + 32; }
                cTemp = tp.toNumber() + "°";
            }
        }
        dateTxt = "";
        if (dateFmt != 3) {
            var d = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
            var mon = d.month.toString().toUpper(), dd = d.day.format("%d");
            var dow = d.day_of_week.toString().toUpper();
            dateTxt = (dateFmt == 0) ? dd + " " + mon : (dateFmt == 1) ? mon + " " + dd
                    : (dateFmt == 2) ? dow + " " + dd : dow + " " + dd + " " + mon;
            dateW = dc.getTextWidthInPixels(dateTxt, statFont);
        }
    }

    hidden function field(id as Number, info as ActivityMonitor.Info, ds as System.DeviceSettings) as String {
        var v = null;
        switch (id) {
            case 1: v = info.steps; break;
            case 2: v = heartRate(); break;
            case 3: v = info.calories; break;
            case 4: v = batt + "%"; break;
            case 5:
                var mi = ds.distanceUnits == System.UNIT_STATUTE;
                var dist = info.distance;
                if (dist != null) { v = (dist / (mi ? 160934.0 : 100000.0)).format("%.1f"); }
                break;
            case 6: v = info.floorsClimbed; break;
            case 7:
                var wk = info.activeMinutesWeek, dy = info.activeMinutesDay;
                if (wk != null) { v = wk.total; } else if (dy != null) { v = dy.total; }
                break;
            case 8:
                if (info.steps != null && info.stepGoal != null && info.stepGoal > 0) { v = (info.steps * 100 / info.stepGoal) + "%"; }
                break;
            case 9: v = ds.notificationCount; break;
            case 10: v = cBB; break;
            case 11: v = cStress; break;
            case 12: v = cTemp; break;
            case 13:
                if (info has :respirationRate) { v = info.respirationRate; }
                break;
            case 14:
                var act = Activity.getActivityInfo();
                if (act != null && (act has :altitude) && act.altitude != null) {
                    var alt = act.altitude.toFloat();
                    if (ds.elevationUnits == System.UNIT_STATUTE) { alt = alt * 3.28084; }
                    v = alt.toNumber();
                }
                break;
            // asleep without a cached face (CIQ 3) there are no per-second updates, so don't show a stale value
            case 15: v = (isAsleep && !hasCache) ? null : System.getClockTime().sec.format("%02d"); break;
            case 16: v = ds.phoneConnected ? "ON" : "OFF"; break;
            case 17: v = ds.alarmCount; break;
        }
        if (v instanceof Number && v >= 10000) {
            // keep 4 columns readable on round screens: 12063 -> 12.1k, 123456 -> 123k
            return (v >= 100000) ? (v / 1000) + "k" : (v / 1000.0).format("%.1f") + "k";
        }
        return (v == null) ? "--" : v.toString();
    }

    // nudge a (rotated) w x h box toward the screen centre until all its corners sit inside the safe circle
    hidden function fit(W as Number, cx as Numeric, cy as Numeric, w as Numeric, h as Numeric, ang as Numeric) as Array<Number> {
        var R = W * 0.47, c = W / 2.0, ca = Math.cos(ang), sa = Math.sin(ang);
        var fx = cx.toFloat(), fy = cy.toFloat();
        for (var it = 0; it < 3; it++) {
            var worst = 0.0, wx = 0.0, wy = 0.0;
            for (var k = 0; k < 4; k++) {
                var px = ((k & 1) == 0 ? -w : w) / 2.0, py = ((k < 2) ? -h : h) / 2.0;
                var x = fx + px * ca - py * sa - c, y = fy + px * sa + py * ca - c;
                var d = Math.sqrt(x * x + y * y);
                if (d > worst) { worst = d; wx = x; wy = y; }
            }
            if (worst <= R) { break; }
            var m = (worst - R) / worst;
            fx -= wx * m; fy -= wy * m;
        }
        return [fx.toNumber(), fy.toNumber()];
    }

    hidden function dark(c as Number) as Number { return (c >> 1) & 0x7F7F7F; }

    // stat colour for slot i: palette / foreground / ink of tile i%4, kept readable on the theme
    hidden function statCol(i as Number, cols as Array<Number>, tiles as Array<Array<Number>>, light as Boolean, fg as Number) as Number {
        if (statMode == 1) { return fg; }
        if (statMode == 2) {
            var ink = tiles[i % 4][1];
            if (light ? lum(ink) < 450 : lum(ink) >= 150) { return ink; }
        }
        // ponytail: 64-colour MIP has no mid-dark tones that read on kraft/cork, so use solid ink there
        if (light && !amoled) { return fg; }
        return light ? dark(cols[i]) : cols[i];
    }

    // theme texture: fixed seed so it never shimmers; at most ~200 cheap primitives
    hidden function texture(dc as Dc, W as Number, H as Number, col as Number) as Void {
        var r = new Rng(99);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        if (theme == 2) {
            for (var y = H / 12; y < H; y += H / 14) { dc.drawLine(0, y, W, y); }
        } else if (theme == 3) {
            for (var i = 0; i < 70; i++) {
                var x = r.rand(W), y = r.rand(H);
                dc.drawLine(x, y, x + 2 + r.rand(4), y + r.rand(3) - 1);
            }
        } else if (theme == 4) {
            for (var i = 0; i < 220; i++) { dc.fillCircle(r.rand(W), r.rand(H), 1 + r.rand(2)); }
        } else if (theme == 5) {
            for (var i = 0; i < 45; i++) {
                dc.setColor((i % 3 == 0) ? col : dark(col), Graphics.COLOR_TRANSPARENT);
                var sz = 1 + r.rand(2);
                dc.fillRectangle(r.rand(W), r.rand(H), sz, sz);
            }
        }
    }

    hidden function lum(c as Number) as Number { return ((c >> 16) & 255) + ((c >> 8) & 255) + (c & 255); }

    function onUpdate(dc as Dc) as Void {
        if (dc has :clearClip) { dc.clearClip(); } // onPartialUpdate leaves a clip set
        var ds = System.getDeviceSettings();
        var t = System.getClockTime();
        var hr = t.hour;
        var is24 = (timeFmt == 0) ? ds.is24Hour : (timeFmt == 2);
        if (!is24) { hr = hr % 12; if (hr == 0) { hr = 12; } }

        if (isAsleep && amoled) {
            // low power: dim digits only, shifted a little each minute against burn-in
            var digits = [hr / 10, hr % 10, t.min / 10, t.min % 10];
            var first = (hr < 10 && !leadZero) ? 1 : 0;
            var n = 4 - first;
            var x = (sw - (n * gTw + n * gGap + gColon)) / 2 + (t.min % 3) * 3, y = gY + (t.min % 3) * 3 - 3;
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            dc.clear();
            dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);
            for (var i = first; i < 4; i++) {
                dc.drawText(x + gTw / 2, y + gTh / 2, digitFont, digits[i].toString(),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                x += gTw + gGap + ((i == 1) ? gColon + gGap : 0);
            }
            return;
        }

        batt = System.getSystemStats().battery.toNumber();
        var info = ActivityMonitor.getInfo();
        var hm = t.hour * 60 + t.min;
        if (hm != cMin) { cMin = hm; refreshMinute(dc, ds); }
        var note = (topNote != 0) ? field(topNote, info, ds) : "";
        // design seed: new on each wake (shuffle 0, see reseed), per minute, or fixed
        var sd = (shuffle == 0) ? seed : (shuffle == 1) ? hm : 4242;

        var bm = null;
        if (hasCache) {
            try {
                bm = (buf == null) ? null : (buf as Graphics.BufferedBitmapReference).get();
                if (bm == null) {
                    buf = Graphics.createBufferedBitmap({:width => sw, :height => sh});
                    bm = (buf as Graphics.BufferedBitmapReference).get();
                    cKey = "";
                }
            } catch (e) {
                bm = null;
            }
            if (bm == null) { hasCache = false; buf = null; buildTex(); }
        }
        if (bm != null) {
            var key = sd + "|" + hm + "|" + ver + "|" + note + "|" + dateTxt;
            if (!key.equals(cKey)) {
                cKey = key;
                drawFace((bm as Graphics.BufferedBitmap).getDc(), hr, hm, sd, note);
            }
            dc.drawBitmap(0, 0, bm);
        } else {
            drawFace(dc, hr, hm, sd, note);
        }
        drawStats(dc, info, ds);
    }

    // seconds-only refresh in low power on MIP: restore the cached background under the digits, redraw them
    function onPartialUpdate(dc as Dc) as Void {
        if (secW == 0 || amoled || buf == null) { return; }
        var bm = (buf as Graphics.BufferedBitmapReference).get();
        if (bm == null) { return; }
        dc.setClip(secX, secY, secW, gFh);
        dc.drawBitmap(0, 0, bm);
        dc.setColor(secCol, Graphics.COLOR_TRANSPARENT);
        dc.drawText(secX + secW / 2, secY, statFont, System.getClockTime().sec.format("%02d"), Graphics.TEXT_JUSTIFY_CENTER);
    }

    // everything except the stats row: background, tiles, decorations, doodles, sticky note, date label
    hidden function drawFace(dc as Dc, hr as Number, hm as Number, sd as Number, note as String) as Void {
        var W = sw, H = sh;
        var P = pd;
        var tc = THEMES[theme];
        var light = tc[5] as Boolean;
        var fg = tc[4] as Number;
        var bg = (theme == 0) ? P[0] as Number : (amoled ? tc[0] : tc[1]) as Number;
        var pure = (theme == 1);
        if (texBmp != null) {
            dc.drawBitmap(0, 0, texBmp as Graphics.BufferedBitmap);
        } else {
            dc.setColor(Graphics.COLOR_WHITE, bg);
            dc.clear();
            if (theme >= 2) { texture(dc, W, H, (amoled ? tc[2] : tc[3]) as Number); }
        }

        var mn = hm % 60;
        var digits = [hr / 10, hr % 10, mn / 10, mn % 10];
        var first = (hr < 10 && !leadZero) ? 1 : 0;
        var n = 4 - first;
        var tw = gTw, th = gTh, gap = gGap, colon = gColon, y = gY, isz = gIsz;
        var x = (W - (n * tw + n * gap + colon)) / 2;

        var rng = new Rng(sd);
        var M = P[8] as Array<Number>;
        var dcol = P[5] as Array<Number>;
        var dcd = dcol;   // doodle/pin colours: darkened on light themes
        if (light) {
            dcd = [] as Array<Number>;
            for (var i = 0; i < dcol.size(); i++) { dcd.add(amoled ? dark(dcol[i]) : fg); }
        }
        var tiltMax = TILT_DEG[tiltIdx];
        var shc = pure ? 0x000000 : M[5];
        var step = (W / 30).toNumber(), jit = (W / 130.0 * rough).toNumber();
        if (step < 3) { step = 3; }
        var statBottom = gSb;

        // 6. background scraps: dim kraft behind the time + confetti
        var bd = P[7] as Array<Number>;
        if (theme == 0 && amoled) {
            var bt = Scrap.rad(rng.sgn(6.0));
            var bp = fit(W, W / 2, y + th / 2, W * 0.68, H * 0.28, bt);
            Scrap.scrap(dc, [bp[0], bp[1], bt, W * 0.68, H * 0.28, step, jit], 0,
                        [bd[0], bd[0], bd[0], bd[0]], rng);
        }
        if (theme == 0) {
            dc.setColor(bd[1], Graphics.COLOR_TRANSPARENT);
            for (var i = 0; i < 8; i++) {
                var a = Scrap.rad(rng.rand(360)), r = (W * (0.2 + rng.rand(25) / 100.0)).toNumber();
                dc.fillCircle(W / 2 + r * Math.cos(a), H / 2 + r * Math.sin(a), 2 + rng.rand(2));
            }
        }

        // 2. time as ransom-note scraps
        var tiles = P[1] as Array<Array<Number>>;
        var tcx = [0, 0, 0, 0], tcy = [0, 0, 0, 0];
        var o = (W >= 300) ? 2 : 1;
        for (var i = 0; i < 4; i++) {
            // params are always drawn (even for a hidden leading zero) so the layout is stable
            var tilt = Scrap.rad(rng.sgn(tiltMax));
            var sc = 0.9 + rng.rand(21) / 100.0;
            var dy = rng.sgn(H * 0.04).toNumber();
            var st = rng.rand(7), ci = rng.rand(tiles.size()), ds = rng.rand(4);
            var pc = dcol[rng.rand(dcol.size())];
            var fi = (vfonts.size() > 0 && rng.chance(70)) ? rng.rand(vfonts.size()) : -1;
            var bi = rng.rand(bfonts.size() + 1);   // last slot = system number font
            var xd = rng.sgn(W * 0.008).toNumber();
            if (i < first) { continue; }
            if (paperStyle == 1) { st = 0; }
            else if (paperStyle == 2) { st = (st % 2 == 0) ? 1 : 4; }
            else if (paperStyle == 3) { st = 2 + st % 2; }
            else if (paperStyle == 4) { st = 6; }
            var c = tiles[ci];
            var paper = c[0], ink = c[1], pat = pc;
            if (st == 1 || st == 4) { paper = M[0]; pat = M[1]; ink = M[6]; }
            else if (st == 5) { paper = M[3]; pat = M[4]; ink = M[6]; }
            var tp = fit(W, x + tw / 2 + xd, y + th / 2 + dy, tw * sc + 2 * jit, th * sc + 2 * jit, tilt);
            // ponytail: up to 3 shrink steps; enough for the outer tiles on 218-416px round screens
            for (var k = 0; k < 3 && (tp[0] - (x + tw / 2 + xd)).abs() > tw * 0.06; k++) {
                sc -= 0.07;
                tp = fit(W, x + tw / 2 + xd, y + th / 2 + dy, tw * sc + 2 * jit, th * sc + 2 * jit, tilt);
            }
            // never sit closer than 80% of a tile width to the previous digit (colon gap excluded)
            if (i > first && i != 2 && tp[0] - tcx[i - 1] < tw * 0.8) { tp[0] = tcx[i - 1] + (tw * 0.8).toNumber(); }
            var cx = tp[0], cy = tp[1];
            tcx[i] = cx; tcy[i] = cy;
            var g = [cx, cy, tilt, tw * sc, th * sc, step, jit] as Array<Numeric>;
            if (light) {
                // soft drop shadow (the tile's own torn shape, offset) so cream/kraft scraps still read as paper
                var bgc = tc[0] as Number;
                g.add((((bgc >> 16) & 255) * 3 / 4 << 16) | (((bgc >> 8) & 255) * 3 / 4 << 8) | ((bgc & 255) * 3 / 4));
                g.add(W / 90 + 1); g.add(W / 70 + 1);
            }
            Scrap.scrap(dc, g, st, [paper, pat, shc, M[2]], rng);
            var alt = (ds == 1) ? paper : (ds == 2) ? ((lum(paper) > 384) ? M[5] : pc) : pc;
            var vec = fi >= 0;
            var bmp = !vec && bi < bfonts.size();
            if (digitFace == 1) { vec = false; bmp = false; }
            else if (digitFace >= 2 && digitFace - 2 < bfonts.size()) { vec = false; bmp = true; bi = digitFace - 2; }
            Scrap.digit(dc, cx, cy, [vec ? vfonts[fi] : bmp ? bfonts[bi] : digitFont, vec, tilt], digits[i].toString(),
                        [ds, ink, alt, (vec || bmp) ? 1 : boldPx, o]);
            x += tw + gap;
            if (i == 1) {
                if (showColon) {
                    dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(x + colon / 2, y + th * 0.35, W / 90 + 1);
                    dc.fillCircle(x + colon / 2, y + th * 0.68, W / 90 + 1);
                }
                x += colon + gap;
            }
        }

        // 3. decorations: washi tape + clip/pin/staples
        if (tapeClips) {
            var wc = P[6] as Array<Number>;
            // washi tape across a tile corner
            var ti = first + rng.rand(n), right = rng.rand(2), sgn = (rng.rand(2) == 0) ? 1 : -1;
            var wcol = wc[rng.rand(wc.size())];
            var ta = Scrap.rad(sgn * (30 + rng.rand(25)));
            var tq = fit(W, tcx[ti] + (right * 2 - 1) * (tw * 0.42).toNumber(), tcy[ti] - (th * 0.44).toNumber(),
                         W * 0.17, W * 0.045, ta);
            Scrap.tape(dc, tq[0], tq[1], ta, (W * 0.17).toNumber(), (W * 0.045).toNumber(), wcol,
                       M[6], rng);
            // clip / pin / staples on a scrap
            var pick = rng.rand(3), tj = 1 + rng.rand(2), tk = first + rng.rand(n);
            if (pick == 0) {
                var ch = (H * 0.10).toNumber();
                var cq = fit(W, tcx[tj] + rng.sgn(tw * 0.15).toNumber(), tcy[tj] - th / 2 - (ch * 0.5).toNumber(),
                             W * 0.06, ch * 1.2, 0);
                Scrap.clip(dc, cq[0], cq[1], (W * 0.05).toNumber(), ch, (W >= 300) ? 3 : 2);
            } else if (pick == 1) {
                var pq = fit(W, tcx[tk] - (tw * 0.32).toNumber(), tcy[tk] - (th * 0.38).toNumber(), W * 0.05, W * 0.05, 0);
                Scrap.pin(dc, pq[0], pq[1], (W * 0.022).toNumber(),
                          dcd[rng.rand(dcd.size())], pure ? 0x000000 : 0x222222);
            } else {
                var sq = fit(W, tcx[tk] - (tw * 0.1).toNumber(), tcy[tk] + (th * 0.4).toNumber(), W * 0.1, W * 0.04, 0);
                Scrap.staples(dc, sq[0], sq[1], (W * 0.03).toNumber());
            }
        }

        // doodles: 0 off, 1 few, 2 normal, 3 lots (top band, + sides at mid-height for lots)
        if (doodles > 0) {
            var cnt = (doodles == 1) ? 1 + rng.rand(2) : (doodles == 2) ? 2 + rng.rand(2) : 3 + rng.rand(3);
            var nsl = (doodles == 3) ? 5 : 3, s0 = rng.rand(nsl);
            for (var k = 0; k < cnt; k++) {
                var sl = (s0 + k) % nsl;
                var dsz = (W * (0.04 + rng.rand(3) / 100.0)).toNumber();
                var dk = rng.rand(12), dcl = dcd[rng.rand(dcd.size())];
                if (sl == 2 && topNote != 0) { continue; }   // centre slot belongs to the sticky note
                var dx = (sl == 0) ? 0.26 : (sl == 1) ? 0.74 : (sl == 2) ? 0.5 : (sl == 3) ? 0.07 : 0.93;
                var dyy = (sl == 2) ? 0.07 : (sl < 2) ? 0.11 : 0.36;
                if (sl > 2) { dsz = (dsz * 0.8).toNumber(); }
                var dq = fit(W, W * dx, H * dyy, dsz * 2.6, dsz * 2.6, 0);
                Scrap.doodle(dc, dk, dq[0], dq[1], dsz, dcl, rng);
            }
            var side = rng.rand(2), did = rng.rand(12), dcc = dcd[rng.rand(dcd.size())];
            var nb = (doodles == 3) ? 2 : (doodles == 2 && rng.chance(70)) ? 1 : 0;   // below the date
            for (var b = 0; b < nb; b++) {
                var eq = fit(W, W * (((side + b) % 2 == 0) ? 0.40 : 0.60), statBottom + H * 0.17, W * 0.104, W * 0.104, 0);
                Scrap.doodle(dc, (did + b * 5) % 12, eq[0], eq[1], (W * 0.04).toNumber(), dcc, rng);
            }
        }

        // sticky note: tilted pale-yellow square with icon + value, top centre
        if (topNote != 0) {
            var nw = (W * 0.16).toNumber(), na = Scrap.rad(rng.sgn(8.0));
            var nq = fit(W, W / 2, H * 0.095, nw + 4, nw + 4, na);
            Scrap.scrap(dc, [nq[0], nq[1], na, nw, nw, step, jit], 6, [0xFFF3A0, 0xFFF3A0, shc, 0xFFF3A0], rng);
            Scrap.icon(dc, topNote, nq[0], (nq[1] - nw * 0.2).toNumber(), isz, 0x1E1E1E, batt, irng);
            dc.setColor(0x1E1E1E, Graphics.COLOR_TRANSPARENT);
            dc.drawText(nq[0], nq[1] + nw * 0.22, statFont, note,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // 5. date label
        var ds2 = rng.rand(3), dtilt = Scrap.rad(rng.sgn(4.0));
        if (dateStyle > 0) { ds2 = DATE_STYLE[dateStyle]; }
        var wc2 = P[6] as Array<Number>;
        var tcol = wc2[rng.rand(wc2.size())];
        if (dateFmt != 3) {
            var tape = dateW + (W * 0.09).toNumber(), tapeH = gFh + (H * 0.012).toNumber();
            // ticket stub: extra room on the left for the tear line, text shifted right of it
            var tx = W / 2;
            if (ds2 == 1) { tape += tapeH; tx += tapeH / 2; }
            var lq = fit(W, W / 2, statBottom + (H * 0.055).toNumber() + tapeH / 2, tape + 8, tapeH + 8, dtilt);
            var ty = lq[1];
            var paperC = (ds2 == 0) ? (pure ? 0x000000 : 0x2A2A2A) : (ds2 == 1) ? tcol : P[2] as Number;
            var inkC = (ds2 == 0) ? 0xFFFFFF : (ds2 == 1) ? M[6] : P[3] as Number;
            Scrap.label(dc, [W / 2, ty, dtilt, tape, tapeH, step, jit], ds2, paperC, (ds2 == 0) ? 0x888888 : M[6], rng);
            var jf = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
            if (ds2 == 0 && !pure) {
                dc.setColor(0x777777, Graphics.COLOR_TRANSPARENT);
                dc.drawText(tx + 1, ty + 1, statFont, dateTxt, jf);
            }
            dc.setColor(inkC, Graphics.COLOR_TRANSPARENT);
            dc.drawText(tx, ty, statFont, dateTxt, jf);
        }
    }

    // 4. stats row: icon above value, columns spaced inside the round screen's chord (drawn live every update)
    hidden function drawStats(dc as Dc, info as ActivityMonitor.Info, ds as System.DeviceSettings) as Void {
        secW = 0;
        var active = [] as Array<Number>;
        for (var i = 0; i < 4; i++) { if (fields[i] != 0) { active.add(fields[i]); } }
        if (active.size() == 0) { return; }
        var W = sw, H = sh, P = pd;
        var tc = THEMES[theme];
        var light = tc[5] as Boolean, fg = tc[4] as Number;
        var isz = gIsz, sy = gSy, statBottom = gSb;
        var r = W / 2.0, ddy = statBottom - H / 2.0;
        var chord = 2 * Math.sqrt(r * r - ddy * ddy);
        var cw = (0.85 * chord / active.size()).toNumber();
        var sx = W / 2 - (active.size() - 1) * cw / 2;
        var cols = P[4] as Array<Number>;
        var tl = P[1] as Array<Array<Number>>;
        var lc = light ? fg : (theme == 1) ? 0x555555 : (theme == 5) ? 0x8899BB : 0x777777;
        for (var i = 0; i < active.size(); i++) {
            var cx = sx + i * cw;
            var sc = statCol(i, cols, tl, light, fg);
            Scrap.icon(dc, active[i], cx, sy + isz, isz, sc, batt, irng);
            dc.setColor(sc, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, sy + 2 * isz + 3, statFont, field(active[i], info, ds), Graphics.TEXT_JUSTIFY_CENTER);
            if (active[i] == 15) {
                secW = dc.getTextWidthInPixels("00", statFont) + 4;
                secX = cx - secW / 2; secY = sy + 2 * isz + 3; secCol = sc;
            }
            if (i > 0) {
                // short squiggly divider
                dc.setColor(lc, Graphics.COLOR_TRANSPARENT);
                var dx0 = cx - cw / 2, seg = (statBottom - sy) / 5;
                for (var k = 0; k < 5; k++) {
                    dc.drawLine(dx0 + ((k % 2 == 0) ? -2 : 2), sy + k * seg, dx0 + ((k % 2 == 0) ? 2 : -2), sy + (k + 1) * seg);
                }
            }
        }
    }
}
