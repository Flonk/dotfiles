#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float drift;
    float clock;
    float night;
    float swell;
    float reach;
    float ripple;
    float astro;
    float portolan;
    float gears;
    float work;
    float home;
    float abyss;
    float vigil;
    float voyage;
    vec4 dials;
    float zodiac;
    float sunAngle;
    float moonAngle;
    float runeDay;
    vec2 pointer;
    vec2 grid;
    vec4 ground;
    vec4 shadow;
    vec4 mid;
    vec4 peak;
};
layout(binding = 1) uniform sampler2D glyphs;
layout(binding = 2) uniform sampler2D fine;

float hash12(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float valueNoise(vec2 p) {
    vec2 c = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash12(c);
    float b = hash12(c + vec2(1.0, 0.0));
    float d = hash12(c + vec2(0.0, 1.0));
    float e = hash12(c + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(d, e, u.x), u.y);
}

float layered(vec2 p) {
    float total = 0.0;
    float weight = 0.5;
    mat2 turn = mat2(0.8, -0.6, 0.6, 0.8);
    for (int i = 0; i < 5; i++) {
        total += weight * valueNoise(p);
        p = turn * p * 2.1 + vec2(3.7, 1.3);
        weight *= 0.5;
    }
    return total / 0.96875;
}

const float TAU = 6.2831853;

float stroke(float d, float px) {
    return clamp(1.0 - abs(d) / px, 0.0, 1.0);
}

float star(vec2 q, float n, float k, float r, float turn, float px) {
    float d = 1e9;
    float apothem = r * cos(3.14159265 * k / n);
    for (int i = 0; i < 12; i++) {
        if (float(i) >= n)
            break;
        float a = turn + TAU * float(i) / n;
        d = min(d, abs(dot(q, vec2(cos(a), sin(a))) - apothem));
    }
    return length(q) <= r + px ? stroke(d, px) : 0.0;
}

float spokes(float rho, float theta, float count, float turn, float lo, float hi, float px) {
    if (rho < lo || rho > hi)
        return 0.0;
    float seg = TAU / count;
    float a = theta - turn;
    float off = abs(fract(a / seg + 0.5) - 0.5) * seg * rho;
    return stroke(off, px);
}

float seg(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

float rune(int id, vec2 p) {
    float d = 1e9;
    vec2 top = vec2(0.0, 1.0);
    vec2 bottom = vec2(0.0, -1.0);
    if (id == 0) {
        d = min(seg(p, bottom, top), min(seg(p, vec2(0.0, 0.2), vec2(0.55, 0.6)), seg(p, vec2(0.0, 0.6), vec2(0.55, 1.0))));
    } else if (id == 1) {
        d = min(seg(p, vec2(-0.4, -1.0), vec2(-0.4, 1.0)), min(seg(p, vec2(-0.4, 1.0), vec2(0.4, 0.4)), seg(p, vec2(0.4, 0.4), vec2(0.4, -1.0))));
    } else if (id == 2) {
        d = min(seg(p, bottom, top), min(seg(p, vec2(0.0, 0.5), vec2(0.5, 0.0)), seg(p, vec2(0.5, 0.0), vec2(0.0, -0.5))));
    } else if (id == 3) {
        d = min(seg(p, bottom, top), min(seg(p, top, vec2(0.55, 0.55)), seg(p, vec2(0.0, 0.45), vec2(0.55, 0.0))));
    } else if (id == 4) {
        d = min(min(seg(p, bottom, top), seg(p, top, vec2(0.5, 0.55))), min(seg(p, vec2(0.5, 0.55), vec2(0.0, 0.1)), seg(p, vec2(0.0, 0.1), vec2(0.5, -1.0))));
    } else if (id == 5) {
        d = min(seg(p, vec2(0.45, 1.0), vec2(-0.35, 0.0)), seg(p, vec2(-0.35, 0.0), vec2(0.45, -1.0)));
    } else {
        d = min(seg(p, bottom, top), min(seg(p, vec2(0.0, 0.3), vec2(-0.55, 1.0)), seg(p, vec2(0.0, 0.3), vec2(0.55, 1.0))));
    }
    return d;
}

float starDist(vec2 q, float n, float k, float r, float turn, float pad) {
    if (length(q) > r + pad)
        return 1e9;
    float d = 1e9;
    float apothem = r * cos(3.14159265 * k / n);
    for (int i = 0; i < 12; i++) {
        if (float(i) >= n)
            break;
        float a = turn + TAU * float(i) / n;
        d = min(d, abs(dot(q, vec2(cos(a), sin(a))) - apothem));
    }
    return d;
}

float sigilMark(vec2 q, float t, float px) {
    float rho = length(q);
    if (rho > 1.32)
        return 0.0;
    float theta = atan(q.y, q.x);
    float dbl = 1.8 * px;

    float dim = 0.0;
    float med = 0.0;
    med = max(med, spokes(rho, theta, 160.0, 0.0, 0.962, 1.005, px));
    med = max(med, spokes(rho, theta, 72.0, t * 0.012, 0.9, 0.95, px));
    float band = TAU / 24.0;
    float ab = theta + t * 0.02;
    float cellA = floor(ab / band + 0.5);
    vec2 glyph = vec2((ab - cellA * band) * 0.83, rho - 0.83);
    med = max(med, mod(cellA, 2.0) > 0.5 ? stroke(length(glyph) - 0.022, px) : clamp(1.0 - (length(glyph) - 0.014) / px, 0.0, 1.0));
    med = max(med, stroke(abs(rho - 0.775) - dbl, px) * step(0.18, fract(theta / TAU * 5.0 + 0.13)));
    med = max(med, stroke(rho - 0.4, px) * step(0.5, fract(theta / TAU * 56.0)));
    med = max(med, stroke(rho - 0.22, px));
    med = max(med, spokes(rho, theta, 24.0, t * 0.05, 0.1, 0.2, px));
    med = max(med, stroke(rho - 0.07, px));

    float turn = -t * 0.02;
    float dStar = starDist(q, 7.0, 2.0, 0.72, turn, dbl * 2.0);
    float slice = TAU / 7.0;
    float point = floor((theta - turn) / slice + 0.5);
    float a = turn + point * slice;
    vec2 out_ = vec2(cos(a), sin(a));
    vec2 rel = q - out_ * 0.57;
    vec2 runeP = vec2(dot(rel, vec2(-out_.y, out_.x)), dot(rel, out_)) / 0.052;
    float runeId = mod(point, 7.0);
    float dRune = rune(int(runeId), runeP) * 0.052;
    float bright = max(stroke(abs(dStar) - dbl, px), stroke(dRune, px * 1.3) * (abs(runeId - runeDay) < 0.5 ? 1.0 : 0.7));

    dim = max(dim, spokes(rho, theta, 300.0, zodiac, 1.035, 1.06, px * 0.8));
    med = max(med, stroke(rho - 1.16, px) * step(0.45, fract(theta / TAU * 90.0)));
    med = max(med, spokes(rho, theta, 72.0, zodiac, 1.16, 1.19, px));
    med = max(med, spokes(rho, theta, 12.0, zodiac, 1.035, 1.16, px));
    vec2 sunAt = 1.235 * vec2(cos(sunAngle), sin(sunAngle));
    float dSun = length(q - sunAt);
    bright = max(bright, max(stroke(dSun - 0.034, px), clamp(1.0 - (dSun - 0.008) / px, 0.0, 1.0)));
    vec2 moonAt = 1.235 * vec2(cos(moonAngle), sin(moonAngle));
    float dMoon = length(q - moonAt);
    float dShade = length(q - moonAt - 0.016 * vec2(cos(moonAngle + 1.9), sin(moonAngle + 1.9)));
    bright = max(bright, (dMoon < 0.03 && dShade > 0.026) ? 1.0 : 0.0);

    if (rho > 0.42 && rho < 0.755) {
        vec2 lattice = abs(fract(q / 0.032) - 0.5) * 0.032;
        dim = max(dim, clamp(1.0 - (length(lattice) - 0.2 * px) / px, 0.0, 1.0));
    }
    dim = max(dim, spokes(rho, theta, 96.0, -t * 0.03, 0.235, 0.385, px * 0.8));

    float wear = mix(0.6, 1.0, smoothstep(0.25, 0.6, valueNoise(q * 14.0 + vec2(t * 0.004, 0.0))));
    wear *= step(0.16, valueNoise(q * 70.0 + 3.0));

    float m = max(bright * wear, med * 0.8 * wear);
    m = max(m, dim * 0.32);
    return m;
}

float wearAt(vec2 q, float t) {
    float w = mix(0.6, 1.0, smoothstep(0.25, 0.6, valueNoise(q * 14.0 + vec2(t * 0.004, 0.0))));
    return w * step(0.16, valueNoise(q * 70.0 + 3.0));
}

float rhumb(vec2 v, float n, float px) {
    float a = atan(v.y, v.x);
    float s = TAU / n;
    float k = floor(a / s + 0.5);
    float w = mod(k, 4.0) < 0.5 ? 1.0 : 0.7;
    return stroke(length(v) * abs(sin(a - k * s)), px) * w;
}

vec2 kite(vec2 q, float k, float s, float len, float hw, float px) {
    float a = k * s;
    vec2 u = vec2(cos(a), sin(a));
    float along = dot(q, u);
    float side = dot(q, vec2(-u.y, u.x));
    if (along < 0.0 || along > len + px)
        return vec2(-1.0, 0.0);
    float edge = hw * (1.0 - along / len);
    float inside = abs(side) < edge ? 1.0 : 0.0;
    float rim = stroke((abs(side) - edge) * len / sqrt(len * len + hw * hw), px);
    float axis = stroke(side, px) * inside;
    float shade = side > 0.0 ? inside : 0.0;
    return vec2(inside, max(max(rim, axis), shade * 0.55));
}

float roseMark(vec2 q, float px) {
    float rho = length(q);
    if (rho > 1.2)
        return 0.0;
    float theta = atan(q.y, q.x);
    float s = TAU / 32.0;
    float m = 0.0;
    vec2 p8 = kite(q, floor(theta / (s * 4.0) + 0.5) * 4.0, s, 1.0, 0.12, px);
    if (p8.x > 0.5) {
        m = p8.y;
    } else {
        vec2 p4 = kite(q, floor((theta - s * 2.0) / (s * 4.0) + 0.5) * 4.0 + 2.0, s, 0.72, 0.075, px);
        if (p4.x > 0.5) {
            m = p4.y;
        } else {
            vec2 p2 = kite(q, floor((theta - s) / (s * 2.0) + 0.5) * 2.0 + 1.0, s, 0.5, 0.045, px);
            m = max(max(p8.y, p4.y), p2.y);
        }
    }
    m = max(m, stroke(rho - 1.0, px));
    m = max(m, stroke(rho - 1.07, px));
    m = max(m, spokes(rho, theta, 128.0, 0.0, 1.0, 1.07, px) * 0.8);
    m = max(m, stroke(rho - 0.16, px));
    vec2 north = vec2(abs(q.x), q.y - 1.13);
    m = max(m, (north.y > -0.06 && north.y < 0.09 && north.x < 0.05 * (1.0 - abs(north.y - 0.015) / 0.075)) ? 1.0 : 0.0);
    return m;
}

float landField(vec2 p) {
    float total = 0.0;
    float weight = 0.5;
    mat2 turn = mat2(0.8, -0.6, 0.6, 0.8);
    vec2 r = p * 2.2 + vec2(17.3, 4.1);
    for (int i = 0; i < 4; i++) {
        total += weight * valueNoise(r);
        r = turn * r * 2.03 + vec2(1.7, 9.2);
        weight *= 0.5;
    }
    vec2 clockAt = vec2(grid.x / grid.y * 0.5, 0.25);
    vec2 d = (p - clockAt) / vec2(0.42, 0.26);
    return total / 0.9375 - 0.35 * exp(-dot(d, d) * 1.5);
}

float digit(int n, vec2 p) {
    vec2 q = abs(p);
    if (q.x > 1.0 || q.y > 1.6)
        return 1e9;
    float d = 1e9;
    bool a = n != 1 && n != 4;
    bool b = n != 5 && n != 6;
    bool c = n != 2;
    bool dd = n != 1 && n != 4 && n != 7;
    bool e = n == 0 || n == 2 || n == 6 || n == 8;
    bool f = n != 1 && n != 2 && n != 3 && n != 7;
    bool g = n != 0 && n != 1 && n != 7;
    if (a) d = min(d, seg(p, vec2(-0.8, 1.4), vec2(0.8, 1.4)));
    if (b) d = min(d, seg(p, vec2(0.8, 1.4), vec2(0.8, 0.0)));
    if (c) d = min(d, seg(p, vec2(0.8, 0.0), vec2(0.8, -1.4)));
    if (dd) d = min(d, seg(p, vec2(-0.8, -1.4), vec2(0.8, -1.4)));
    if (e) d = min(d, seg(p, vec2(-0.8, 0.0), vec2(-0.8, -1.4)));
    if (f) d = min(d, seg(p, vec2(-0.8, 1.4), vec2(-0.8, 0.0)));
    if (g) d = min(d, seg(p, vec2(-0.8, 0.0), vec2(0.8, 0.0)));
    return d;
}

float seaMark(vec2 cell, float d, float t) {
    float m = 0.0;
    m = max(m, stroke(d + 6.0, 0.6) * 0.55);
    m = max(m, stroke(d + 11.0, 0.6) * step(0.4, fract((cell.x - cell.y) * 0.13)) * 0.4);
    m = max(m, stroke(d + 17.0, 0.6) * step(0.7, fract((cell.x + cell.y) * 0.11)) * 0.3);
    if (d < -22.0) {
        vec2 size = vec2(16.0, 11.0);
        float row = floor(cell.y / size.y);
        vec2 c = vec2(floor((cell.x + mod(row, 2.0) * size.x * 0.5) / size.x), row);
        float pick = hash12(c + 31.0);
        vec2 local = vec2(cell.x + mod(row, 2.0) * size.x * 0.5, cell.y) - (c + 0.5) * size;
        local.y += sin(t * 0.6 + pick * 6.28) * 0.6;
        if (pick > 0.55 && abs(local.x) < 5.0)
            m = max(m, stroke(local.y - 1.1 * sin(local.x * 0.95 + 1.2), 0.75) * 0.75);
        if (pick < 0.045 && d < -35.0) {
            vec2 sp = local / 2.6;
            float n1 = floor(hash12(c + 7.0) * 9.0) + 1.0;
            float n2 = floor(hash12(c + 13.0) * 10.0);
            float dg = min(digit(int(n1), sp + vec2(1.2, 0.0)), digit(int(n2), sp - vec2(1.2, 0.0)));
            m = max(m, stroke(dg * 2.6, 0.75) * 0.7);
        }
    }
    vec2 p = cell / grid.y;
    vec2 cd = (p - vec2(grid.x / grid.y * 0.5, 0.25)) / vec2(0.3, 0.2);
    return m * smoothstep(0.6, 1.0, dot(cd, cd));
}

float coastMark(vec2 cell) {
    vec2 p = cell / grid.y;
    float e = 1.0 / grid.y;
    float v = landField(p);
    float vx = landField(p + vec2(e, 0.0));
    float vy = landField(p + vec2(0.0, e));
    float g = max(length(vec2(vx - v, vy - v)), 1e-5);
    float lvl = 0.47;
    float d = (v - lvl) / g;
    float m = stroke(d, 1.3);
    if (d < 0.0)
        m = max(m, seaMark(cell, d, clock));
    m = max(m, stroke(d - 2.2, 0.6) * 0.6);
    m = max(m, stroke(d + 4.0, 0.6) * step(0.55, fract((cell.x + cell.y) * 0.17)) * 0.5);
    if (d > 3.0)
        m = max(m, step(0.86, hash12(cell)) * 0.4);
    vec2 n = normalize(vec2(vx - v, vy - v));
    if (d > 1.5 && d < 16.0) {
        vec2 tng = vec2(-n.y, n.x);
        float along = dot(cell, tng);
        float group = hash12(vec2(floor(along / 34.0), 5.0));
        float tick = floor(along / 3.0);
        float len = 3.0 + 11.0 * hash12(vec2(tick, 9.0));
        float inGroup = (group > 0.35 && fract(along / 34.0) < 0.62) ? 1.0 : 0.0;
        m = max(m, stroke(fract(along / 3.0) * 3.0 - 1.5, 0.55) * inGroup * step(d, len + 1.5) * 0.75);
    }
    if (abs(d) < 10.0) {
        vec2 portCell = (floor(cell / 26.0) + 0.5) * 26.0;
        if (hash12(portCell * 0.37) > 0.45) {
            vec2 pp = portCell / grid.y;
            float pv = landField(pp);
            vec2 pg = vec2(landField(pp + vec2(e, 0.0)) - pv, landField(pp + vec2(0.0, e)) - pv);
            float pd = (pv - lvl) / max(length(pg), 1e-5);
            if (abs(pd) < 13.0) {
                vec2 at = portCell - normalize(pg) * pd;
                float dp = length(cell - at);
                m = max(m, max(stroke(dp - 2.6, 0.7), clamp(1.6 - dp, 0.0, 1.0)));
            }
        }
    }
    if (d < -2.5 && d > -13.0) {
        vec2 rc = floor(cell / 5.0);
        float r = hash12(rc + 77.0);
        float cluster = valueNoise(cell * 0.05 + 40.0);
        if (r > 0.6 && cluster > 0.55) {
            vec2 l = cell - (rc + 0.5) * 5.0;
            float cross_ = (abs(l.x) < 1.6 && abs(l.y) < 0.5) || (abs(l.y) < 1.6 && abs(l.x) < 0.5) ? 1.0 : 0.0;
            float dot_ = length(l) < 0.8 ? 1.0 : 0.0;
            m = max(m, (r > 0.8 ? cross_ : dot_) * 0.8);
        }
    }
    return m;
}

float routeMark(vec2 cell) {
    vec2 wp[6] = vec2[6](vec2(0.47, 0.88), vec2(0.6, 0.93), vec2(0.74, 0.86), vec2(0.8, 0.68), vec2(0.93, 0.6), vec2(0.97, 0.42));
    float total = 0.0;
    for (int i = 0; i < 5; i++)
        total += length((wp[i + 1] - wp[i]) * grid);
    float budget = voyage * total;
    float walked = 0.0;
    float m = 0.0;
    for (int i = 0; i < 5; i++) {
        vec2 a = wp[i] * grid;
        vec2 b = wp[i + 1] * grid;
        float len = length(b - a);
        float f = clamp((budget - walked) / len, 0.0, 1.0);
        if (f > 0.0) {
            vec2 e = mix(a, b, f);
            vec2 ab = e - a;
            float h = clamp(dot(cell - a, ab) / max(dot(ab, ab), 1e-5), 0.0, 1.0);
            float along = walked + h * length(ab);
            float d = length(cell - a - ab * h);
            m = max(m, stroke(d, 0.9) * step(0.35, fract(along / 7.0)));
            float fix_ = floor(along / 38.0 + 0.5) * 38.0;
            if (fix_ > 0.0 && fix_ < budget) {
                vec2 fp = a + normalize(b - a) * (fix_ - walked);
                if (fix_ >= walked && fix_ <= walked + len * f) {
                    vec2 l = cell - fp;
                    m = max(m, max(stroke(abs(l.x) - abs(l.y), 0.6) * step(max(abs(l.x), abs(l.y)), 2.2), 0.0));
                }
            }
        }
        if (budget > walked) {
            vec2 l = cell - a;
            m = max(m, stroke(length(l) - 2.4, 0.7));
        }
        walked += len;
    }
    vec2 dest = wp[5] * grid;
    float arrive = smoothstep(0.97, 1.0, voyage);
    float dd = length(cell - dest);
    m = max(m, arrive * max(stroke(dd - 4.0, 0.8), max(stroke(dd - 7.0, 0.6) * 0.6, clamp(2.0 - dd, 0.0, 1.0))));
    vec2 start = wp[0] * grid;
    float ds = length(cell - start);
    m = max(m, max(stroke(ds - 4.0, 0.8), clamp(2.0 - ds, 0.0, 1.0)));
    return m;
}

float sealRings(vec2 q, float px) {
    float r = length(q);
    float m = max(stroke(r - 1.0, px * 1.5), stroke(r - 0.965, px));
    m = max(m, max(stroke(r - 0.74, px * 1.3), stroke(r - 0.71, px)));
    float a = atan(q.y, q.x);
    float tick = abs(fract(a / TAU * 72.0) - 0.5);
    m = max(m, step(0.965, r) * step(r, 1.0) * stroke(tick * 2.0, 0.3) * 0.6);
    return m;
}

float invertedStar(vec2 q, float rad, float px) {
    vec2 v[5];
    for (int k = 0; k < 5; k++) {
        float a = -1.5707963 + float(k) * TAU / 5.0;
        v[k] = rad * vec2(cos(a), sin(a));
    }
    float star = 1e9;
    for (int k = 0; k < 5; k++)
        star = min(star, seg(q, v[k], v[int(mod(float(k) + 2.0, 5.0))]));
    return max(stroke(star, px * 1.8), stroke(abs(star - 0.03), px * 0.8) * 0.6);
}

float leviathanCross(vec2 q, float px) {
    float d = 1e9;
    d = min(d, abs(length(q - vec2(-0.13, -0.36)) - 0.13));
    d = min(d, abs(length(q - vec2(0.13, -0.36)) - 0.13));
    d = min(d, seg(q, vec2(0.0, -0.36), vec2(0.0, 0.56)));
    d = min(d, seg(q, vec2(-0.2, 0.36), vec2(0.2, 0.36)));
    d = min(d, seg(q, vec2(-0.3, 0.12), vec2(0.3, 0.12)));
    return stroke(d, px * 1.8);
}

float invertedCross(vec2 q, float px) {
    float d = seg(q, vec2(0.0, 0.6), vec2(0.0, -0.62));
    d = min(d, seg(q, vec2(-0.3, -0.24), vec2(0.3, -0.24)));
    float m = stroke(d, px * 2.2);
    m = max(m, stroke(abs(d - 0.045), px * 0.8) * 0.6);
    for (int k = 0; k < 4; k++) {
        float a = float(k) * TAU / 4.0 + 0.785398;
        vec2 c = 0.55 * vec2(cos(a), sin(a));
        m = max(m, max(stroke(length(q - c) - 0.05, px), clamp(1.0 - (length(q - c) - 0.015) / px, 0.0, 1.0)));
    }
    return m;
}

float chaliceSigil(vec2 q, float px) {
    float d = 1e9;
    vec2 tl = vec2(-0.42, 0.42), tr = vec2(0.42, 0.42), bt = vec2(0.0, -0.1);
    d = min(d, seg(q, tl, bt));
    d = min(d, seg(q, tr, bt));
    d = min(d, seg(q, tl, tr));
    d = min(d, seg(q, vec2(-0.3, 0.56), vec2(0.18, 0.02)));
    d = min(d, seg(q, vec2(0.3, 0.56), vec2(-0.18, 0.02)));
    d = min(d, seg(q, bt, vec2(0.0, -0.5)));
    d = min(d, seg(q, vec2(-0.22, -0.5), vec2(0.22, -0.5)));
    d = min(d, seg(q, vec2(-0.22, -0.5), vec2(-0.22, -0.38)));
    d = min(d, seg(q, vec2(0.22, -0.5), vec2(0.22, -0.38)));
    d = min(d, seg(q, vec2(-0.12, -0.3), vec2(0.12, -0.3)));
    float m = stroke(d, px * 1.6);
    vec2 ends[5] = vec2[5](vec2(-0.3, 0.56), vec2(0.3, 0.56), vec2(-0.22, -0.38), vec2(0.22, -0.38), vec2(0.0, 0.2));
    for (int i = 0; i < 5; i++)
        m = max(m, stroke(length(q - ends[i]) - 0.04, px));
    return m;
}

float abyssMark(vec2 cell, float t) {
    float rad = 0.14 * grid.y;
    float px = 0.75 / rad;
    float m = 0.0;
    vec2 cs[4] = vec2[4](vec2(0.1, 0.27), vec2(0.9, 0.27), vec2(0.1, 0.74), vec2(0.9, 0.74));
    for (int i = 0; i < 4; i++) {
        vec2 c = cs[i] * grid + vec2(cs[i].x < 0.5 ? 70.0 / 3.0 : -70.0 / 3.0, 0.0);
        vec2 q = (cell - c) / rad;
        q.y = -q.y;
        if (dot(q, q) > 1.3)
            continue;
        float s = sealRings(q, px);
        if (i == 0)
            s = max(s, invertedStar(q, 0.71, px));
        else if (i == 1)
            s = max(s, leviathanCross(q, px));
        else if (i == 2)
            s = max(s, invertedCross(q, px));
        else
            s = max(s, chaliceSigil(q, px));
        m = max(m, s * (0.85 + 0.15 * sin(t * 0.7 + float(i) * 1.7)));
    }
    return m;
}

float candleMark(vec2 cell, float t) {
    vec2 base = vec2(0.5 * grid.x, 0.86 * grid.y);
    vec2 p = (cell - base) / 2.2;
    p.y = -p.y;
    float flick = 0.8 + 0.2 * valueNoise(vec2(t * 3.1, 7.0)) + 0.06 * sin(t * 11.0);
    float sway = (valueNoise(vec2(t * 1.3, 2.0)) - 0.5) * 1.6;
    float m = 0.0;
    float hw = 3.5;
    float top = 26.0;
    if (abs(p.x) < hw && p.y > -1.2 && p.y < top) {
        float edge = smoothstep(hw - 1.2, hw, abs(p.x));
        float side = 0.32 - 0.1 * (p.x / hw);
        m = max(m, side + 0.25 * edge);
    }
    m = max(m, stroke(p.y - top, 0.6) * step(abs(p.x), hw) * 0.55);
    vec2 drip = vec2(hw - 0.5, top - 5.0);
    m = max(m, (abs(p.x - drip.x) < 1.0 && p.y < top && p.y > drip.y - 3.0 * (1.0 + 0.5 * step(0.0, p.x))) ? 0.5 : 0.0);
    m = max(m, stroke(p.x, 0.5) * step(top, p.y) * step(p.y, top + 2.5) * 0.7);
    vec2 f = p - vec2(0.0, top + 2.0);
    float fh = 10.0 * (0.9 + 0.1 * flick);
    float u = clamp(f.y / fh, 0.0, 1.0);
    float fx = f.x - sway * u * u;
    float width = 2.8 * sqrt(u) * (1.0 - u) * 1.9 + 0.4;
    if (f.y > -1.0 && f.y < fh) {
        float k = abs(fx) / width;
        float body = clamp(1.0 - k, 0.0, 1.0);
        m = max(m, smoothstep(0.0, 0.5, body) * (0.55 + 0.35 * flick) * (1.0 - 0.4 * u));
    }
    float dishY = -1.2;
    float dish = length(vec2(p.x / 13.0, (p.y - dishY) / 2.2));
    m = max(m, stroke((dish - 1.0) * 6.0, 0.9) * 0.6);
    m = max(m, (dish < 1.0 && p.y < dishY) ? 0.28 : 0.0);
    m = max(m, stroke(p.y - dishY, 0.5) * step(abs(p.x), 13.0) * 0.45);
    m = max(m, stroke(length(vec2(p.x - 15.5, p.y - dishY)) - 2.6, 0.6) * 0.55);
    float cw = hw + 1.6;
    if (abs(p.x) < cw && p.y > dishY && p.y < 4.0) {
        float rim = max(stroke(abs(p.x) - cw + 0.5, 0.6), stroke(p.y - 4.0 + 0.5, 0.6));
        m = max(m, max(0.4 - 0.12 * (p.x / cw), rim * 0.75));
    }
    m = max(m, stroke(length(vec2(p.x / cw, (p.y - 4.0) / 0.9)) - 1.0, 0.25) * 0.6);
    m = max(m, stroke(length(vec2(p.x, (p.y - dishY + 3.2) / 0.6)) - 5.0, 0.6) * step(p.y, dishY - 2.0) * 0.35);
    for (int i = 0; i < 7; i++) {
        float fi = float(i);
        float speed = 0.05 + 0.04 * hash12(vec2(fi, 3.0));
        float ph = fract(t * speed + hash12(vec2(fi, 9.0)));
        vec2 e = vec2(sway * 0.5 + sin(ph * 5.0 + fi * 2.3) * 4.0 * ph + (hash12(vec2(fi, 5.0)) - 0.5) * 6.0 * ph, top + 10.0 + ph * 70.0);
        float glow = (1.0 - ph) * (0.6 + 0.4 * sin(t * 9.0 + fi * 4.0));
        m = max(m, clamp(1.2 - length(p - e), 0.0, 1.0) * glow);
    }
    float r = length((p - vec2(0.0, top + 6.0)) / vec2(1.0, 1.25));
    m = max(m, 0.22 * flick * exp(-r * r / 260.0));
    return m * 0.9;
}

float portolanMark(vec2 q, vec2 cell, float t, float px) {
    float rose = 0.62;
    float m = roseMark(q / rose, px / rose);
    float rho = length(q);
    float net = 0.0;
    if (rho > rose * 1.1) {
        net = rhumb(q, 32.0, px);
        for (int i = 0; i < 16; i++) {
            float a = TAU * (float(i) + 0.5) / 16.0;
            vec2 hub = 1.75 * vec2(cos(a), sin(a));
            float dh = length(q - hub);
            net = max(net, rhumb(q - hub, 16.0, px) * 0.75);
            m = max(m, stroke(dh - 0.035, px) * 0.9);
        }
        float theta = atan(q.y, q.x);
        net = max(net, stroke(rho - 1.75, px) * step(0.5, fract(theta / TAU * 200.0)));
    }
    vec2 bar0 = vec2(0.66, 0.925) * grid;
    vec2 bar1 = vec2(0.9, 0.925) * grid;
    float barH = 0.012 * grid.y;
    float u = (cell.x - bar0.x) / (bar1.x - bar0.x);
    if (u > -0.01 && u < 1.01 && abs(cell.y - bar0.y) < barH + 1.0) {
        float box = max(stroke(abs(cell.y - bar0.y) - barH, 0.75), stroke(min(abs(cell.x - bar0.x), abs(cell.x - bar1.x)), 0.75) * step(abs(cell.y - bar0.y), barH));
        float segs = floor(u * 10.0);
        float filled = (mod(segs, 2.0) < 0.5 && cell.y < bar0.y && u >= 0.0 && u <= 1.0) || (mod(segs, 2.0) > 0.5 && cell.y >= bar0.y && u >= 0.0 && u <= 1.0) ? 0.7 : 0.0;
        m = max(m, max(box, filled));
    }
    float wear = wearAt(q, t);
    float coast = length(q) > rose * 1.15 ? coastMark(cell) : 0.0;
    return max(max(m * wear, coast * 0.85 * wear), net * 0.68 * wear);
}

float spiralDial(vec2 cell, vec2 centre, float radius, float turns, float count, float frac, float sub, float subSectors, float px) {
    vec2 q = (cell - centre) / radius;
    q.y = -q.y;
    float rho = length(q);
    if (rho > 1.12)
        return 0.0;
    float theta = atan(q.y, q.x);
    float cw = fract((1.5707963 - theta) / TAU);
    float r0 = 0.32;
    float dr = (0.95 - r0) / (turns + 1.0);
    float b = stroke(rho - 1.0, px);
    float m = stroke(rho - 1.06, px) * step(0.5, fract(theta / TAU * 120.0));
    float f = (rho - r0) / dr - cw;
    if (rho > r0 - dr && rho < 0.97 && f > -0.5 && f < turns + 0.5)
        m = max(m, stroke(abs(f - floor(f + 0.5)) * dr, px));
    if (rho > r0 && rho < 0.95 && f > 0.0 && f < turns)
        m = max(m, spokes(rho, theta, count / turns, 0.0, r0, 0.95, px) * 0.5);
    float s = frac * turns;
    float pa = 1.5707963 - fract(s) * TAU;
    vec2 pdir = vec2(cos(pa), sin(pa));
    float pr = r0 + dr * (floor(s) + fract(s) + 0.5);
    b = max(b, stroke(seg(q, vec2(0.0), pdir * pr), px));
    b = max(b, clamp(1.0 - (length(q - pdir * pr) - 0.035) / px, 0.0, 1.0));
    b = max(b, stroke(rho - 0.24, px));
    float sl = TAU / subSectors;
    if (rho < 0.24)
        m = max(m, spokes(rho, theta, subSectors, 1.5707963, 0.0, 0.24, px));
    float sa = 1.5707963 - (floor(sub * subSectors) + 0.5) * sl;
    b = max(b, stroke(seg(q, vec2(0.0), 0.2 * vec2(cos(sa), sin(sa))), px));
    return max(b, m * 0.75) * wearAt(q * 0.6 + centre / radius, 0.0);
}

float arcPart(vec2 p, vec2 c, float r, float a0, float span, float px) {
    vec2 v = p - c;
    float rel = mod(atan(v.y, v.x) - a0, TAU);
    return rel < span ? stroke(length(v) - r, px) : 0.0;
}

float linePart(vec2 p, vec2 a, vec2 b, float f, float px) {
    return f > 0.0 ? stroke(seg(p, a, mix(a, b, clamp(f, 0.0, 1.0))), px) : 0.0;
}

float dashed(vec2 p, vec2 a, vec2 b, float period) {
    vec2 ba = b - a;
    return step(0.45, fract(dot(p - a, ba) / dot(ba, ba) * length(ba) / period));
}

float constructionMark(vec2 q, float px) {
    vec2 o = vec2(0.55, 0.45);
    float r = 0.42;
    float s = work * 8.5;
    float m = 0.0;
    float lite = 0.0;
    vec2 hl = o - vec2(1.35 * r, 0.0);
    vec2 hr = o + vec2(1.35 * r, 0.0);
    lite = max(lite, linePart(q, hl, hr, s, px) * dashed(q, hl, hr, 0.03));
    m = max(m, arcPart(q, o, r, 0.0, TAU * clamp(s - 1.0, 0.0, 1.0), px));
    vec2 vb = o - vec2(0.0, 1.35 * r);
    vec2 vt = o + vec2(0.0, 1.35 * r);
    lite = max(lite, linePart(q, vb, vt, s - 2.0, px) * dashed(q, vb, vt, 0.03));
    for (int k = 0; k < 6; k++) {
        float fk = float(k);
        float a = fk * TAU / 6.0;
        vec2 pk = o + r * vec2(cos(a), sin(a));
        float st = 3.0 + mod(fk, 3.0);
        float f = clamp(s - st, 0.0, 1.0);
        lite = max(lite, arcPart(q, pk, r, a + 3.14159265 - 1.3, 2.6 * f, px));
        vec2 nk = o + r * vec2(cos(a + TAU / 6.0), sin(a + TAU / 6.0));
        m = max(m, linePart(q, pk, nk, (s - 6.0) * 6.0 - fk, px));
        vec2 tk = o + r * vec2(cos(a + TAU / 3.0), sin(a + TAU / 3.0));
        lite = max(lite, linePart(q, pk, tk, (s - 7.0) * 6.0 - fk, px) * dashed(q, pk, tk, 0.025));
        if (s > 8.0)
            m = max(m, max(stroke(length(q - pk) - 0.018, px), clamp(1.0 - (length(q - pk) - 0.006) / px, 0.0, 1.0)));
    }
    if (s > 8.0) {
        m = max(m, stroke(length(q - o) - 0.025, px));
        vec2 c = q - o;
        m = max(m, (c.x > 0.0 && c.y > 0.0 && c.x < 0.06 && c.y < 0.06 && (abs(c.x - 0.06) < px * 1.2 || abs(c.y - 0.06) < px * 1.2)) ? 1.0 : 0.0);
        lite = max(lite, arcPart(q, o + vec2(r, 0.0), 2.0 * r * 0.866, 1.5707963 + 0.62, 0.9, px));
    }
    float wear = wearAt(q, 0.0);
    return max(m * wear, lite * 0.8 * wear);
}

float prismMark(vec2 cell, float t) {
    vec2 c = vec2(0.585, 0.83) * grid;
    float sz = 0.11 * grid.y;
    vec2 l = cell - c;
    l.y = -l.y;
    if (abs(l.x) > sz * 3.6 || abs(l.y) > sz * 1.8)
        return 0.0;
    vec2 apex = vec2(0.0, 0.577 * sz);
    vec2 bl = vec2(-0.5 * sz, -0.289 * sz);
    vec2 br = vec2(0.5 * sz, -0.289 * sz);
    float m = 0.0;
    m = max(m, stroke(min(seg(l, apex, bl), min(seg(l, bl, br), seg(l, br, apex))), 0.75));
    vec2 entry = mix(apex, bl, 0.58);
    vec2 exit_ = mix(apex, br, 0.62);
    vec2 from = entry + vec2(-2.8 * sz, 0.55 * sz);
    m = max(m, stroke(seg(l, from, entry), 0.75));
    m = max(m, stroke(seg(l, entry, exit_), 0.6) * 0.7);
    vec2 v = l - exit_;
    float ang = atan(v.y, v.x);
    float dist = length(v);
    float a0 = -0.12;
    float a1 = -0.62;
    if (dist > 0.5 && dist < 2.6 * sz && ang < a0 && ang > a1) {
        float band = floor((a0 - ang) / (a0 - a1) * 7.0);
        m = max(m, (0.18 + 0.06 * mod(band, 2.0)) * (1.0 - dist / (2.6 * sz)) * 1.6);
    }
    for (int i = 0; i < 8; i++) {
        float a = mix(a0, a1, float(i) / 7.0);
        vec2 d = vec2(cos(a), sin(a));
        float along = dot(v, d);
        if (along > 0.0 && along < 2.6 * sz) {
            float shimmer = 0.7 + 0.3 * step(0.5, fract(along / 4.0 - t * 0.4 + float(i) * 0.13));
            m = max(m, stroke(dot(v, vec2(-d.y, d.x)), 0.6) * (1.0 - float(i) * 0.07) * shimmer);
        }
    }
    return m * wearAt(l / sz, 0.0);
}

float gearsMark(vec2 q, vec2 cell, float t, float px) {
    float m = constructionMark(q, px * 1.6);
    m = max(m, prismMark(cell, t));
    float dpx = 0.75;
    m = max(m, spiralDial(cell, vec2(0.84, 0.37) * grid, 0.15 * grid.y, 5.0, 235.0, dials.x, dials.z, 4.0, dpx / (0.15 * grid.y)));
    m = max(m, spiralDial(cell, vec2(0.86, 0.74) * grid, 0.125 * grid.y, 4.0, 223.0, dials.y, dials.w, 3.0, dpx / (0.125 * grid.y)));
    return m;
}

float bayer4(vec2 cell) {
    ivec2 c = ivec2(mod(cell, 4.0));
    int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
    return (float(m[c.y * 4 + c.x]) + 0.5) / 16.0;
}

vec4 ramp(float tone, float threshold) {
    float t = clamp(tone, 0.0, 1.0) * 3.0;
    if (t < 1.0)
        return t > threshold ? shadow : ground;
    if (t < 2.0)
        return t - 1.0 > threshold ? mid : shadow;
    return t - 2.0 > threshold ? peak : mid;
}

void main() {
    vec2 cell = floor(qt_TexCoord0 * grid);
    float up = 1.0 - (cell.y + 0.5) / grid.y;

    vec2 away = cell - pointer;
    float dist = length(away);
    vec2 dir = dist > 0.001 ? away / dist : vec2(0.0);
    float shove = 14.0 * exp(-dist * dist / 900.0);
    float wave = 3.0 * ripple * sin(dist * 0.45 - clock * 7.0) * exp(-dist / 40.0);
    vec2 p = (cell - dir * (shove + wave) * reach) / grid.y;

    vec2 warp = vec2(layered(p * 1.6 + vec2(drift * 0.031, 0.0)), layered(p * 1.6 + vec2(4.1, drift * 0.026)));
    float sheet = layered(vec2(p.x * 1.4, p.y * 2.6) + 2.2 * warp + vec2(drift * 0.018, -drift * 0.012));
    float wisps = layered(vec2(p.x * 3.2, p.y * 9.0) + 3.0 * warp + vec2(drift * 0.05, 0.0));

    float tone = smoothstep(0.4, 0.8, sheet) * (0.35 + 1.1 * smoothstep(0.38, 0.78, wisps));
    float floor_ = smoothstep(0.05, 0.75, 1.0 - up + (warp.y - 0.5) * 0.25);
    tone *= floor_ * floor_ * 0.6;
    tone *= mix(1.0, 0.6, night) * (1.0 + 0.25 * swell);
    vec2 inkCell = cell - dir * (shove + wave) * reach * (1.0 - smoothstep(45.0, 70.0, dist));
    float ink = texture(glyphs, (floor(inkCell) + 0.5) / grid).a;
    tone = max(tone, ink * (0.5 + 0.5 * smoothstep(0.3, 0.8, wisps)) * mix(1.0, 0.75, night));
    if (astro + portolan + gears + home + abyss > 0.0) {
        float radius = 0.496 * grid.y;
        vec2 centre = vec2(0.42 * radius, grid.y - 0.38 * radius);
        vec2 at = floor(inkCell) + 0.5;
        vec2 q = (at - centre) / radius;
        q.y = -q.y;
        float px = 0.75 / radius;
        float lift = (0.9 + 0.1 * smoothstep(0.3, 0.8, wisps)) * mix(1.0, 0.85, night);
        float mark = 0.0;
        if (astro > 0.0)
            mark = max(mark, astro * sigilMark(q, clock, px));
        float chart = max(portolan, home);
        if (chart > 0.0)
            mark = max(mark, chart * max(portolanMark(q, at, clock, px), routeMark(at)));
        if (gears > 0.0)
            mark = max(mark, gears * gearsMark(q, at, clock, px));
        if (abyss > 0.0)
            mark = max(mark, abyss * abyssMark(at, clock));
        tone = max(tone, mark * lift);
    }
    tone = max(tone, texture(fine, (floor(inkCell) + 0.5) / grid).a * 0.95);
    if (vigil > 0.0) {
        vec2 cp = (floor(cell) + 0.5 - vec2(0.5 * grid.x, 0.86 * grid.y + 0.0)) / vec2(55.0, 75.0);
        tone *= 1.0 - 0.75 * vigil * exp(-dot(cp + vec2(0.0, 0.35), cp + vec2(0.0, 0.35)) * 2.0);
        tone = max(tone, vigil * candleMark(floor(cell) + 0.5, clock));
    }
    tone *= 1.0 - 0.9 * reach * exp(-dist * dist / 220.0);

    vec4 colour = ramp(tone, bayer4(cell));

    float sparkle = hash12(cell * 1.37 + 11.0);
    if (night > 0.5 && sparkle > 0.9985 && up > 0.45) {
        float on = step(0.25, fract(sparkle * 517.0 + clock * (0.03 + 0.04 * hash12(cell.yx))));
        if (on > 0.5)
            colour = mid;
    }

    float period = 41.0;
    float round_ = floor(clock / period);
    float life = (clock - round_ * period) / 1.1;
    if (night > 0.5 && life < 1.0) {
        vec2 origin = vec2(0.15 + 0.7 * hash12(vec2(round_, 7.0)), 0.05 + 0.2 * hash12(vec2(round_, 9.0))) * grid;
        vec2 heading = normalize(vec2(1.0, 0.33));
        vec2 rel = cell - (origin + heading * 120.0 * life);
        float behind = -dot(rel, heading);
        float side = abs(dot(rel, vec2(-heading.y, heading.x)));
        if (behind >= 0.0 && behind < 22.0 * (1.0 - life) + 2.0 && side < 0.6)
            colour = peak;
    }

    if (night > 0.5) {
        for (int i = 0; i < 16; i++) {
            float fi = float(i);
            float life = grid.y * 0.5;
            float speed = 5.0 + 7.0 * hash12(vec2(fi, 3.1));
            float rise = mod(clock * speed + hash12(vec2(fi, 1.7)) * life, life);
            vec2 ember = vec2(hash12(vec2(fi, 5.3 + floor((clock * speed + hash12(vec2(fi, 1.7)) * life) / life))) * grid.x + 3.0 * sin(clock * 0.8 + fi * 2.3), grid.y - 1.0 - rise);
            if (all(lessThan(abs(cell - floor(ember)), vec2(0.5)))) {
                float fade = 1.0 - rise / life;
                float flicker = step(0.3, hash12(vec2(fi, floor(clock * 9.0))));
                colour = fade * flicker > 0.55 ? peak : (fade * flicker > 0.15 ? mid : colour);
            }
        }
    }

    fragColor = colour * qt_Opacity;
}
