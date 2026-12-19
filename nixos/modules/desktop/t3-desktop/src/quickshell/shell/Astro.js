.pragma library

var LAT = 48.21;
var LON = 16.37;
var RAD = Math.PI / 180;
var OBLIQUITY = 23.439 * RAD;

var RUNES = ["Fehu", "Uruz", "Thurisaz", "Ansuz", "Raidho", "Kenaz", "Algiz"];
var PLANETS = [
    { name: "Saturni", glyph: "\u2644" },
    { name: "Iovis", glyph: "\u2643" },
    { name: "Martis", glyph: "\u2642" },
    { name: "Solis", glyph: "\u2609" },
    { name: "Veneris", glyph: "\u2640" },
    { name: "Mercurii", glyph: "\u263F" },
    { name: "Lunae", glyph: "\u263D" }
];
var DAY_RULER = [3, 6, 2, 5, 1, 4, 0];

function wrap(deg) {
    return ((deg % 360) + 360) % 360;
}

function days(date) {
    return date.getTime() / 86400000 + 2440587.5 - 2451545.0;
}

function sunLongitude(date) {
    var d = days(date);
    var g = (357.529 + 0.98560028 * d) * RAD;
    var q = 280.459 + 0.98564736 * d;
    return wrap(q + 1.915 * Math.sin(g) + 0.020 * Math.sin(2 * g));
}

function moon(date) {
    var d = days(date);
    var l0 = 218.316 + 13.176396 * d;
    var m = (134.963 + 13.064993 * d) * RAD;
    var f = (93.272 + 13.229350 * d) * RAD;
    var lon = wrap(l0 + 6.289 * Math.sin(m));
    var lat = 5.128 * Math.sin(f);
    var elongation = wrap(lon - sunLongitude(date)) * RAD;
    return {
        lon: lon,
        lat: lat,
        lit: (1 - Math.cos(elongation)) / 2,
        waxing: Math.sin(elongation) > 0
    };
}

function siderealDeg(date) {
    return wrap(280.46061837 + 360.98564736629 * days(date) + LON);
}

function horizon(raDeg, decDeg, lst) {
    var h = (lst - raDeg) * RAD;
    var dec = decDeg * RAD;
    var lat = LAT * RAD;
    var alt = Math.asin(Math.sin(lat) * Math.sin(dec) + Math.cos(lat) * Math.cos(dec) * Math.cos(h));
    var az = Math.atan2(-Math.sin(h), Math.tan(dec) * Math.cos(lat) - Math.sin(lat) * Math.cos(h));
    return { alt: alt / RAD, az: wrap(az / RAD) };
}

function sunTimes(date) {
    var noonDate = new Date(date.getFullYear(), date.getMonth(), date.getDate(), 12);
    var d = days(noonDate);
    var lambda = sunLongitude(noonDate) * RAD;
    var dec = Math.asin(Math.sin(OBLIQUITY) * Math.sin(lambda));
    var cosH = (Math.sin(-0.833 * RAD) - Math.sin(LAT * RAD) * Math.sin(dec)) / (Math.cos(LAT * RAD) * Math.cos(dec));
    var half = Math.acos(Math.max(-1, Math.min(1, cosH))) / RAD / 15;
    var q = 280.459 + 0.98564736 * d;
    var ra = Math.atan2(Math.cos(OBLIQUITY) * Math.sin(lambda), Math.cos(lambda)) / RAD;
    var eot = (wrap(q - ra + 180) - 180) * 4;
    var noonUtc = 12 - LON / 15 - eot / 60;
    var utcMidnight = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate());
    return {
        rise: new Date(utcMidnight + (noonUtc - half) * 3600000),
        set: new Date(utcMidnight + (noonUtc + half) * 3600000)
    };
}

function planetaryHour(date) {
    var today = sunTimes(date);
    var start;
    var end;
    var night;
    var dayIndex;
    if (date < today.rise) {
        var yesterday = new Date(date.getTime() - 86400000);
        start = sunTimes(yesterday).set;
        end = today.rise;
        night = true;
        dayIndex = yesterday.getDay();
    } else if (date < today.set) {
        start = today.rise;
        end = today.set;
        night = false;
        dayIndex = date.getDay();
    } else {
        start = today.set;
        end = sunTimes(new Date(date.getTime() + 86400000)).rise;
        night = true;
        dayIndex = date.getDay();
    }
    var hour = Math.min(11, Math.floor((date - start) / (end - start) * 12));
    var index = (DAY_RULER[dayIndex] + hour + (night ? 12 : 0)) % 7;
    return PLANETS[index];
}

function roman(n) {
    var map = [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]];
    var out = "";
    for (var i = 0; i < map.length; i++) {
        while (n >= map[i][0]) {
            out += map[i][1];
            n -= map[i][0];
        }
    }
    return out;
}

function dayOfYear(date) {
    return Math.floor((date - new Date(date.getFullYear(), 0, 0)) / 86400000);
}

var SYNODIC = 29.530588853;

function cycles(date) {
    var ms = date.getTime();
    var lunations = (ms - Date.UTC(2000, 0, 6, 18, 14)) / 86400000 / SYNODIC;
    var saros = (ms - Date.UTC(1999, 7, 11, 11, 3)) / 86400000 / SYNODIC / 223;
    var frac = function (x) { return x - Math.floor(x); };
    return {
        metonic: frac(lunations / 235),
        saros: frac(saros),
        exeligmos: frac(saros / 3),
        olympiad: frac((ms - Date.UTC(2024, 6, 26)) / 86400000 / 365.2422 / 4)
    };
}

function dayPart(date) {
    var t = sunTimes(date);
    var h = date.getHours() + date.getMinutes() / 60 + date.getSeconds() / 3600;
    var rise = t.rise.getHours() + t.rise.getMinutes() / 60;
    var ramp = function (x, a, b) { return Math.max(0, Math.min(1, (x - a) / (b - a))); };
    var m = 1 / 60;
    var dawn = Math.max(rise, 8);
    var portolan = ramp(h, dawn - m, dawn) * (1 - ramp(h, 11.5 - m, 11.5));
    var gears = ramp(h, 11.5 - m, 11.5) * (1 - ramp(h, 17 - m, 17));
    var home = ramp(h, 17 - m, 17) * (1 - ramp(h, 21 - m, 21));
    var route = h < 14 ? ramp(h, dawn, 11) : 1 - ramp(h, 17, 20.5);
    var hh = h < 12 ? h : h - 24;
    var abyss = ramp(hh, -m, 0) * (1 - ramp(hh, 4 - m, 4));
    var vigil = ramp(hh, 4 - m, 4) * (1 - ramp(hh, 8 - m, 8));
    return { portolan: portolan, gears: gears, home: home, abyss: abyss, vigil: vigil, route: route, astrolabe: Math.max(0, 1 - portolan - gears - home - abyss - vigil) };
}
