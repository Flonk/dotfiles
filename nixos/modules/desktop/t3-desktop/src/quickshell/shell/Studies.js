.pragma library

function caption(ctx, font, x, y, h, fig, words) {
    ctx.font = Math.round(h * 1.25) + "px \"" + font + "\"";
    ctx.fillText(fig, x, y);
    ctx.font = Math.round(h) + "px \"" + font + "\"";
    for (var i = 0; i < words.length; i++)
        ctx.fillText(words[i], x, y + h * 1.35 * (i + 1));
}

function dashedLine(ctx, x0, y0, x1, y1, dash) {
    var len = Math.hypot(x1 - x0, y1 - y0);
    var n = Math.max(1, Math.floor(len / dash));
    ctx.beginPath();
    for (var i = 0; i < n; i += 2) {
        var a = i / n;
        var b = Math.min(1, (i + 1) / n);
        ctx.moveTo(x0 + (x1 - x0) * a, y0 + (y1 - y0) * a);
        ctx.lineTo(x0 + (x1 - x0) * b, y0 + (y1 - y0) * b);
    }
    ctx.stroke();
}

function label(ctx, font, s, x, y, h) {
    ctx.font = Math.round(h) + "px \"" + font + "\"";
    ctx.fillText(s, x, y);
}

function pythagoras(ctx, font, x, y, u, lh) {
    var a = 3 * u, b = 4 * u;
    var A = [x, y], B = [x + b, y], C = [x, y - a];
    ctx.beginPath();
    ctx.moveTo(A[0], A[1]); ctx.lineTo(B[0], B[1]); ctx.lineTo(C[0], C[1]); ctx.closePath();
    ctx.rect(x, y, b, b);
    ctx.rect(x - a, y - a, a, a);
    var dx = B[0] - C[0], dy = B[1] - C[1];
    ctx.moveTo(C[0], C[1]);
    ctx.lineTo(C[0] + dy, C[1] - dx);
    ctx.lineTo(B[0] + dy, B[1] - dx);
    ctx.lineTo(B[0], B[1]);
    ctx.stroke();
    ctx.beginPath();
    ctx.rect(x, y - u * 0.4, u * 0.4, u * 0.4);
    ctx.stroke();
    label(ctx, font, "a", x - a * 0.5 - lh * 0.2, y - a * 0.4, lh);
    label(ctx, font, "b", x + b * 0.45, y + b * 0.55, lh);
    label(ctx, font, "c", x + b * 0.5 + a * 0.15, y - a * 0.5 - lh * 0.3, lh);
}

function conic(ctx, x, y, h) {
    var r = h * 0.42;
    ctx.beginPath();
    ctx.moveTo(x, y - h);
    ctx.lineTo(x - r, y);
    ctx.moveTo(x, y - h);
    ctx.lineTo(x + r, y);
    ctx.moveTo(x + r, y);
    ctx.ellipse(x - r, y - r * 0.18, 2 * r, r * 0.36);
    ctx.stroke();
    ctx.beginPath();
    var ex = x - r * 0.05, ey = y - h * 0.42, er = r * 0.42;
    ctx.save();
    ctx.translate(ex, ey);
    ctx.rotate(-0.38);
    ctx.moveTo(er, 0);
    ctx.ellipse(-er, -er * 0.32, 2 * er, er * 0.64);
    ctx.restore();
    ctx.stroke();
    dashedLine(ctx, x - r * 0.9, y - h * 0.2, x + r * 0.8, y - h * 0.66, h * 0.04);
    ctx.beginPath();
    ctx.moveTo(x + r * 0.2, y);
    ctx.quadraticCurveTo(x + r * 0.55, y - h * 0.75, x + r * 0.95, y - h * 0.02);
    ctx.stroke();
}

function wave(ctx, font, x, y, w, h, lh) {
    ctx.beginPath();
    ctx.moveTo(x, y); ctx.lineTo(x + w, y);
    ctx.moveTo(x, y - h); ctx.lineTo(x, y + h);
    for (var t = 1; t < 8; t++) {
        ctx.moveTo(x + w * t / 8, y - h * 0.06);
        ctx.lineTo(x + w * t / 8, y + h * 0.06);
    }
    ctx.stroke();
    ctx.beginPath();
    for (var i = 0; i <= 120; i++) {
        var f = i / 120;
        var v = Math.exp(-2.2 * f) * Math.cos(f * Math.PI * 7);
        if (i === 0) ctx.moveTo(x + f * w, y - v * h * 0.9);
        else ctx.lineTo(x + f * w, y - v * h * 0.9);
    }
    ctx.stroke();
    ctx.beginPath();
    for (var k = 0; k <= 60; k++) {
        var g = k / 60;
        var e = Math.exp(-2.2 * g) * h * 0.9;
        if (k % 2 === 0) ctx.moveTo(x + g * w, y - e);
        else ctx.lineTo(x + g * w, y - e);
    }
    ctx.stroke();
    label(ctx, font, "t", x + w + lh * 0.3, y + lh * 0.3, lh);
    label(ctx, font, "x", x - lh * 0.2, y - h - lh * 0.4, lh);
}

function paint(ctx, W, H, font) {
    ctx.reset();
    ctx.strokeStyle = "white";
    ctx.fillStyle = "white";
    ctx.lineWidth = Math.max(1.5, H * 0.0018);
    ctx.lineCap = "round";
    var lh = H * 0.014;
    pythagoras(ctx, font, W * 0.07, H * 0.23, H * 0.02, lh);
    caption(ctx, font, W * 0.035, H * 0.36, lh, "Fig. I.", ["de quadratis laterum", "trianguli rectanguli"]);
    conic(ctx, W * 0.215, H * 0.3, H * 0.17);
    caption(ctx, font, W * 0.175, H * 0.36, lh, "Fig. II.", ["sectiones coni", "ellipsis et parabola"]);
    wave(ctx, font, W * 0.04, H * 0.88, W * 0.12, H * 0.05, lh);
    caption(ctx, font, W * 0.04, H * 0.95, lh, "Fig. V.", ["motus oscillatorius decrescens"]);
    caption(ctx, font, W * 0.25, H * 0.87, lh, "Fig. IV.", ["hexagoni inscriptio", "circino et regula"]);
    caption(ctx, font, W * 0.5, H * 0.95, lh, "Fig. VI.", ["lucis per prisma refractio"]);
}

function pendula(ctx, W, H, font, now) {
    ctx.reset();
    ctx.strokeStyle = "white";
    ctx.fillStyle = "white";
    ctx.lineWidth = Math.max(1.5, H * 0.0018);
    ctx.lineCap = "round";
    var lh = H * 0.014;
    var bar = [W * 0.575, W * 0.705];
    var py = H * 0.43;
    ctx.beginPath();
    ctx.moveTo(bar[0], py); ctx.lineTo(bar[1], py);
    for (var x = bar[0]; x < bar[1]; x += H * 0.012) {
        ctx.moveTo(x, py); ctx.lineTo(x + H * 0.008, py - H * 0.01);
    }
    ctx.stroke();
    var lens = [0.1, 0.16, 0.225];
    var amp = 0.32;
    for (var i = 0; i < lens.length; i++) {
        var px = W * (0.6 + i * 0.04);
        var L = H * lens[i];
        var period = 2.6 * Math.sqrt(lens[i] / 0.1);
        var th = amp * Math.sin(now / 1000 * 2 * Math.PI / period + i * 0.7);
        var bx = px + Math.sin(th) * L, by = py + Math.cos(th) * L;
        ctx.beginPath();
        ctx.arc(px, py, L, Math.PI / 2 - amp, Math.PI / 2 + amp);
        ctx.globalAlpha = 0.45;
        ctx.stroke();
        ctx.globalAlpha = 1;
        ctx.beginPath();
        ctx.moveTo(px, py); ctx.lineTo(bx, by);
        ctx.stroke();
        ctx.beginPath();
        ctx.arc(bx, by, H * 0.008, 0, 2 * Math.PI);
        ctx.fill();
        dashedLine(ctx, px, py, px, py + L + H * 0.012, H * 0.006);
    }
    caption(ctx, font, W * 0.575, H * 0.43 + H * 0.27, lh, "Fig. III.", ["de isochronismo", "pendulorum"]);
}

