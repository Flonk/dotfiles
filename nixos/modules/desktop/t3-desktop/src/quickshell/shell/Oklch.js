.pragma library

function toLch(r, g, b) {
    const lin = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
    const R = lin(r), G = lin(g), B = lin(b);
    const l = Math.cbrt(0.4122214708 * R + 0.5363325363 * G + 0.0514459929 * B);
    const m = Math.cbrt(0.2119034982 * R + 0.6806995451 * G + 0.1073969566 * B);
    const s = Math.cbrt(0.0883024619 * R + 0.2817188376 * G + 0.6299787005 * B);
    const L = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s;
    const a = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s;
    const bb = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
    const C = Math.sqrt(a * a + bb * bb);
    const H = C < 0.0005 ? 0 : (Math.atan2(bb, a) * 180 / Math.PI + 360) % 360;
    return [L, C, H];
}

function toRgb(L, C, H) {
    const h = H * Math.PI / 180;
    const a = C * Math.cos(h), b = C * Math.sin(h);
    const l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3);
    const m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3);
    const s = Math.pow(L - 0.0894841775 * a - 1.291485548 * b, 3);
    const lin = [
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s
    ];
    const inGamut = lin.every(v => v >= -0.0001 && v <= 1.0001);
    const enc = v => {
        v = Math.max(0, Math.min(1, v));
        return v <= 0.0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
    };
    return { rgb: lin.map(enc), inGamut: inGamut };
}

function clampChroma(L, C, H) {
    let lo = 0, hi = C;
    if (toRgb(L, C, H).inGamut)
        return C;
    for (let i = 0; i < 20; i++) {
        const mid = (lo + hi) / 2;
        if (toRgb(L, mid, H).inGamut)
            lo = mid;
        else
            hi = mid;
    }
    return lo;
}
