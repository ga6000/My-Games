// Takeoff 2: shared maths, seeded random, light and material helpers.
// Everything in play lives in SHIP SPACE: x runs towards the nose, y is up off the deck, z towards the camera.
"use strict";
const T = THREE;
const T2 = {
    H: 360,                 // rows of real pixels; the canvas is scaled up from here
    plane: 24,              // the flat plane all play happens on
    tilt: 0.20,             // the ship climbs nose up
    sun: new T.Vector3(-0.86, 0.40, 0.44).normalize(),
    minX: -900, maxX: 1030, minY: -165, maxY: 300,
    climb: 140              // seconds from launch to the hole at full speed
};
let t2Seed = 7;
function t2R() { t2Seed = (Math.imul(t2Seed, 1664525) + 1013904223) >>> 0; return t2Seed / 4294967296; }
function t2RR(a, b) { return a + t2R() * (b - a); }
function t2Rand(a, b) { return a + Math.random() * (b - a); }
function t2Pick(a) { return a[Math.floor(Math.random() * a.length)]; }
function t2Cl(v, a, b) { return v < a ? a : v > b ? b : v; }
function t2Lerp(a, b, k) { return a + (b - a) * k; }
function t2Smooth(v) { v = t2Cl(v, 0, 1); return v * v * (3 - 2 * v); }
function t2H2(x, y) { const n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return n - Math.floor(n); }
function t2VN(x, y) {
    const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g);
    return (t2H2(i, j) * (1 - u) + t2H2(i + 1, j) * u) * (1 - v) + (t2H2(i, j + 1) * (1 - u) + t2H2(i + 1, j + 1) * u) * v;
}
function t2V(x, y, z) { return new T.Vector3(x, y, z); }

function t2Tex(n, f) {
    const c = document.createElement("canvas"); c.width = c.height = n;
    const g = c.getContext("2d"), d = g.createImageData(n, n);
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { const v = f(x, y), q = (y * n + x) * 4; d.data[q] = v[0]; d.data[q + 1] = v[1]; d.data[q + 2] = v[2]; d.data[q + 3] = 255; }
    g.putImageData(d, 0, 0);
    const t = new T.CanvasTexture(c);
    t.wrapS = t.wrapT = T.RepeatWrapping; t.magFilter = T.NearestFilter; t.minFilter = T.NearestMipmapLinearFilter; t.colorSpace = T.SRGBColorSpace;
    return t;
}
const t2Metal = t2Tex(64, function (x, y) {
    let v = 186 + (t2H2(x, y) - 0.5) * 16 + (t2VN(x / 11, y / 11) - 0.5) * 34;
    if (x % 32 === 0 || y % 32 === 0) v *= 0.62;
    if (x % 32 === 1 || y % 32 === 1) v *= 1.08;
    if ((x % 32 === 4 || x % 32 === 28) && (y % 32 === 4 || y % 32 === 28)) v *= 0.55;
    if (t2VN(x / 2.3, y / 34 + 5) > 0.72) v *= 0.8;
    const ru = t2Cl((t2VN(x / 8 + 40, y / 15) - 0.8) * 5, 0, 1);
    return [v * (1 + 0.05 * ru), v * (1 - 0.28 * ru), v * (1 - 0.45 * ru)];
});
const t2FleshTex = t2Tex(64, function (x, y) {
    const v = 0.55 + 0.4 * t2VN(x / 5, y / 8), vein = Math.abs(t2VN(x / 9 + 9, y / 13) - 0.5) < 0.045 ? 0.5 : 1, ring = y % 16 < 2 ? 0.55 : 1;
    return [215 * v * ring, 92 * v * vein * ring, 92 * v * vein * ring];
});

// ---- moving lights, shared by every lit material. Strongest eight each frame. ----
const T2_NL = 8;
const t2U = {
    uTime: { value: 0 }, uShipInv: { value: new T.Matrix4() },
    uLP: { value: Array.from({ length: T2_NL }, function () { return new T.Vector3(); }) },
    uLC: { value: Array.from({ length: T2_NL }, function () { return new T.Vector3(); }) },
    uLR: { value: new Float32Array(T2_NL).fill(1) },
    uSun: { value: T2.sun }, uDusk: { value: 1 },
    uFog: { value: new T.Vector3(0.44, 0.105, 0.040) },
    uDead: { value: new Float32Array(5) }, uSysX: { value: new Float32Array(5) },
    uScroll: { value: 0 }, uHole: { value: new T.Vector4(0, 0, 0, 100) }, uCeil: { value: 560 }
};
let t2Lights = [];
function t2Light(x, y, z, r, g, b, rad) { t2Lights.push([x, y, z, r, g, b, rad]); }
function t2LightsCommit(px, py) {
    t2Lights.sort(function (a, b) { return Math.hypot(a[0] - px, a[1] - py) - a[6] - Math.hypot(b[0] - px, b[1] - py) + b[6]; });
    for (let i = 0; i < T2_NL; i++) {
        const l = t2Lights[i];
        if (l) { t2U.uLP.value[i].set(l[0], l[1], l[2]); t2U.uLC.value[i].set(l[3], l[4], l[5]); t2U.uLR.value[i] = l[6]; } else t2U.uLC.value[i].set(0, 0, 0);
    }
    t2Lights = [];
}
const T2_DYN = `
uniform vec3 uLP[${T2_NL}]; uniform vec3 uLC[${T2_NL}]; uniform float uLR[${T2_NL}]; uniform vec3 uFog; uniform vec3 uSun; uniform float uDusk; uniform float uTime;
vec3 dyn(vec3 p, vec3 n){ vec3 o=vec3(0.); for(int i=0;i<${T2_NL};i++){ vec3 d=uLP[i]-p; float q=length(d); float k=max(0.,1.-q/uLR[i]); o+=uLC[i]*k*k*(.3+.7*max(0.,dot(d/max(q,.01),n))); } return o; }
vec3 fogIt(vec3 c, float wz){ return mix(c, uFog*mix(.25,1.,uDusk), clamp((-wz-150.)/2300.,0.,.92)); }`;

function t2Mat(uni, vs, fs, opt) { return new T.ShaderMaterial(Object.assign({ uniforms: Object.assign({}, t2U, uni || {}), vertexShader: vs, fragmentShader: fs }, opt || {})); }
// Lit by the sun, the sky and the moving lights. Colours come from the vertices.
const T2_LIT_VS = `attribute vec3 color; varying vec3 vC,vP,vN; varying vec2 vUv; varying float vZ; uniform mat4 uShipInv;
void main(){ vec4 w=modelMatrix*vec4(position,1.); vec4 s=uShipInv*w; vP=s.xyz; vZ=w.z; vN=mat3(uShipInv)*mat3(modelMatrix)*normal; vC=color; vUv=uv; gl_Position=projectionMatrix*viewMatrix*w; }`;
const T2_LIT_FS = T2_DYN + `varying vec3 vC,vP,vN; varying vec2 vUv; varying float vZ; uniform float uHot; uniform vec3 uGlow; uniform sampler2D map; uniform float uMap;
void main(){ vec3 n=normalize(vN); if(!gl_FrontFacing) n=-n; float nd=max(0.,dot(n,uSun)); vec3 l=vec3(2.3,1.08,.46)*nd*uDusk+vec3(.24,.20,.30)*(.75+.5*n.y)+dyn(vP,n);
vec3 c=vC; if(uMap>.5) c*=texture2D(map,vUv).rgb*1.25; c=c*l+uGlow; c=mix(c,vec3(1.6,1.4,1.2),uHot); gl_FragColor=vec4(fogIt(c,vZ),1.); }`;
function t2Lit(tex) {
    return t2Mat({ uHot: { value: 0 }, uGlow: { value: new T.Vector3() }, map: { value: tex || null }, uMap: { value: tex ? 1 : 0 } }, T2_LIT_VS, T2_LIT_FS, { side: T.DoubleSide });
}
// Merge simple shapes into one coloured mesh: [geometry, [r,g,b]].
function t2Merge(parts) {
    const P = [], N = [], C = [], U = [];
    for (const part of parts) {
        const g = part[0].index ? part[0].toNonIndexed() : part[0], c = part[1];
        if (!part[2]) g.computeVertexNormals();
        const p = g.attributes.position, n = g.attributes.normal, u = g.attributes.uv, vc = g.attributes.color;
        for (let i = 0; i < p.count; i++) { P.push(p.getX(i), p.getY(i), p.getZ(i)); N.push(n.getX(i), n.getY(i), n.getZ(i)); U.push(u ? u.getX(i) : 0, u ? u.getY(i) : 0); if (vc) C.push(vc.getX(i), vc.getY(i), vc.getZ(i)); else C.push(c[0], c[1], c[2]); }
    }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(P, 3)); g.setAttribute("normal", new T.Float32BufferAttribute(N, 3));
    g.setAttribute("color", new T.Float32BufferAttribute(C, 3)); g.setAttribute("uv", new T.Float32BufferAttribute(U, 2));
    return g;
}
function t2Box(x, y, z, w, h, d, c, rz, rx, ry) { const g = new T.BoxGeometry(w, h, d); if (rz) g.rotateZ(rz); if (rx) g.rotateX(rx); if (ry) g.rotateY(ry); g.translate(x, y, z); return [g, c]; }
function t2Cyl(x, y, z, r0, r1, h, n, c, rz, rx) { const g = new T.CylinderGeometry(r1, r0, h, n); if (rx) g.rotateX(rx); if (rz) g.rotateZ(rz); g.translate(x, y, z); return [g, c]; }
function t2Flat(hex, opt) { return new T.MeshBasicMaterial(Object.assign({ color: hex }, opt || {})); }
const t2GlowTex = (function () {
    const c = document.createElement("canvas"); c.width = c.height = 32; const q = c.getContext("2d"), G = q.createRadialGradient(16, 16, 0, 16, 16, 16);
    G.addColorStop(0, "#fff"); G.addColorStop(0.18, "#999"); G.addColorStop(0.45, "#3a3a3a"); G.addColorStop(0.75, "#141414"); G.addColorStop(1, "#000"); q.fillStyle = G; q.fillRect(0, 0, 32, 32);
    const t = new T.CanvasTexture(c); t.magFilter = T.NearestFilter; return t;
})();
function t2Glow(hex, size, op) {
    const s = new T.Sprite(new T.SpriteMaterial({ map: t2GlowTex, color: hex, blending: T.AdditiveBlending, transparent: true, opacity: op === undefined ? 0.7 : op, depthWrite: false, depthTest: true }));
    s.scale.set(size, size, 1); return s;
}
