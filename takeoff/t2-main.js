// Takeoff 2: renderer, camera, picture finish, input, loop. Needs takeoff-2.html's script order.
"use strict";
const t2Abort = new AbortController();
function t2On(el, ev, fn) { el.addEventListener(ev, fn, { signal: t2Abort.signal }); }
const t2Rend = new T.WebGLRenderer({ canvas: document.getElementById("t2Game"), antialias: false, powerPreference: "high-performance" });
const t2Scene = new T.Scene(), t2Ship = new T.Group(), t2CamO = new T.PerspectiveCamera(46, 16 / 9, 4, 9000), t2Sys = {};
t2Scene.add(t2Ship);
const t2RT = new T.WebGLRenderTarget(640, 360, { type: T.HalfFloatType, minFilter: T.NearestFilter, magFilter: T.NearestFilter });
const t2PostScene = new T.Scene(), t2PostCam = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1);
const t2Post = new T.ShaderMaterial({ uniforms: { t: { value: t2RT.texture }, r: { value: new T.Vector2(640, 360) }, fade: { value: 0 } }, vertexShader: "varying vec2 v; void main(){ v=uv; gl_Position=vec4(position.xy,0.,1.); }", depthTest: false,
    fragmentShader: `uniform sampler2D t; uniform vec2 r; uniform float fade; varying vec2 v;
    float b2(vec2 a){ a=floor(a); return fract(a.x/2.+a.y*a.y*.75); } float b4(vec2 a){ return b2(.5*a)*.25+b2(a); }
    void main(){ vec3 c=clamp(texture2D(t,v).rgb,0.,4.); c=mix(c*12.92,1.055*pow(max(c,vec3(1e-5)),vec3(1./2.4))-.055,step(.0031308,c)); vec2 d=v-.5; c*=1.-.6*dot(d,d); c=(c-.5)*1.06+.5; c=mix(c,vec3(.03,.01,.02),fade);
    c=floor(c*19.+b4(v*r)+.03)/19.; gl_FragColor=vec4(c,1.); }` });
t2PostScene.add(new T.Mesh(new T.PlaneGeometry(2, 2), t2Post));
function t2Resize() { const a = innerWidth / innerHeight, w = Math.round(T2.H * a); t2Rend.setPixelRatio(1); t2Rend.setSize(w, T2.H, false); t2RT.setSize(w, T2.H); t2Post.uniforms.r.value.set(w, T2.H); t2CamO.aspect = a; t2CamO.updateProjectionMatrix(); if (T2_SKY.bg) T2_SKY.bg.uniforms.uAsp.value = a; }

// ---- system looks ----
function t2RestoreSys(s) { const v = t2Sys[s.id]; if (!v) return; v.g.visible = true; v.g.position.set(s.x, 0, T2.plane); v.g.rotation.set(0, 0, 0); v.lamps.forEach(function (l) { l.visible = true; }); v.glow.visible = true; t2U.uDead.value[s.i] = 0; t2Win[s.i].visible = true; }
function t2KillSys(s) { const v = t2Sys[s.id]; v.lamps.forEach(function (l) { l.visible = false; }); v.glow.visible = false; t2U.uDead.value[s.i] = 1; t2Win[s.i].visible = false; }
function t2HideSys(s) { t2Sys[s.id].g.visible = false; }

// ---- camera ----
const t2Cam = { x: 225, y: 40, z: 480, sky: 0 }, t2Ray = new T.Raycaster(), t2Inv = new T.Matrix4(), t2Tmp = t2V(0, 0, 0), t2N2 = new T.Vector2();
function t2Screen(x, y) { t2Tmp.set(x, y, T2.plane).applyMatrix4(t2Ship.matrixWorld).project(t2CamO); return { x: (t2Tmp.x + 1) / 2 * innerWidth, y: (1 - t2Tmp.y) / 2 * innerHeight }; }
function t2Aim() { t2N2.set(t2Mouse.x / innerWidth * 2 - 1, 1 - t2Mouse.y / innerHeight * 2); t2Ray.setFromCamera(t2N2, t2CamO); const o = t2Ray.ray.origin.clone().applyMatrix4(t2Inv), d = t2Ray.ray.direction.clone().transformDirection(t2Inv), k = (T2.plane - o.z) / d.z; t2Mouse.wx = o.x + d.x * k; t2Mouse.wy = o.y + d.y * k; }
function t2View(dt) {
    let roll = t2Roll * 0.35 + Math.sin(t2Time * 0.5) * 0.006, sy = Math.sin(t2Time * 0.7) * 2;
    if (t2Phase === "lose") { roll -= t2Smooth(t2PT / 7) * 0.75; sy -= t2PT * t2PT * 9; }
    t2Ship.rotation.z = T2.tilt + roll; t2Ship.position.y = sy; t2Ship.updateMatrixWorld(); t2Inv.copy(t2Ship.matrixWorld).invert(); t2U.uShipInv.value.copy(t2Inv);
    // follow you, lean towards where you aim
    let gx = t2P.x, gy = t2P.y, gz = 480, k = 1 - Math.pow(0.0025, dt);
    if (t2Phase === "play" && t2P.dead <= 0) { gx += t2Cl((t2Mouse.wx - t2P.x) * 0.28, -110, 110) + t2P.vx * 0.12; gy += t2Cl((t2Mouse.wy - t2P.y) * 0.22, -50, 50); }
    if (t2Phase === "play") gy = t2Lerp(gy, 52, 0.55);       // always keep some deck in the frame
    t2Tmp.set(gx, gy, 0).applyMatrix4(t2Ship.matrixWorld); gx = t2Tmp.x; gy = t2Tmp.y + 22;
    if (t2Phase === "title") { gx = 300 + Math.sin(t2Time * 0.08) * 60; gy = 190; gz = 1850; k = 1; }
    if (t2Phase === "intro") { const e = t2Smooth((t2PT - 1.6) / 3); gx = t2Lerp(300, gx, e); gy = t2Lerp(190, gy, e); gz = t2Lerp(1850, 480, e); k = 1; }
    if (t2Phase === "win") { const e = t2Smooth(t2PT / 3.5); gx = t2Lerp(gx, 250, e); gy = t2Lerp(gy, 170, e); gz = t2Lerp(480, 1850, e); k = 1 - Math.pow(0.05, dt); }
    if (t2Phase === "lose") { gx = 250; gy = 100; gz = t2Lerp(480, 1700, t2Smooth(t2PT / 3)); k = 1 - Math.pow(0.1, dt); }
    t2Cam.x += (gx - t2Cam.x) * k; t2Cam.y += (gy - t2Cam.y) * k; t2Cam.z += (gz - t2Cam.z) * k;
    const s = t2Shake * 0.6; t2CamO.position.set(t2Cam.x + t2Rand(-s, s), t2Cam.y + t2Rand(-s, s), t2Cam.z); t2CamO.lookAt(t2CamO.position.x + 14, t2CamO.position.y - 12 + 22 * (t2Cam.z > 900 ? 1 : 0), 0); t2CamO.updateMatrixWorld();
}
function t2Sync(dt) {
    const U = t2U, win = t2Phase === "win" ? t2Smooth(t2PT / 3.2) : 0; U.uTime.value = t2Time; U.uScroll.value = t2Scroll; U.uDusk.value = 1 - 0.45 * t2Prog - 0.25 * win;
    // the goal: a hole in the thing above, far ahead at first, overhead at the end
    const e = t2Prog, hx = t2Cam.x * 0.8 + t2Lerp(560, 260, e) * (1 - win), hz = t2Lerp(-1250, -560, e * e); U.uHole.value.set(hx, 0, hz, t2Lerp(250, 430, e * e) + win * 750); if (win) U.uHole.value.z = t2Lerp(hz, -150, win);
    U.uCeil.value = t2Lerp(600, 470, e) - win * 900; T2_SKY.ceil.position.y = U.uCeil.value + 2; T2_SKY.bg.uniforms.uSpace.value = win; T2_SKY.bg.uniforms.uOff.value = -(t2Cam.y - 60) * 0.0006 - e * 0.12;
    const sh = T2_SKY.shaft; sh.visible = win < 0.5; sh.scale.set(U.uHole.value.w * 1.9, 900, 1); sh.position.set(hx - 120, U.uCeil.value - 440, hz); sh.rotation.z = -0.28;
    // you
    const p = t2P, F = t2Fighter; F.g.visible = p.dead <= 0 && !(p.hurt > 0 && Math.sin(t2Time * 40) > 0.3); F.g.position.set(p.x, p.y, T2.plane + 4); F.g.rotation.set(Math.cos(p.a) < 0 ? Math.PI - 0.35 : 0.35, 0, p.a, "ZYX");
    F.flame.scale.set((p.boost ? 2 : 0.8) + Math.random() * 0.4 + Math.hypot(p.vx, p.vy) / 500, 1, 1); F.glow.material.opacity = p.boost ? 0.9 : 0.5; if (F.g.visible) t2Light(p.x - Math.cos(p.a) * 20, p.y - Math.sin(p.a) * 20, T2.plane + 14, 0.25, 0.9, 1.1, p.boost ? 130 : 90);
    if (t2Mouse.down && t2Phase === "play" && p.dead <= 0 && p.cool > 0.04) t2Light(p.x + Math.cos(p.a) * 24, p.y + Math.sin(p.a) * 24, T2.plane + 10, 1.8, 1.3, 0.5, 90);
    for (const s of t2S) {
        const v = t2Sys[s.id]; if (!v.g.visible) continue; const w = Math.max(s.strain, 0), j = s.grip && w > 0.4 ? (w - 0.4) * 5 : 0;
        const tr = t2Ten.find(function (t) { return t.s === s && t.st === "tear"; });
        if (tr) { v.g.position.set(s.x + tr.hx, tr.hy, T2.plane); v.g.rotation.z = tr.t * 1.3; t2Light(s.x + tr.hx, tr.hy + 20, 50, 2, 0.8, 0.2, 160); } else { v.g.position.set(s.x + t2Rand(-j, j) - w * 5, Math.max(0, w - 0.3) * 7, T2.plane); v.g.rotation.z = w * 0.20; }
        if (s.alive) { const fl = s.strain > 0.5 && Math.sin(t2Time * 30 + s.i) > 0.4; v.lamps.forEach(function (l) { l.visible = !fl; }); t2Win[s.i].visible = !(s.strain > 0.6 && Math.sin(t2Time * 23 + s.i * 2) > 0.5); t2Light(s.x, 24, 60, 0.18, 0.6, 0.75, 90); }
        if (v.spin) v.spin.rotation.y = Math.sin(t2Time * 0.8) * 0.9; if (v.orb) { const q = 1 + 0.1 * Math.sin(t2Time * 5); v.orb.scale.set(q, q, q); } if (v.turn) v.turn.rotation.z = s.aim; else if (v.head) v.head.rotation.z = s.aim; if (v.turn && s.cool > 0) v.head.rotation.x += 0.9;
        v.mat.uniforms.uGlow.value.set(s.gnaw ? 0.10 * (1 + Math.sin(t2Time * 20)) : 0, 0, 0);
    }
    // shield: a honeycomb shimmer over whatever is being chewed, and over its own post
    t2Domes.forEach(function (d, i) { const s = t2S[i]; d.visible = s.alive && t2Has("shield") && (s.hit > 0.02 || s.id === "shield"); d.material.uniforms.uK.value = s.id === "shield" ? 0.35 + s.hit * 0.5 : s.hit; });
    for (const t of t2Ten) { t2Shape(t); t2SkinTendril(t); t.m.material.uniforms.uGlow.value.set(0.05 * t.strain + t.hot * 0.1, t.hot * 0.05, 0); if (t.sac.visible) t2Light(t.sx, t.sy, 70, 1.9 + t.hot * 2, 0.95, 0.25, 170); if (t.st === "hold") t2Light(t.s.x, 10, 60, 1.3 * (0.3 + t.strain), 0.22, 0.10, 110); }
    for (const k of t2Krill) { k.g.position.set(k.x, k.y, T2.plane + (k.st === "gnaw" ? 16 : 4)); const b = 1 + 0.16 * Math.sin(t2Time * 10 + k.ph); k.g.scale.set(1.25 * b, 1.25 / b, 1.25); k.g.rotation.z = k.st === "gnaw" ? Math.sin(k.ph) * 0.8 : t2Cl(-k.vx * 0.004, -0.8, 0.8); k.rib.uniforms.uLean.value.set(-k.vx * 0.05, -k.vy * 0.03); }
    for (const c of t2Crab) {
        c.g.position.set(c.x, c.y, T2.plane + 4); c.a += (t2Cl(-c.vx * 0.0035, -0.75, 0.75) - c.a) * Math.min(1, dt * 4); c.g.rotation.z = c.a + Math.sin(t2Time * 1.3 + c.br) * 0.05;
        const f = t2Lerp(0.62, 1.18, c.puff) * (1 + 0.02 * Math.sin(t2Time * 7)); c.L.position.set(-10.5 * f - 2, 1 - (1 - c.puff) * 5, 0); c.R.position.set(10.5 * f + 2, 1 - (1 - c.puff) * 5, 0); c.L.scale.set(f * 0.95, f * t2Lerp(1.15, 1, c.puff), f); c.R.scale.copy(c.L.scale); c.L.rotation.z = (1 - c.puff) * 0.35; c.R.rotation.z = -c.L.rotation.z;
        const soft = 1 - c.puff; c.flesh.uniforms.uGlow.value.set(0.34 * soft, 0.13 * soft, 0.01); c.flesh.uniforms.uHot.value = c.hot * 0.5; c.glow.material.opacity = 0.75 * soft; if (soft > 0.5) t2Light(c.x, c.y, 50, 1.3, 0.6, 0.12, 90);
        const d = Math.hypot(t2P.x - c.x, t2P.y - c.y) || 1, r = t2P.dead > 0 ? 0 : soft * t2Smooth((170 - d) / 90); c.rib.uniforms.uReach.value = r; c.rib.uniforms.uLean.value.set(t2Lerp(-c.vx * 0.10, (t2P.x - c.x) * 0.45, r), t2Lerp(-c.vy * 0.05 - 2, (t2P.y - c.y) * 0.45 + 30, r));
    }
    for (let i = t2Bits.length - 1, n = 0; i >= 0 && n < 2; i--) { const b = t2Bits[i]; if (b.s > 6 && b.col[0] > 1.3 && b.t < 0.25) { t2Light(b.x, b.y, 50, 2.6, 1.1, 0.3, 190); n++; } }
    t2Plumes.forEach(function (m, i) { const q = t2Phase === "lose" ? Math.max(0, 1 - t2PT) * Math.random() : t2Cl(t2Speed, 0, 2.2) * (0.9 + 0.2 * Math.random()); m.scale.set(Math.max(0.01, q), 0.6 + 0.4 * Math.min(1, q), 1); });
    t2DrawShots(); t2LightsCommit(t2Cam.x, 40); t2DrawWisps();
    let worst = 0; for (const s of t2S) worst = Math.max(worst, s.strain); t2SfxFrame(t2Phase === "lose" ? 0.05 : t2Speed, t2Phase === "play" ? worst : 0);
    t2Post.uniforms.fade.value = t2Phase === "intro" ? t2Cl(1 - t2PT * 1.5, 0, 1) * 0.6 : 0;
}

// ---- cloud streaks rushing past: this is how you feel the climb ----
let t2WispMesh; const t2Wisps = [];
function t2BuildWisps() { t2WispMesh = new T.InstancedMesh(new T.BoxGeometry(1, 1, 1), new T.MeshBasicMaterial({ color: 0xc86a4a, transparent: true, opacity: 0.30, depthWrite: false }), 60); t2WispMesh.frustumCulled = false; t2Scene.add(t2WispMesh); for (let i = 0; i < 60; i++) t2Wisps.push({ x: Math.random() * 1600, y: t2Rand(-260, 330), z: i < 14 ? t2Rand(90, 200) : t2Rand(-420, -170), l: t2Rand(40, 150), h: t2Rand(0.6, 2) }); }
function t2DrawWisps() { const q = t2Q.setFromEuler(t2E.set(0, 0, 0.12)); t2Wisps.forEach(function (w, i) { const sp = 1600, x = ((w.x - t2Scroll * (w.z > 0 ? 7 : 3.5) - t2Cam.x) % sp + sp) % sp - sp / 2 + t2Cam.x; t2M4.compose(t2Po.set(x, w.y + t2Cam.y * 0.5, w.z), q, t2Sc.set(w.l * (0.5 + t2Speed * 0.7), w.h, 1)); t2WispMesh.setMatrixAt(i, t2M4); }); t2WispMesh.instanceMatrix.needsUpdate = true; }

// ---- start up ----
let t2Win = []; const t2Domes = [], t2Plumes = []; let t2Fighter = null, t2Ready = false, t2Raf = 0, t2LastT = 0, t2Acc = 0, t2Paused = false;
function t2Init() {
    t2BuildSky(t2Scene); t2BuildWisps();
    const lm = new T.Texture(t2BakeImg); lm.flipY = false; lm.generateMipmaps = false; lm.minFilter = lm.magFilter = T.LinearFilter; lm.needsUpdate = true;
    t2Win = t2BuildHull(t2Ship, lm); t2BuildCreatures(); t2BuildShots(t2Ship);
    for (const s of T2_SYS) t2Sys[s.id] = t2BuildSystem(t2Ship, s.id, s.x);
    for (const s of T2_SYS) { const m = new T.Mesh(new T.SphereGeometry(46, 16, 10), t2Mat({ uK: { value: 0 } }, "varying vec3 p,n; void main(){ p=position; n=normalMatrix*normal; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }", "varying vec3 p,n; uniform float uK,uTime; void main(){ float r=pow(1.-abs(normalize(n).z),2.2); vec2 q=vec2(atan(p.x,p.z)*6.,p.y*.16); q.x+=step(1.,mod(q.y,2.))*.5; vec2 f=abs(fract(q)-.5); float e=step(.40,max(f.x,f.y)); gl_FragColor=vec4(vec3(.15,.75,1.)*(r*.8+e*.30)*uK*(.8+.2*sin(uTime*9.+p.y*.3)),1.); }", { transparent: true, blending: T.AdditiveBlending, depthWrite: false })); m.position.set(s.x, 14, T2.plane); t2Ship.add(m); t2Domes.push(m); }
    for (let i = 0; i < 4; i++) { const g = new T.ConeGeometry(24, 380, 8, 1, true); g.rotateZ(Math.PI / 2); g.translate(-190, 0, 0); const m = new T.Mesh(g, t2Mat({}, "varying float x; varying vec3 n; void main(){ x=-position.x/380.; n=normalMatrix*normal; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }", "varying float x; varying vec3 n; uniform float uTime; void main(){ float k=1.-x; vec3 c=mix(vec3(1.4,.35,.06),vec3(1.5,1.3,.8),pow(k,3.)); float s=.8+.2*step(.5,fract(x*12.+uTime*9.)); gl_FragColor=vec4(c*k*k*s*pow(abs(normalize(n).z),.8),1.); }", { transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide })); m.position.set(-1062, -44 - i * 62, -50); t2Ship.add(m); t2Plumes.push(m); }
    t2Fighter = t2BuildFighter(t2Ship); t2Resize(); t2Ready = true; document.getElementById("t2Msg").remove();
}
function t2Draw(dt) { t2View(dt); t2Sync(dt); t2Aim(); t2Rend.setRenderTarget(t2RT); t2Rend.render(t2Scene, t2CamO); t2Rend.setRenderTarget(null); t2Rend.render(t2PostScene, t2PostCam); t2DrawHud(); }
function t2Frame(now) { t2Raf = requestAnimationFrame(t2Frame); const dt = Math.min(0.05, (now - t2LastT) / 1000 || 0); t2LastT = now; if (!t2Ready || t2Paused || window.T2_TEST) return; t2Acc += dt; while (t2Acc >= 1 / 60) { t2Update(1 / 60); t2Acc -= 1 / 60; } t2Draw(dt); }
function t2Click() { t2SfxStart(); if (!t2Ready) return; if (t2Phase === "title" || ((t2Phase === "win" || t2Phase === "lose") && t2PT > 4.4)) t2Reset(); else if (t2Phase === "intro" && t2PT > 0.4 && t2PT < 3.2) t2PT = 3.2; }
t2On(window, "resize", t2Resize);
t2On(window, "keydown", function (e) { const k = e.key.length === 1 ? e.key.toLowerCase() : e.key; t2Keys[k] = true; if (k === " " || k.indexOf("Arrow") === 0) e.preventDefault(); });
t2On(window, "keyup", function (e) { t2Keys[e.key.length === 1 ? e.key.toLowerCase() : e.key] = false; });
t2On(window, "blur", function () { for (const k in t2Keys) t2Keys[k] = false; t2Mouse.down = false; });
t2On(window, "mousemove", function (e) { t2Mouse.x = e.clientX; t2Mouse.y = e.clientY; });
t2On(window, "mousedown", function (e) { t2Mouse.x = e.clientX; t2Mouse.y = e.clientY; if (e.button === 0) { t2Mouse.down = true; t2Click(); } });
t2On(window, "mouseup", function (e) { if (e.button === 0) t2Mouse.down = false; });
t2On(window, "contextmenu", function (e) { e.preventDefault(); });
const t2BakeImg = new Image(); t2BakeImg.onload = t2Init; t2BakeImg.src = T2_BAKE;
t2Raf = requestAnimationFrame(t2Frame);
window.GameInstance = { init: function () {}, start: t2Reset, pause: function () { t2Paused = true; }, resume: function () { t2Paused = false; }, destroy: function () { cancelAnimationFrame(t2Raf); t2Abort.abort(); if (t2AC) t2AC.close(); t2Rend.dispose(); }, getState: function () { return { phase: t2Phase, prog: t2Prog, alive: t2Alive().length, saved: t2Saved, kills: t2Kills }; } };
