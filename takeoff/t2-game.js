// Takeoff 2: the rules. Five systems keep the ship climbing. Tendrils grab them, the climb
// stretches the tendrils, and a stretched tendril tears the system off. No bars, no words.
"use strict";
const T2_TUNE = {
    speed: 285, boost: 520, accel: 1700, fuel: 1.5, refill: 0.55, fireGap: 0.085, bolt: 900,
    strain: [17, 11.5],         // seconds from latch to tear, first and last
    every: [12.5, 6.2],         // seconds between grabs, first and last
    tendrilHp: [70, 105], sacMult: 3, // a sac hit counts triple
    ventLost: 0.8,              // Ry, 2027-01-01: lost vents drop the ship to 80% speed
    krillEvery: [10, 6], crabEvery: [17, 10]
};
const t2Keys = {}, t2Mouse = { x: 0, y: 0, down: false, wx: 100, wy: 100 };
let t2Phase = "title", t2PT = 0, t2Time = 0, t2Prog = 0, t2Scroll = 0, t2Speed = 1, t2Shake = 0, t2Kills = 0, t2Saved = 0;
let t2NextG = 4, t2NextK = 14, t2NextC = 24, t2Roll = 0, t2RollV = 0;
const t2P = { x: 225, y: -90, vx: 0, vy: 0, a: 0, hp: 3, t: 0, hurt: 0, fuel: 1, cool: 0, dead: 0, boost: false };
const t2S = T2_SYS.map(function (s, i) { return { i: i, id: s.id, x: s.x, hp: 100, alive: true, grip: null, gnaw: 0, hit: 0, cool: 0, aim: 0.6, strain: 0 }; });
const t2Ten = [], t2Krill = [], t2Crab = [];
function t2Hurdle() { return t2Cl(t2Prog, 0, 1); }

function t2Reset() {
    Object.assign(t2P, { x: 225, y: -90, vx: 0, vy: 160, a: 0.8, hp: 3, t: 0, hurt: 0, fuel: 1, cool: 0, dead: 0 });
    for (const s of t2S) { Object.assign(s, { hp: 100, alive: true, grip: null, gnaw: 0, hit: 0, cool: 0, strain: 0 }); t2RestoreSys(s); }
    while (t2Ten.length) t2DropTen(0); while (t2Krill.length) t2DropKrill(0); while (t2Crab.length) t2DropCrab(0);
    t2Bolts.length = t2Bits.length = 0; t2Prog = 0; t2Kills = 0; t2Saved = 0; t2Roll = t2RollV = 0; t2NextG = 4.5; t2NextK = 15; t2NextC = 26;
    t2SetPhase("intro");
}
function t2SetPhase(p) { t2Phase = p; t2PT = 0; }
function t2Alive() { return t2S.filter(function (s) { return s.alive; }); }
function t2Has(id) { return t2S.find(function (s) { return s.id === id; }).alive; }

// ---- tendrils ----
const t2TenPool = [];
function t2Grab(s) {
    const k = t2Hurdle(), v = t2TenPool.pop() || t2NewTendrilMesh(t2Ship);
    v.m.visible = v.sac.visible = v.glow.visible = true; v.m.material.uniforms.uHot.value = 0;
    const hp = t2Lerp(T2_TUNE.tendrilHp[0], T2_TUNE.tendrilHp[1], k);
    const t = Object.assign(v, { s: s, st: "reach", t: 0, strain: 0, hp: hp, max: hp, len: t2Lerp(T2_TUNE.strain[0], T2_TUNE.strain[1], k), hot: 0, sx: 0, sy: 400, ph: Math.random() * 6, hx: 0, hy: 0 });
    s.grip = t; t2Ten.push(t);
}
function t2DropTen(i) { const t = t2Ten[i]; t.m.visible = t.sac.visible = t.glow.visible = false; if (t.s.grip === t) t.s.grip = null; t2TenPool.push(t); t2Ten.splice(i, 1); }
// The shape is the clock: straight down when it lands, dragged out behind the climbing ship, thin and straight when about to tear.
function t2Shape(t) {
    const s = t.s, N = T2_TN, top = 46, st = t.strain, off = st * 470, rise = 620, reach = t.st === "reach" ? 1 - t2Smooth(t.t / 1.5) : 0;
    const up = t.st === "snap" ? t2Smooth(t.t / 0.9) * 700 : reach * 560, tx = t.st === "tear" ? t.hx : 0, ty = t.st === "tear" ? t.hy : 0;
    const shiver = st > 0.65 ? (st - 0.65) * 9 : 0, limp = (1 - st) * 20 + (t.st === "snap" ? 70 * t2Smooth(t.t / 0.5) : 0);
    for (let i = 0; i <= N; i++) {
        const p = t.pts[i];
        if (i < T2_COIL) {
            const u = i / T2_COIL, a = u * 11.5 + 1.2 + t.ph, hold = reach > 0 || t.st === "snap" ? t2Smooth(1 - reach * 3) * (t.st === "snap" ? 0 : 1) : 1, rr = t2Lerp(6 + 10 * Math.abs(Math.sin(u * 5)), 20 + 2 * Math.sin(a * 2), hold);
            p.set(s.x + Math.cos(a) * rr * (1 - 0.2 * st) + tx, 8 + u * (top - 8) + up + ty + (1 - hold) * u * 26, T2.plane + Math.sin(a) * rr);
            t.rad[i] = t2Lerp(1.5, 5.6, u);
        } else {
            const u = (i - T2_COIL) / (N - T2_COIL), e = Math.pow(u, t2Lerp(1.75, 1.02, st)), w = Math.sin(u * 3.14159);
            const a0 = 12.7 + t.ph, bl = Math.max(0, 1 - u * 7);
            p.set(s.x - off * e + tx + Math.sin(u * 8 + t2Time * 1.4 + t.ph) * limp * w + Math.cos(a0) * 20 * bl + t2Rand(-shiver, shiver) * w, top + u * rise + up + ty, T2.plane + Math.sin(a0) * 20 * bl - 46 * u);
            t.rad[i] = t2Lerp(6, 25, u) * (1 - 0.48 * st * Math.pow(w, 0.6)) + (Math.abs(u - 0.2) < 0.08 ? 4 : 0);
        }
    }
    const q = t.pts[T2_COIL + Math.round((N - T2_COIL) * 0.2)]; t.sx = q.x; t.sy = q.y;
    t.sac.position.set(q.x - 2, q.y, q.z + 12); const pulse = 1 + 0.07 * Math.sin(t2Time * (5 + st * 14)) + t.hot * 0.5; t.sac.scale.set(pulse * (1 - 0.15 * st), pulse * (1 + 0.25 * st), pulse); t.sac.rotation.z = Math.atan2(off * 0.25, 130);
    t.glow.position.set(q.x, q.y, q.z + 30); t.glow.material.opacity = 0.35 + 0.25 * st + t.hot;
}
function t2Snap(t) {
    t.st = "snap"; t.t = 0; t.s.grip = null; t.s.strain = 0; t.sac.visible = t.glow.visible = false; t2Saved++; t2Sfx("snap"); t2Shake = Math.max(t2Shake, 5);
    t2Burst(t.sx, t.sy, 46, T2_GORE, 210, 7, 1.3, -260); t2Burst(t.sx, t.sy, 26, T2_FIRE, 260, 5, 0.6);
    for (let i = 2; i < T2_COIL; i += 2) t2Bit(t.pts[i].x, t.pts[i].y, t.pts[i].z, t2Rand(-60, 30), t2Rand(-10, 70), 9, 1.6, T2_GORE[0], -320);
    t2Burst(t.s.x, 30, 14, T2_ICE, 120, 3, 0.7); t2RollV += 0.10;
}
function t2Tear(t) {
    const s = t.s; t.st = "tear"; t.t = 0; t.hx = t.hy = 0; t.sac.visible = t.glow.visible = false; t2LoseSys(s); t2Shake = 16; t2RollV -= 0.35;
}
function t2LoseSys(s) {
    s.alive = false; s.hp = 0; s.strain = 0; t2Sfx("tear"); t2Burst(s.x, 20, 60, T2_FIRE, 260, 8, 1.0); t2Burst(s.x, 20, 40, T2_SMOKE, 120, 16, 2.0, 30); t2Burst(s.x, 10, 24, T2_SPARK, 340, 3, 0.8, -200); t2KillSys(s);
    if (!t2Alive().length && t2Phase === "play") t2SetPhase("lose");
}

// ---- creatures ----
const t2KPool = [], t2CPool = [];
function t2SpawnKrill(n) {
    const A = t2Alive(); if (!A.length) return; const s = t2Pick(A), x0 = s.x + t2Rand(-160, 160);
    for (let i = 0; i < n && t2Krill.length < 34; i++) { const v = t2KPool.pop() || t2NewKrill(t2Ship); v.g.visible = true; t2Krill.push(Object.assign(v, { s: s, x: x0 + t2Rand(-50, 50), y: 420 + i * 24 + t2Rand(0, 20), vx: 0, vy: -60, st: "fly", ph: Math.random() * 6, seat: t2Rand(-22, 22), seatY: t2Rand(10, 42), hp: 1, hot: 0 })); }
}
function t2DropKrill(i) { const k = t2Krill[i]; k.g.visible = false; t2KPool.push(k); t2Krill.splice(i, 1); }
function t2SpawnCrab() { const v = t2CPool.pop() || t2NewCrab(t2Ship); v.g.visible = true; t2Crab.push(Object.assign(v, { x: t2Cl(t2P.x + t2Rand(-320, 320), T2.minX, T2.maxX), y: 380, vx: 0, vy: -40, hp: 26, br: Math.random() * 2, puff: 1, hot: 0, a: 0, bite: 0 })); }
function t2DropCrab(i) { const c = t2Crab[i]; c.g.visible = false; t2CPool.push(c); t2Crab.splice(i, 1); }
function t2HurtPlayer(ax, ay) {
    if (t2P.hurt > 0 || t2P.dead > 0 || t2Phase !== "play") return; t2P.hp--; t2P.t = 0; t2P.hurt = 1.1; t2Shake = Math.max(t2Shake, 9); const d = Math.hypot(t2P.x - ax, t2P.y - ay) || 1; t2P.vx += (t2P.x - ax) / d * 330; t2P.vy += (t2P.y - ay) / d * 330; t2Sfx("hurt"); t2Burst(t2P.x, t2P.y, 14, T2_SPARK, 200, 3, 0.5);
    if (t2P.hp <= 0) { t2P.dead = 2.6; t2Sfx("boom"); t2Burst(t2P.x, t2P.y, 40, T2_FIRE, 240, 7, 0.9); t2Burst(t2P.x, t2P.y, 20, T2_SMOKE, 90, 12, 1.4); }
}

// ---- one step ----
function t2Update(dt) {
    t2Time += dt; t2PT += dt; t2Shake *= Math.pow(0.02, dt);
    t2RollV += (-t2Roll * 9 - t2RollV * 2.4) * dt; t2Roll += t2RollV * dt;
    const playing = t2Phase === "play";
    if (t2Phase === "intro" && t2PT > 5.2) t2SetPhase("play");
    // the climb
    const held = t2Ten.filter(function (t) { return t.st === "hold"; }).length;
    let want = t2Phase === "lose" ? 0 : t2Phase === "title" ? 0.5 : (t2Has("vent") ? 1 : T2_TUNE.ventLost) * (1 - 0.10 * held);
    if (t2Phase === "win") want = 1 + Math.min(5, t2PT * 1.6);
    t2Speed += (want - t2Speed) * Math.min(1, dt * 1.6); t2Scroll += t2Speed * 95 * dt;
    if (playing) { t2Prog += t2Speed * dt / T2.climb; if (t2Prog >= 1) { t2Prog = 1; t2SetPhase("win"); t2Sfx("win"); for (const t of t2Ten.slice()) if (t.st !== "tear") t2Snap(t); } }
    const k = t2Hurdle();
    // the director
    if (playing) {
        t2NextG -= dt; t2NextK -= dt; t2NextC -= dt;
        if (t2NextG <= 0) {
            const free = t2S.filter(function (s) { return s.alive && !s.grip; }), max = k < 0.22 ? 1 : k < 0.6 ? 2 : 3, on = t2S.filter(function (s) { return s.grip; }).length;
            if (free.length && on < max) { free.sort(function (a, b) { return Math.abs(b.x - t2P.x) - Math.abs(a.x - t2P.x); }); const first = t2Saved === 0 && k < 0.06; t2Grab(first ? t2S[3] : free[Math.floor(Math.random() * Math.min(free.length, 3))]); t2NextG = t2Lerp(T2_TUNE.every[0], T2_TUNE.every[1], k); } else t2NextG = 1.2;
        }
        if (t2NextK <= 0) { t2SpawnKrill(4 + Math.floor(k * 6)); t2NextK = t2Lerp(T2_TUNE.krillEvery[0], T2_TUNE.krillEvery[1], k); }
        if (t2NextC <= 0) { if (t2Crab.length < (k < 0.5 ? 2 : 3)) t2SpawnCrab(); t2NextC = t2Lerp(T2_TUNE.crabEvery[0], T2_TUNE.crabEvery[1], k); }
    }
    t2StepPlayer(dt); t2StepTendrils(dt); t2StepKrill(dt); t2StepCrabs(dt); t2StepSystems(dt); t2StepShots(dt);
}
function t2StepPlayer(dt) {
    const p = t2P; p.t += dt; p.hurt = Math.max(0, p.hurt - dt);
    if (p.dead > 0) { p.dead -= dt; if (p.dead <= 0) { Object.assign(p, { x: 225, y: -95, vx: 0, vy: 260, hp: 3, hurt: 2, fuel: 1 }); } return; }
    let ix = 0, iy = 0;
    if (t2Phase === "play") { ix = (t2Keys.d || t2Keys.ArrowRight ? 1 : 0) - (t2Keys.a || t2Keys.ArrowLeft ? 1 : 0); iy = (t2Keys.w || t2Keys.ArrowUp ? 1 : 0) - (t2Keys.s || t2Keys.ArrowDown ? 1 : 0); }
    else if (t2Phase === "intro") { if (t2PT < 3.2) { p.x = 225; p.y = -95; p.vx = p.vy = 0; } else { ix = 0.25; iy = 0.9; } }
    else if (t2Phase === "win") { ix = t2Cl((300 - p.x) / 90, -1, 1); iy = t2Cl((150 - p.y) / 60, -1, 1); }
    const q = Math.hypot(ix, iy) || 1; ix /= Math.max(1, q); iy /= Math.max(1, q);
    const c = Math.cos(T2.tilt), s = Math.sin(T2.tilt), lx = ix * c + iy * s, ly = -ix * s + iy * c;     // keys follow the screen, not the tilted ship
    p.boost = !!t2Keys[" "] && p.fuel > 0.02 && (ix || iy) && t2Phase === "play"; p.fuel = t2Cl(p.fuel + (p.boost ? -dt / T2_TUNE.fuel : dt * T2_TUNE.refill), 0, 1);
    const top = p.boost ? T2_TUNE.boost : T2_TUNE.speed, ac = T2_TUNE.accel * (p.boost ? 1.6 : 1);
    const wx = lx * top, wy = ly * top, dx = wx - p.vx, dy = wy - p.vy, d = Math.hypot(dx, dy), m = Math.min(d, ac * dt); if (d > 0) { p.vx += dx / d * m; p.vy += dy / d * m; }
    p.x = t2Cl(p.x + p.vx * dt, T2.minX, T2.maxX); p.y = t2Cl(p.y + p.vy * dt, T2.minY, T2.maxY);
    const aim = t2Phase === "play" ? Math.atan2(t2Mouse.wy - p.y, t2Mouse.wx - p.x) : 0.35; let da = aim - p.a; while (da > Math.PI) da -= 6.28319; while (da < -Math.PI) da += 6.28319; p.a += da * Math.min(1, dt * 18);
    p.cool -= dt; if (t2Mouse.down && t2Phase === "play" && p.cool <= 0) { p.cool = T2_TUNE.fireGap; const o = (p.side = -(p.side || 1)) * 5; t2Bolt(p.x + Math.cos(p.a) * 20 - Math.sin(p.a) * o, p.y + Math.sin(p.a) * 20 + Math.cos(p.a) * o, p.a + t2Rand(-0.015, 0.015), T2_TUNE.bolt, "me", 1, 0xfff0a0, 0.6); t2Sfx("shot"); }
    if (p.hp < 3 && p.t > 6) { p.hp++; p.t = 3; }
    if (p.hp < 3 && Math.random() < dt * (p.hp === 1 ? 26 : 10)) t2Bit(p.x, p.y, T2.plane, t2Rand(-60, -20), t2Rand(0, 40), 8, 0.9, t2Pick(T2_SMOKE));
    if (p.boost) t2Bit(p.x - p.vx * 0.04, p.y - p.vy * 0.04, T2.plane - 4, t2Rand(-20, 20), t2Rand(-20, 20), 5, 0.3, t2Pick(T2_ICE));
}
function t2StepTendrils(dt) {
    for (let i = t2Ten.length - 1; i >= 0; i--) {
        const t = t2Ten[i]; t.t += dt; t.hot = Math.max(0, t.hot - dt * 4);
        if (t.st === "reach") { if (t.t > 1.5) { t.st = "hold"; t.t = 0; t2Sfx("latch"); t2Shake = Math.max(t2Shake, 7); t2RollV -= 0.12; t2Burst(t.s.x, 14, 20, T2_SPARK, 200, 3, 0.6, -200); } }
        else if (t.st === "hold") {
            t.strain = t2Cl(t.strain + dt / t.len, 0, 1); t.s.strain = t.strain;
            if (Math.random() < dt * (3 + t.strain * 30)) t2Bit(t.s.x + t2Rand(-18, 18), t2Rand(0, 10), T2.plane + 18, t2Rand(-90, 90), t2Rand(40, 160), 2.6, 0.6, t2Pick(T2_SPARK), -300);
            if (t.hp <= 0) t2Snap(t); else if (t.strain >= 1) { t2Tear(t); }
        }
        else if (t.st === "tear") { const e = t.t; t.hx = -260 * e * e - 90 * e; t.hy = 300 * e * e + 110 * e; if (Math.random() < dt * 40) t2Bit(t.s.x + t.hx, 20 + t.hy, T2.plane, t2Rand(-40, 40), t2Rand(-60, 20), 7, 0.8, t2Pick(Math.random() < 0.5 ? T2_FIRE : T2_SMOKE), -80); if (e > 1.5) { t2HideSys(t.s); t2DropTen(i); continue; } }
        else if (t.t > 1) { t2DropTen(i); continue; }
    }
}
function t2StepKrill(dt) {
    for (const s of t2S) s.gnaw = 0;
    for (let i = t2Krill.length - 1; i >= 0; i--) {
        const k = t2Krill[i]; k.hot = Math.max(0, k.hot - dt * 5);
        if (k.hp <= 0 || t2Phase === "win") { t2Burst(k.x, k.y, 12, [[0.9, 0.12, 0.5], [0.45, 0.02, 0.25]], 130, 4.5, 0.6, -120); t2Sfx("pop"); t2Kills++; t2DropKrill(i); continue; }
        if (!k.s.alive) { const A = t2Alive(); k.st = "fly"; if (A.length && t2Phase === "play") k.s = t2Pick(A); else { k.y += 160 * dt; if (k.y > 520) { t2DropKrill(i); } continue; } }
        const gx = k.s.x + k.seat, gy = k.seatY;
        if (k.st === "fly") {
            const dx = gx - k.x, dy = gy - k.y, d = Math.hypot(dx, dy) || 1, beat = 0.55 + 0.75 * Math.pow(Math.max(0, Math.sin(t2Time * 5 + k.ph)), 2);
            k.vx += (dx / d * 190 * beat + Math.sin(t2Time * 2.3 + k.ph) * 70 - k.vx) * dt * 2.6; k.vy += (dy / d * 175 * beat - k.vy) * dt * 2.6; k.x += k.vx * dt; k.y += k.vy * dt; if (d < 12) k.st = "gnaw";
            if (Math.hypot(k.x - t2P.x, k.y - t2P.y) < 19 && t2P.dead <= 0) { t2HurtPlayer(k.x, k.y); k.hp = 0; }
        } else { k.x = gx + Math.sin(t2Time * 30 + k.ph) * 1.2; k.y = gy; k.s.gnaw++; if (Math.random() < dt * 4) { t2Bit(k.x, k.y, T2.plane + 14, t2Rand(-60, 60), t2Rand(20, 100), 2.2, 0.5, t2Pick(T2_SPARK), -250); t2Sfx("gnaw"); } }
    }
}
function t2StepCrabs(dt) {
    for (let i = t2Crab.length - 1; i >= 0; i--) {
        const c = t2Crab[i]; c.br += dt; c.hot = Math.max(0, c.hot - dt * 5); c.bite = Math.max(0, c.bite - dt);
        if (c.hp <= 0 || t2Phase === "win" || t2Phase === "lose") { t2Burst(c.x, c.y, 44, T2_GORE, 190, 8, 1.2, -200); t2Burst(c.x, c.y, 12, [[0.78, 0.62, 0.44]], 150, 6, 1.2, -260); t2Sfx("pop"); t2Shake = Math.max(t2Shake, 4); t2Kills++; t2DropCrab(i); continue; }
        // The breath: three seconds swollen (shots bounce), then it empties, glows, and lunges.
        const ph = c.br % 5.4, full = ph < 3.0 ? t2Smooth(ph / 0.9) : 1 - t2Smooth((ph - 3.0) / 0.45); c.puff = full;
        const dx = t2P.x - c.x, dy = t2P.y - c.y, d = Math.hypot(dx, dy) || 1, chase = t2P.dead > 0 ? 0 : 1, sp = full > 0.5 ? 46 : 265, tr = full > 0.5 ? 1.2 : 1.5;
        c.vx += (dx / d * sp * chase - c.vx) * dt * tr; c.vy += (dy / d * sp * chase + (chase ? 0 : 60) - c.vy) * dt * tr; c.x += c.vx * dt; c.y = Math.max(-140, c.y + c.vy * dt);
        if (d < 34 && c.bite <= 0 && chase) { c.bite = 1.2; t2HurtPlayer(c.x, c.y); c.vx -= dx / d * 200; c.vy -= dy / d * 200; }
    }
}
function t2Nearest(x, y, r, list, ok) { let b = null, bd = r; for (const o of list) { const d = Math.hypot(o.x - x, o.y - y); if (d < bd && (!ok || ok(o))) { bd = d; b = o; } } return b; }
function t2StepSystems(dt) {
    const sh = t2Has("shield");
    for (const s of t2S) {
        s.hit = Math.max(0, s.hit - dt * 2); s.cool -= dt; if (!s.alive) { if (Math.random() < dt * 14) t2Bit(s.x + t2Rand(-14, 14), 6, T2.plane - 8, t2Rand(-90, -40), t2Rand(20, 70), 12, 1.6, t2Pick(Math.random() < 0.25 ? T2_FIRE : T2_SMOKE), 20); continue; }
        if (s.gnaw) { s.hp -= dt * s.gnaw * (sh ? 1.1 : 2.4); if (sh && s.hit < 0.2) s.hit = 1; if (s.hp <= 0) { if (s.grip) { t2Snap(s.grip); t2Saved--; } t2LoseSys(s); t2HideSys(s); continue; } } else s.hp = Math.min(100, s.hp + dt * 4);
        if (s.hp < 60 && Math.random() < dt * 10) t2Bit(s.x, 30, T2.plane, t2Rand(-60, -20), t2Rand(20, 60), 9, 1.1, t2Pick(T2_SMOKE), 20);
        if (t2Phase !== "play" || s.strain > 0.85) continue;
        // The guns earn their keep: the blaster works on crabs and tendrils, the phalanx shreds airkrill.
        let g = null;
        if (s.id === "blaster") { const c = t2Nearest(s.x, 23, 420, t2Crab, function (o) { return o.puff < 0.4; }); if (c) g = { x: c.x, y: c.y }; else for (const t of t2Ten) if (t.st === "hold" && t.s !== s && Math.abs(t.sx - s.x) < 560) { g = { x: t.sx, y: t.sy }; break; } }
        else if (s.id === "phalanx") { const q = t2Nearest(s.x, 24, 460, t2Krill); if (q) g = { x: q.x + q.vx * 0.15, y: q.y + q.vy * 0.15 }; }
        if (!g) { s.aim += (0.5 - s.aim) * dt; continue; }
        const hy = 24, a = Math.atan2(g.y - hy, g.x - s.x); let da = a - s.aim; while (da > Math.PI) da -= 6.28319; while (da < -Math.PI) da += 6.28319; s.aim += t2Cl(da, -4 * dt, 4 * dt);
        if (Math.abs(da) < 0.15 && s.cool <= 0) { const ph = s.id === "phalanx"; s.cool = ph ? 0.09 : 0.42; t2Bolt(s.x + Math.cos(s.aim) * 30, hy + Math.sin(s.aim) * 30, s.aim + t2Rand(-0.05, 0.05), ph ? 820 : 640, ph ? "phx" : "gun", ph ? 0.5 : 1.5, 0x8ff0ff, 0.8); t2Sfx(ph ? "phx" : "turret"); }
    }
}
function t2StepShots(dt) {
    for (let i = t2Bolts.length - 1; i >= 0; i--) {
        const b = t2Bolts[i]; b.t += dt; let gone = b.t > b.life; const n = 2;
        for (let j = 0; j < n && !gone; j++) {
            b.x += b.vx * dt / n; b.y += b.vy * dt / n;
            for (const k of t2Krill) if (Math.hypot(k.x - b.x, k.y - b.y) < 14) { k.hp -= b.dmg; gone = true; break; }
            if (gone) break;
            for (const c of t2Crab) if (Math.hypot(c.x - b.x, c.y - b.y) < (c.puff > 0.5 ? 25 : 19)) {
                if (c.puff > 0.5) { const a = Math.atan2(b.y - c.y, b.x - c.x) + t2Rand(-0.5, 0.5); b.vx = Math.cos(a) * 420; b.vy = Math.sin(a) * 420; b.a = a; b.t = b.life - 0.18; b.x += b.vx * 0.03; b.y += b.vy * 0.03; b.col = 0xb0a8a0; t2Sfx("ping"); } else { c.hp -= b.dmg * 2; c.hot = 1; gone = true; t2Sfx("hit"); t2Burst(b.x, b.y, 3, T2_GORE, 90, 4, 0.5, -100); }
                break;
            }
            if (gone) break;
            for (const t of t2Ten) { if (t.st !== "hold") continue;
                if (Math.hypot(t.sx - b.x, t.sy - b.y) < 21) { t.hp -= b.dmg * T2_TUNE.sacMult; t.hot = Math.min(0.5, t.hot + 0.25); gone = true; t2Sfx("hit"); t2Burst(b.x, b.y, 3, T2_FIRE, 120, 4, 0.4); break; }
                for (let q = T2_COIL; q <= T2_TN; q++) if (Math.hypot(t.pts[q].x - b.x, t.pts[q].y - b.y) < t.rad[q] + 2) { t.hp -= b.dmg; gone = true; t2Sfx("hit"); t2Burst(b.x, b.y, 2, T2_GORE, 80, 4, 0.4, -100); break; }
                if (gone) break; }
        }
        if (gone) t2Bolts.splice(i, 1);
    }
    for (let i = t2Bits.length - 1; i >= 0; i--) { const b = t2Bits[i]; b.t += dt; if (b.t >= b.life) { t2Bits.splice(i, 1); continue; } b.vy += b.g * dt; b.vx *= 1 - 1.2 * dt; b.x += (b.vx - 22 * t2Speed) * dt; b.y += b.vy * dt; b.z += b.vz * dt; }
}
