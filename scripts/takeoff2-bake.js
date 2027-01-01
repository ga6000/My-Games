#!/usr/bin/env node
// Bakes the Takeoff 2 mothership's light map into takeoff/t2-bake.js (sun shadows, ambient
// occlusion, lamps). Run after any change to the shapes in takeoff/t2-hull.js. About ten seconds.
"use strict";
const fs = require("fs"), path = require("path"), zlib = require("zlib"), vm = require("vm");
const dir = path.join(__dirname, "..", "takeoff");
const stub = { THREE: null, Math, console, Float32Array, Array, Object, document: { createElement: () => ({ getContext: () => ({ createImageData: (w, h) => ({ data: new Uint8ClampedArray(w * h * 4) }), putImageData() {}, createRadialGradient: () => ({ addColorStop() {} }), fillRect() {} }) }) } };
vm.createContext(stub); stub.window = stub; stub.self = stub; stub.globalThis = stub;
vm.runInContext(fs.readFileSync(path.join(dir, "lib/three.min.js"), "utf8"), stub);
const src = ["t2-kit.js", "t2-hull.js"].map(f => fs.readFileSync(path.join(dir, f), "utf8")).join("\n") + "\nthis.OUT={B:t2HB,chart:t2Chart,sun:[T2.sun.x,T2.sun.y,T2.sun.z],AT:T2_AT,bay:T2_BAY};";
vm.runInContext(src, stub);
const { B, chart, sun, AT, bay } = stub.OUT, H = chart.h;
const L = [], lamp = (x, y, z, c, r) => L.push({ p: [x, y, z], c, r });
for (let x = -990; x < 1160; x += 48) if (x < bay.x0 - 10 || x > bay.x1 + 10) lamp(x, -46, 14, [1.5, .9, .36], 32);
for (let x = -960; x < 1160; x += 85) lamp(x, 9, -20, [1.0, .7, .36], 32);
lamp(225, -90, -24, [1.9, 1.6, 1.1], 120); lamp(-1080, -130, 50, [3.2, 1.5, .6], 200);
const BW = 20, bins = {}; B.forEach((b, i) => { for (let k = Math.floor(b.a[0] / BW); k <= Math.floor(b.b[0] / BW); k++) (bins[k] = bins[k] || []).push(i); });
const mark = new Int32Array(B.length); let stamp = 0;
function hit(ox, oy, oz, dx, dy, dz, max) {
    const o = [ox, oy, oz], d = [dx, dy, dz], xe = ox + dx * max; stamp++;
    for (let k = Math.floor(Math.min(ox, xe) / BW), k1 = Math.floor(Math.max(ox, xe) / BW); k <= k1; k++) {
        const l = bins[k]; if (!l) continue;
        for (const i of l) {
            if (mark[i] === stamp) continue; mark[i] = stamp;
            const b = B[i]; let t0 = .02, t1 = max, ok = true;
            for (let a = 0; a < 3; a++) {
                if (Math.abs(d[a]) < 1e-6) { if (o[a] < b.a[a] || o[a] > b.b[a]) { ok = false; break; } continue; }
                let u = (b.a[a] - o[a]) / d[a], v = (b.b[a] - o[a]) / d[a]; if (u > v) { const q = u; u = v; v = q; }
                if (u > t0) t0 = u; if (v < t1) t1 = v; if (t0 > t1) { ok = false; break; }
            }
            if (ok) return true;
        }
    }
    return false;
}
const AO = []; for (let i = 0; i < 20; i++) { const u = (i + .5) / 20, ph = i * 2.39996, s = Math.sqrt(u); AO.push([s * Math.cos(ph), s * Math.sin(ph), Math.sqrt(1 - u)]); }
const px = Buffer.alloc(AT * H * 3);
for (const f of chart.F) {
    const n = f.n, t = Math.abs(n[1]) > .5 ? [1, 0, 0] : [0, 1, 0], bt = [n[1] * t[2] - n[2] * t[1], n[2] * t[0] - n[0] * t[2], n[0] * t[1] - n[1] * t[0]], nd = n[0] * sun[0] + n[1] * sun[1] + n[2] * sun[2];
    const near = L.filter(l => Math.abs(l.p[0] - f.o[0] - f.lu / 2 * f.u[0]) < l.r + f.lu);
    for (let j = 0; j < f.nv; j++) for (let i = 0; i < f.nu; i++) {
        const a = Math.min(.98, Math.max(.02, i / (f.nu - 1))) * f.lu, b = Math.min(.98, Math.max(.02, j / (f.nv - 1))) * f.lv;
        const o = [0, 1, 2].map(k => f.o[k] + f.u[k] * a + f.v[k] * b + n[k] * .25), c = [0, 0, 0];
        if (nd > 0 && !hit(...o, ...sun, 420)) { c[0] += 2.5 * nd; c[1] += 1.18 * nd; c[2] += .48 * nd; }
        let k = 0; for (const q of AO) if (hit(...o, ...[0, 1, 2].map(m => t[m] * q[0] + bt[m] * q[1] + n[m] * q[2]), 26)) k++;
        const ao = 1 - k / AO.length, up = .5 + .5 * n[1]; c[0] += ao * (.17 + .15 * up); c[1] += ao * (.13 + .15 * up); c[2] += ao * (.20 + .20 * up);
        for (const l of near) { const d = [0, 1, 2].map(m => l.p[m] - o[m]), q = Math.hypot(...d); if (q > l.r) continue; const u = d.map(v => v / q), kk = u[0] * n[0] + u[1] * n[1] + u[2] * n[2]; if (kk <= 0 || hit(...o, ...u, q - .5)) continue; const g = (1 - q / l.r) ** 2 * (.35 + .65 * kk); for (let m = 0; m < 3; m++) c[m] += l.c[m] * g; }
        const w = ((f.y + j) * AT + f.x + i) * 3; for (let m = 0; m < 3; m++) px[w + m] = Math.round(Math.sqrt(Math.min(1, c[m] / 4)) * 63) * 4;
    }
}
// a small PNG writer, so there is nothing to install
const crcT = Array.from({ length: 256 }, (_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
const crc = b => { let c = ~0 >>> 0; for (const v of b) c = crcT[(c ^ v) & 255] ^ (c >>> 8); return ~c >>> 0; };
const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), l = Buffer.alloc(4), e = Buffer.alloc(4); l.writeUInt32BE(d.length); e.writeUInt32BE(crc(b)); return Buffer.concat([l, b, e]); };
const raw = Buffer.alloc((AT * 3 + 1) * H);
for (let y = 0; y < H; y++) { const r = y * (AT * 3 + 1); raw[r] = 1; for (let x = 0; x < AT * 3; x++) raw[r + 1 + x] = px[y * AT * 3 + x] - (x > 2 ? px[y * AT * 3 + x - 3] : 0); }
const ih = Buffer.alloc(13); ih.writeUInt32BE(AT, 0); ih.writeUInt32BE(H, 4); ih[8] = 8; ih[9] = 2;
const png = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ih), chunk("IDAT", zlib.deflateSync(raw, { level: 9 })), chunk("IEND", Buffer.alloc(0))]);
fs.writeFileSync(path.join(dir, "t2-bake.js"), "// Made by scripts/takeoff2-bake.js. Do not edit.\n\"use strict\";\nconst T2_BAKE = \"data:image/png;base64," + png.toString("base64") + "\";\n");
console.log("light map " + AT + "x" + H + ", " + B.length + " boxes, " + Math.round(png.length / 1024) + " KB");
