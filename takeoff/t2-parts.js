// Takeoff 2: things that are ours. Your fighter, the five systems, bolts and debris.
// Colour rule: blue light means ours and working.
"use strict";
const T2_BLUE = 0x6fe6ff;
function t2BuildFighter(ship) {
    const W = [0.80, 0.80, 0.78], O = [0.95, 0.26, 0.06], D = [0.20, 0.21, 0.25], g = new T.Group(), b = [];
    const body = new T.CylinderGeometry(1.1, 3.4, 17, 6); body.rotateZ(-Math.PI / 2); body.translate(3, 0, 0); b.push([body, W]);
    b.push(t2Box(-5, 0, 0, 7, 5, 6, W)); b.push(t2Cyl(13, -0.4, 0, 0.5, 1.2, 5, 5, D, -Math.PI / 2)); b.push(t2Box(-1, 3, 0, 9, 1.6, 2.2, O, 0.1));
    for (const s of [-1, 1]) {
        b.push(t2Box(-4, 0.2, s * 7, 7, 1.1, 9, W, 0, 0, s * 0.35)); b.push(t2Box(-6, 0.3, s * 9.5, 5, 1.3, 3, O)); b.push(t2Box(2, 0, s * 11.5, 15, 1.3, 1.3, D));
        b.push(t2Cyl(-8, 1.9 * s, 1.6, 2, 1.5, 7, 7, D, -Math.PI / 2)); b.push(t2Cyl(-8, 1.9 * s, -3, 2, 1.5, 7, 7, D, -Math.PI / 2));
    }
    b.push(t2Box(-8, 5.4, 0, 5, 7, 1, O, 0.5));
    const mat = t2Lit(); g.add(new T.Mesh(t2Merge(b), mat));
    const can = new T.Mesh(new T.IcosahedronGeometry(2.1, 1), t2Flat(0x3fb8d8)); can.scale.set(2, 0.9, 0.9); can.position.set(4, 2, 0); g.add(can);
    const fl = new T.Mesh(new T.ConeGeometry(2.2, 14, 6), t2Flat(0xc8f8ff)); fl.geometry.rotateZ(Math.PI / 2); fl.geometry.translate(-7, 0, 0); fl.position.set(-11, 0, 0); g.add(fl);
    const glow = t2Glow(T2_BLUE, 40, 0.6); glow.position.set(-15, 0, 2); g.add(glow);
    g.scale.setScalar(1.25); ship.add(g);
    return { g: g, mat: mat, flame: fl, glow: glow };
}

function t2BuildSystem(ship, id, x) {
    const S = [0.56, 0.60, 0.68], P = [0.80, 0.83, 0.88], D = [0.20, 0.22, 0.27], O = [0.85, 0.42, 0.10], g = new T.Group(), b = [], lit = [], out = { g: g, lamps: [] };
    const mat = t2Lit(), add = function (parts, mt) { const m = new T.Mesh(t2Merge(parts), mt || mat); g.add(m); return m; };
    b.push(t2Cyl(0, 2, 0, 21, 18, 4, 10, D)); b.push(t2Cyl(0, 5, 0, 16, 15, 3, 10, S));
    if (id === "vent") {
        for (const k of [-1, 0, 1]) { const h = k ? 26 : 34; b.push(t2Box(k * 11, 6 + h / 2, k ? 0 : -3, 9, h, 12, k ? S : P)); b.push(t2Box(k * 11, 7 + h, k ? 0 : -3, 11, 3, 14, D)); b.push(t2Box(k * 11, 12, k ? 6 : 3, 9.6, 2, 1, O)); for (let j = 0; j < (k ? 3 : 4); j++) lit.push(t2Box(k * 11, 17 + j * 5, (k ? 6.2 : 3.2), 6.4, 1.9, 0.6, [1, 1, 1])); }
    } else if (id === "blaster") {
        b.push(t2Cyl(0, 11, 0, 11, 8, 10, 8, S)); const h = new T.Group(); h.position.set(0, 23, 0);
        h.add(new T.Mesh(t2Merge([[new T.IcosahedronGeometry(10, 1), P], t2Box(-6, 2, 0, 12, 9, 13, O), t2Box(16, 0, 5, 26, 3.4, 3.4, D), t2Box(16, 0, -5, 26, 3.4, 3.4, D), t2Box(27, 0, 5, 5, 5, 5, S), t2Box(27, 0, -5, 5, 5, 5, S)]), mat)); g.add(h); out.head = h; out.muzzle = 31; out.hy = 23;
        for (const s of [-1, 1]) lit.push(t2Box(s * 9, 11, 8, 3, 3, 1, [1, 1, 1]));
    } else if (id === "dish") {
        b.push(t2Box(0, 18, 0, 5, 24, 5, S)); for (const s of [-1, 1]) b.push(t2Box(s * 7, 14, 0, 2, 20, 2, D, s * 0.4)); const h = new T.Group(); h.position.set(0, 36, 0);
        const d = new T.SphereGeometry(17, 10, 4, 0, Math.PI * 2, 0, 0.95); d.scale(1, 0.55, 1); d.translate(0, -12, 0); d.rotateZ(-2.2); h.add(new T.Mesh(t2Merge([[d, P], t2Box(5, 4, 0, 14, 1.2, 1.2, D, 0.65), t2Box(-3, -2, 0, 6, 6, 6, O)]), mat));
        const tip = new T.Mesh(new T.IcosahedronGeometry(2.4, 0), t2Flat(T2_BLUE)); tip.position.set(12, 9, 0); h.add(tip); out.lamps.push(tip); g.add(h); out.spin = h; lit.push(t2Box(0, 10, 3, 2, 8, 1, [1, 1, 1]));
    } else if (id === "shield") {
        for (const s of [-1, 1]) { b.push(t2Box(s * 11, 18, 0, 5, 26, 7, S, s * 0.18)); b.push(t2Box(s * 9.5, 33, 0, 7, 6, 8, O, s * 0.4)); } const tor = new T.TorusGeometry(12, 1.6, 5, 12); tor.translate(0, 27, 0); b.push([tor, P]);
        const orb = new T.Mesh(new T.IcosahedronGeometry(7, 1), t2Flat(T2_BLUE)); orb.position.y = 27; g.add(orb); out.lamps.push(orb); out.orb = orb;
    } else {
        b.push(t2Box(0, 11, 0, 20, 10, 16, S)); const h = new T.Group(); h.position.set(0, 24, 0); const dome = new T.SphereGeometry(7.5, 8, 5, 0, Math.PI * 2, 0, Math.PI / 2); dome.translate(-3, 17, 0);
        h.add(new T.Mesh(t2Merge([t2Cyl(-3, 7, 0, 7.5, 7.5, 20, 8, P), [dome, P], t2Box(-3, 0, 0, 19, 7, 15, D), t2Cyl(-3, 11, 0, 7.8, 7.8, 3, 8, O)]), mat));
        const bar = new T.Mesh(t2Merge([t2Cyl(12, 0, 2, 1.1, 1.1, 24, 5, D, -Math.PI / 2), t2Cyl(12, 0, -2, 1.1, 1.1, 24, 5, D, -Math.PI / 2), t2Cyl(12, 2, 0, 1.1, 1.1, 24, 5, D, -Math.PI / 2), t2Cyl(12, -2, 0, 1.1, 1.1, 24, 5, D, -Math.PI / 2), t2Cyl(21, 0, 0, 3.6, 3.6, 2, 8, S, -Math.PI / 2)]), mat); h.add(bar); g.add(h); out.head = bar; out.turn = h; out.hy = 24; out.muzzle = 25; lit.push(t2Box(-7, 11, 8.4, 4, 3, 1, [1, 1, 1])); lit.push(t2Box(7, 11, 8.4, 4, 3, 1, [1, 1, 1]));
    }
    for (let i = 0; i < 8; i++) { const a = i / 8 * 6.283; lit.push(t2Box(Math.cos(a) * 19, 4.6, Math.sin(a) * 19, 3, 1.4, 3, [1, 1, 1])); }
    add(b); const lm = add(lit, t2Flat(T2_BLUE)); out.lamps.push(lm); out.mat = mat;
    const glow = t2Glow(0x40c8ff, 80, 0.28); glow.position.set(0, 16, 20); g.add(glow); out.glow = glow;
    g.position.set(x, 0, T2.plane); ship.add(g);
    return out;
}

// ---- bolts and chunks: two instanced batches ----
const t2Bolts = [], t2Bits = [];
const T2_MB = 160, T2_MC = 700;
let t2BoltMesh, t2BitMesh; const t2M4 = new T.Matrix4(), t2Q = new T.Quaternion(), t2E = new T.Euler(), t2Sc = new T.Vector3(), t2Po = new T.Vector3(), t2Co = new T.Color();
function t2BuildShots(ship) {
    const g = new T.BoxGeometry(1, 1, 1); t2BoltMesh = new T.InstancedMesh(g, t2Flat(0xffffff), T2_MB); t2BitMesh = new T.InstancedMesh(g, t2Flat(0xffffff), T2_MC);
    t2BoltMesh.setColorAt(0, t2Co); t2BitMesh.setColorAt(0, t2Co); t2BoltMesh.frustumCulled = t2BitMesh.frustumCulled = false; ship.add(t2BoltMesh, t2BitMesh);
}
function t2Bolt(x, y, a, sp, own, dmg, hex, life) { if (t2Bolts.length < T2_MB) t2Bolts.push({ x: x, y: y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, a: a, own: own, dmg: dmg, col: hex, t: 0, life: life || 0.9 }); }
function t2Bit(x, y, z, vx, vy, s, life, col, grav) { if (t2Bits.length >= T2_MC) t2Bits.shift(); t2Bits.push({ x: x, y: y, z: z, vx: vx, vy: vy, vz: t2Rand(-20, 50), s: s, t: 0, life: life, col: col, g: grav || 0, r: Math.random() * 6 }); }
const T2_FIRE = [[1.6, 1.2, 0.5], [1.5, 0.55, 0.12], [1.1, 0.22, 0.05]], T2_GORE = [[0.55, 0.05, 0.06], [0.32, 0.02, 0.04], [0.8, 0.2, 0.16]], T2_SMOKE = [[0.07, 0.05, 0.06], [0.12, 0.08, 0.09]], T2_SPARK = [[1.5, 1.3, 0.8], [1.4, 0.8, 0.3]], T2_ICE = [[0.5, 1.4, 1.6], [0.9, 1.5, 1.6]];
function t2Burst(x, y, n, cols, sp, size, life, grav) { for (let i = 0; i < n; i++) { const a = Math.random() * 6.283, v = sp * (0.2 + Math.random()); t2Bit(x, y, T2.plane + t2Rand(-6, 14), Math.cos(a) * v, Math.sin(a) * v, size * t2Rand(0.5, 1.4), life * t2Rand(0.5, 1.3), t2Pick(cols), grav === undefined ? 0 : grav); } }
function t2DrawShots() {
    t2BoltMesh.count = t2Bolts.length;
    t2Bolts.forEach(function (b, i) { t2M4.compose(t2Po.set(b.x, b.y, T2.plane + 2), t2Q.setFromEuler(t2E.set(0, 0, b.a)), t2Sc.set(b.own === "phx" ? 9 : 15, 1.8, 1.8)); t2BoltMesh.setMatrixAt(i, t2M4); t2BoltMesh.setColorAt(i, t2Co.setHex(b.col)); });
    t2BitMesh.count = t2Bits.length;
    t2Bits.forEach(function (b, i) { const k = b.s * (1 - b.t / b.life); t2M4.compose(t2Po.set(b.x, b.y, b.z), t2Q.setFromEuler(t2E.set(b.r, b.r + b.t * 3, b.t * 4)), t2Sc.set(k, k, k)); t2BitMesh.setMatrixAt(i, t2M4); t2BitMesh.setColorAt(i, t2Co.setRGB(b.col[0], b.col[1], b.col[2])); });
    for (const m of [t2BoltMesh, t2BitMesh]) { m.instanceMatrix.needsUpdate = true; m.instanceColor.needsUpdate = true; }
}
