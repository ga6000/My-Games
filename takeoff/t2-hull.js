// Takeoff 2: the mothership. A seeded pile of boxes, one light map baked ahead of time.
// Change any shape here and the bake no longer fits: run `node scripts/takeoff2-bake.js`.
"use strict";
const T2_SYS = [                                 // tail to nose
    { id: "vent", x: -700 }, { id: "blaster", x: -330 }, { id: "dish", x: 50 }, { id: "shield", x: 430 }, { id: "phalanx", x: 800 }
];
const T2_BAY = { x0: 160, x1: 290, y0: -150, y1: -34 };   // the lattice bay you launch from
const t2HB = [];
const T2_AT = 2048;
(function () {
    const box = function (x0, x1, y0, y1, z0, z1, c) { t2HB.push({ a: [x0, y0, z0], b: [x1, y1, z1], c: c }); };
    const STEEL = [0.52, 0.57, 0.66], DARK = [0.26, 0.28, 0.34], RUST = [0.60, 0.42, 0.34], PALE = [0.74, 0.78, 0.84];
    const tone = function () { const r = t2R(), c = r < 0.62 ? STEEL : r < 0.78 ? DARK : r < 0.83 ? RUST : PALE, k = t2RR(0.88, 1.08); return c.map(function (v) { return v * k; }); };
    const X0 = -1000, X1 = 1160, B = T2_BAY;
    box(X0, B.x0, -420, 0, -150, 0, STEEL); box(B.x1, X1, -420, 0, -150, 0, STEEL);
    box(B.x0, B.x1, -420, B.y0, -150, 0, STEEL); box(B.x0, B.x1, B.y1, 0, -150, 0, STEEL); box(B.x0, B.x1, B.y0, B.y1, -150, -60, DARK);
    for (let i = 0; i < 5; i++) box(B.x0 + 8 + i * 26, B.x0 + 12 + i * 26, B.y0, B.y1, -58, -52, RUST);
    for (let i = 0; i < 4; i++) box(B.x0, B.x1, B.y0 + 14 + i * 28, B.y0 + 17 + i * 28, -46, -42, DARK);
    const inBay = function (x0, x1, y0, y1) { return x1 > B.x0 - 3 && x0 < B.x1 + 3 && y1 > B.y0 - 3 && y0 < B.y1 + 3; };
    const plate = function (x0, x1, y0, y1, d) {
        const w = x1 - x0, h = y1 - y0, bay = inBay(x0, x1, y0, y1);
        if (bay && w < 14 && h < 14) return;
        if (w > 9 && h > 7 && (d < 2 || w > 70 || h > 46 || bay || t2R() < 0.38)) {
            if (w > h * 1.5) { const m = x0 + w * t2RR(0.3, 0.7); plate(x0, m, y0, y1, d + 1); plate(m, x1, y0, y1, d + 1); }
            else { const m = y0 + h * t2RR(0.3, 0.7); plate(x0, x1, y0, m, d + 1); plate(x0, x1, m, y1, d + 1); }
            return;
        }
        if (t2R() < 0.12) return;
        box(x0 + 0.5, x1 - 0.5, y0 + 0.5, y1 - 0.5, -0.1, t2RR(0.8, 5.5), tone());
    };
    for (let x = X0; x < X1; x += 120) { plate(x, x + 120, -30, -5, 0); plate(x, x + 120, -240, -62, 0); }
    box(X0, X1, -34, -30, 0, 9, DARK); box(X0, X1, -62, -58, 0, 9, DARK);
    for (let x = X0; x < X1; x += 24) if (!inBay(x, x + 12, -58, -34)) box(x, x + t2RR(4, 12), -57, -35, 0, t2RR(2, 6), tone());
    for (const y of [-42, -50]) { box(X0, B.x0, y, y + 2.4, 3, 6, RUST); box(B.x1, X1, y, y + 2.4, 3, 6, RUST); }
    box(X0, X1, -4, 1.5, -6, 7, PALE);
    for (let x = X0 + 40; x < X1; x += 190) if (!inBay(x, x + 12, -200, -10)) { box(x, x + 11, -420, 2, 0, 13, DARK); box(x + 2, x + 9, -400, 3, 13, 15, RUST); }
    // the deck and what stands on it
    box(X0, X1, 0, 16, -150, -58, STEEL);
    for (let x = X0; x < X1; x += 36) box(x, x + t2RR(14, 32), 16, 16 + t2RR(3, 20), -148, t2RR(-100, -64), tone());
    for (let x = X0; x < X1; x += 20) if (t2R() > 0.3) { const z = t2RR(-54, -14); box(x, x + t2RR(4, 14), 0, t2RR(1.5, 7), z, z + t2RR(4, 14), tone()); }
    const block = function (x, len, tiers, z0) {
        let y = 16, a = x, b = x + len, z = z0;
        for (const q of tiers) {
            const h = q[0]; a += q[1]; b -= q[2];
            const n = Math.max(1, Math.round((b - a) / 46));
            for (let i = 0; i < n; i++) box(a + (b - a) * i / n + 0.4, a + (b - a) * (i + 1) / n - 0.4, y, y + h, -148, z + t2RR(-2, 1), q[3].map(function (v) { return v * t2RR(0.93, 1.05); }));
            box(a - 1, b + 1, y + h - 2.2, y + h, -148, z + 3, DARK); y += h; z -= 7;
        }
    };
    block(-960, 330, [[30, 0, 0, STEEL], [22, 30, 50, STEEL], [16, 40, 60, PALE]], -66);
    block(-560, 230, [[26, 0, 0, STEEL], [18, 40, 14, STEEL], [14, 50, 20, PALE]], -66);
    block(-250, 200, [[20, 0, 0, STEEL], [12, 34, 10, STEEL]], -66);
    block(205, 420, [[30, 0, 0, STEEL], [26, 46, 60, STEEL], [24, 40, 70, STEEL], [20, 30, 60, PALE]], -62);
    block(700, 380, [[24, 0, 0, STEEL], [22, 60, 60, STEEL], [20, 60, 90, PALE]], -66);
    // the command bridge
    box(322, 352, 116, 140, -130, -90, STEEL); box(286, 388, 140, 153, -142, -82, PALE); box(286, 388, 146.5, 149.5, -82, -81, DARK); box(300, 374, 153, 159, -132, -92, STEEL);
    for (const q of [[310, 159], [362, 159], [-420, 74], [-170, 48], [-820, 84], [900, 82]]) box(q[0] - 0.9, q[0] + 0.9, q[1], q[1] + t2RR(26, 50), -118, -116, DARK);
    // a ledge under every system, out on the flight plane
    for (const s of T2_SYS) { box(s.x - 34, s.x + 34, -9, 0, -4, 46, PALE); box(s.x - 28, s.x + 28, -17, -9, 0, 34, DARK); box(s.x - 20, s.x + 20, -26, -17, 0, 20, DARK); }
    // the nose narrows, the tail carries four engine bells
    for (let i = 0; i < 12; i++) { const x = X1 + i * 42; box(x, x + 42, -400 + i * 31, -i * 1.5, -146 + i * 5, -i * 4, i % 3 === 2 ? DARK : STEEL); box(x + 4, x + 38, -34 - i, -12 - i, -i * 4, 4 - i * 4, tone()); if (i < 9) box(x + 6, x + 34, -230 + i * 20, -66 + i, -i * 4, 3 - i * 4, tone()); }
    for (let i = 0; i < 4; i++) { const y = -44 - i * 62; box(-1030, X0, y - 24, y + 24, -100, -4, DARK); box(-1062, -1030, y - 29, y + 29, -106, 2, RUST); }
})();

// ---- charts: every visible face gets its own patch of the light map ----
const t2Chart = (function () {
    const P = [], N = [], U = [], W = [], C = [], I = [], F = [];
    let ax = 0, ay = 0, ah = 0;
    const face = function (o, u, v, lu, lv, n, c) {
        const s = o[0] > 1160 ? 6 : 3, nu = Math.max(2, Math.ceil(lu / s) + 1), nv = Math.max(2, Math.ceil(lv / s) + 1);
        if (ax + nu > T2_AT) { ax = 0; ay += ah; ah = 0; }
        ah = Math.max(ah, nv);
        F.push({ o: o, u: u, v: v, lu: lu, lv: lv, n: n, x: ax, y: ay, nu: nu, nv: nv });
        const k = P.length / 3;
        for (const q of [[0, 0], [1, 0], [1, 1], [0, 1]]) {
            for (let i = 0; i < 3; i++) P.push(o[i] + u[i] * q[0] * lu + v[i] * q[1] * lv);
            N.push(n[0], n[1], n[2]);
            U.push(((u[0] ? o[0] : o[2]) + q[0] * lu) / 40, ((v[1] ? o[1] : o[2]) + q[1] * lv) / 40);
            W.push(ax + 0.5 + q[0] * (nu - 1), ay + 0.5 + q[1] * (nv - 1)); C.push(c[0], c[1], c[2]);
        }
        I.push(k, k + 1, k + 2, k, k + 2, k + 3); ax += nu;
    };
    for (const b of t2HB) {
        const a = b.a, e = b.b, yb = Math.max(a[1], -290), n = Math.ceil((e[0] - a[0]) / 120);
        if (e[1] <= yb) continue;
        for (let i = 0; i < n; i++) {
            const w = (e[0] - a[0]) / n, s = a[0] + w * i;
            face([s, yb, e[2]], [1, 0, 0], [0, 1, 0], w, e[1] - yb, [0, 0, 1], b.c);
            face([s, e[1], e[2]], [1, 0, 0], [0, 0, -1], w, e[2] - a[2], [0, 1, 0], b.c);
        }
        face([a[0], yb, a[2]], [0, 0, 1], [0, 1, 0], e[2] - a[2], e[1] - yb, [-1, 0, 0], b.c);
        face([e[0], yb, e[2]], [0, 0, -1], [0, 1, 0], e[2] - a[2], e[1] - yb, [1, 0, 0], b.c);
    }
    const h = ay + ah;
    for (let i = 0; i < W.length; i += 2) { W[i] /= T2_AT; W[i + 1] /= h; }
    return { P: P, N: N, U: U, W: W, C: C, I: I, F: F, h: h };
})();

function t2BuildHull(ship, lm) {
    const q = t2Chart, g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(q.P, 3)); g.setAttribute("normal", new T.Float32BufferAttribute(q.N, 3));
    g.setAttribute("uv", new T.Float32BufferAttribute(q.U, 2)); g.setAttribute("aLm", new T.Float32BufferAttribute(q.W, 2)); g.setAttribute("color", new T.Float32BufferAttribute(q.C, 3)); g.setIndex(q.I);
    T2_SYS.forEach(function (s, i) { t2U.uSysX.value[i] = s.x; });
    const m = t2Mat({ map: { value: t2Metal }, lm: { value: lm } },
        `attribute vec3 color; attribute vec2 aLm; varying vec2 vU,vW; varying vec3 vC,vP,vN; varying float vZ;
         void main(){ vU=uv; vW=aLm; vC=color; vP=position; vN=normal; vec4 w=modelMatrix*vec4(position,1.); vZ=w.z; gl_Position=projectionMatrix*viewMatrix*w; }`,
        T2_DYN + `uniform sampler2D map, lm; uniform float uDead[5]; uniform float uSysX[5]; varying vec2 vU,vW; varying vec3 vC,vP,vN; varying float vZ;
         void main(){ vec3 b=texture2D(lm,vW).rgb; b=b*b*4.; b*=mix(vec3(.42,.5,.8),vec3(1.),uDusk);
           float dead=0.; for(int i=0;i<5;i++) dead=max(dead,uDead[i]*smoothstep(210.,120.,abs(vP.x-uSysX[i])));
           b*=mix(vec3(1.),vec3(.40,.27,.27),dead);
           vec3 p=floor(vP/2.6+.5)*2.6; b+=dyn(p,vN);
           gl_FragColor=vec4(fogIt(texture2D(map,vU).rgb*vC*b,vZ),1.); }`);
    ship.add(new T.Mesh(g, m));
    // windows, in one batch per section, so a lost system takes its lights with it
    const sets = T2_SYS.map(function () { return []; });
    for (const b of t2HB) {
        const w = b.b[0] - b.a[0], h = b.b[1] - b.a[1];
        if ((b.b[2] < 2 && b.a[1] < 0) || w < 14 || h < 7 || b.a[1] < -210 || b.b[2] > 10) continue;
        for (let j = 0; j < Math.floor(h / 5); j++) for (let x = b.a[0] + 3; x < b.b[0] - 2; x += 3.4) if (t2R() < (b.a[1] > 0 ? 0.4 : 0.2)) {
            let k = 0; for (let i = 1; i < 5; i++) if (Math.abs(x - T2_SYS[i].x) < Math.abs(x - T2_SYS[k].x)) k = i;
            sets[k].push([x, b.a[1] + 3 + j * 5, b.b[2] + 0.2, t2R() < 0.8 ? 0 : 1]);
        }
    }
    const pg = new T.PlaneGeometry(1.3, 1.5), cA = new T.Color(0xffc46a), cB = new T.Color(0xa8ecff), M = new T.Matrix4();
    return sets.map(function (s) {
        const im = new T.InstancedMesh(pg, t2Flat(0xffffff), s.length);
        s.forEach(function (p, i) { im.setMatrixAt(i, M.makeTranslation(p[0], p[1], p[2])); im.setColorAt(i, p[3] ? cB : cA); });
        im.frustumCulled = false; ship.add(im); return im;
    });
}
