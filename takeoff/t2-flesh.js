// Takeoff 2: everything alien. The forest overhead, the tendrils that grab, aircrabs, airkrill.
"use strict";

// ---- the underside of the thing above: a ceiling of plates with a forest of tendrils hanging from it ----
const T2_SKY = {};
function t2BuildSky(scene) {
    const noise = `float h2(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
        float vn(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y); }
        float fbm(vec2 p){ float s=0.,a=.5; for(int i=0;i<4;i++){ s+=a*vn(p); p*=2.03; a*=.5; } return s; }`;
    // backdrop: dusk, later the dark above it
    const bg = t2Mat({ uSpace: { value: 0 }, uAsp: { value: 1.78 }, uOff: { value: 0 } }, `varying vec2 vU; void main(){ vU=uv; gl_Position=vec4(position.xy,.9999,1.); }`,
        noise + `varying vec2 vU; uniform float uTime,uDusk,uSpace,uAsp,uScroll,uOff;
        vec3 ramp(float v){ vec3 c=mix(vec3(.30,.11,.12),vec3(.48,.16,.13),smoothstep(0.,.35,v)); c=mix(c,vec3(.82,.35,.14),smoothstep(.3,.62,v)); c=mix(c,vec3(.97,.64,.28),smoothstep(.6,.86,v)); return mix(c,vec3(.50,.21,.15),smoothstep(.88,1.05,v)); }
        void main(){ vec2 p=vec2(vU.x*uAsp,1.-vU.y+uOff); float v=p.y+(p.x-.6)*-.12; vec3 c=ramp(v);
          float sd=distance(p,vec2(.2,.78)); c=mix(c,vec3(1.,.84,.52),pow(clamp(1.-sd*2.2,0.,1.),1.6)); c=mix(c,vec3(1.,.95,.78),step(sd,.085));
          float b=fbm(vec2(p.x*3.+uScroll*.0016,p.y*11.)); c=mix(c,vec3(.33,.12,.14),clamp((b-.47)*5.,0.,.75)*smoothstep(.1,.4,v));
          c=mix(c*vec3(.45,.35,.6)+vec3(.02,.02,.06),c,uDusk);
          vec3 s=mix(vec3(.16,.42,.52),vec3(.02,.03,.09),smoothstep(1.1,.2,p.y)); vec2 g=floor(p*200.); s+=step(.994,h2(g))*vec3(.9,1.,1.);
          c=mix(c,s,uSpace); gl_FragColor=vec4(pow(c,vec3(2.2)),1.); }`, { depthWrite: false, depthTest: false });
    const q = new T.Mesh(new T.PlaneGeometry(2, 2), bg); q.frustumCulled = false; q.renderOrder = -10; scene.add(q); T2_SKY.bg = bg;

    // ceiling
    const cm = t2Mat({}, `varying vec3 vW; void main(){ vec4 w=modelMatrix*vec4(position,1.); vW=w.xyz; gl_Position=projectionMatrix*viewMatrix*w; }`,
        T2_DYN + noise + `varying vec3 vW; uniform float uScroll; uniform vec4 uHole;
        void main(){ vec2 p=vec2(vW.x+uScroll,vW.z); vec2 d=vec2(vW.x-uHole.x,(vW.z-uHole.z)*.4); float r=length(d)+40.*sin(atan(d.y,d.x)*7.)+60.*(vn(p*.01)-.5);
          if(r<uHole.w){ float e=smoothstep(uHole.w,uHole.w*.55,r); vec3 s=mix(vec3(.05,.20,.26),vec3(.12,.62,.74),e); if(cameraPosition.y>vW.y){ gl_FragColor=vec4(mix(vec3(.10,.02,.02),vec3(1.1,.42,.12),e*e)*(.7+.6*fbm(vW.xz*.004)),1.); return; } s+=step(.985,h2(floor(vW.xz*.09)))*vec3(1.); gl_FragColor=vec4(s,1.); return; }
          float seg=abs(fract(p.x/230.+.15*sin(p.y*.01))-.5)*2.; float rib=abs(fract(p.y/90.)-.5)*2.;
          float dp=clamp(-vW.z/900.,0.,1.); vec3 c=mix(vec3(.030,.006,.012),vec3(.13,.024,.03),fbm(p*.02))*(.35+.65*dp)*(.45+.55*smoothstep(0.,.25,seg))*(.6+.4*smoothstep(0.,.3,rib));
          c+=vec3(.05,.34,.42)*smoothstep(uHole.w*1.5,uHole.w,r);
          gl_FragColor=vec4(fogIt(c,vW.z),1.); }`, { side: T.DoubleSide });
    const ceil = new T.Mesh(new T.PlaneGeometry(9000, 4700), cm); ceil.rotation.x = Math.PI / 2; ceil.position.set(0, 560, -250); ceil.frustumCulled = false; scene.add(ceil); T2_SKY.ceil = ceil;

    // the forest. Thousands of ribbons, swaying in the vertex shader.
    const SEG = 9, base = [], idx = [];
    for (let i = 0; i <= SEG; i++) base.push(-0.5, i / SEG, 0, 0.5, i / SEG, 0);
    for (let i = 0; i < SEG; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    const layer = function (n, z0, z1, l0, l1, w0, w1, span, dark) {
        const g = new T.InstancedBufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(base, 3)); g.setIndex(idx); g.instanceCount = n;
        const A = new Float32Array(n * 4), B = new Float32Array(n * 4);
        for (let i = 0; i < n; i++) {
            const big = Math.pow(Math.random(), 3);
            A[i * 4] = Math.random() * span; A[i * 4 + 1] = t2Rand(z0, z1); A[i * 4 + 2] = t2Lerp(l0, l1, Math.random() * 0.6 + big * 0.4); A[i * 4 + 3] = t2Lerp(w0, w1, big);
            B[i * 4] = Math.random() * 6.28; B[i * 4 + 1] = t2Rand(0.75, 1.2); B[i * 4 + 2] = Math.random(); B[i * 4 + 3] = t2Rand(-0.12, 0.12);
        }
        g.setAttribute("iA", new T.InstancedBufferAttribute(A, 4)); g.setAttribute("iB", new T.InstancedBufferAttribute(B, 4));
        const m = t2Mat({ uSpan: { value: span }, uDark: { value: dark } }, `attribute vec4 iA,iB; uniform float uTime,uScroll,uSpan,uCeil; uniform vec4 uHole; varying vec2 vT; varying vec3 vI; varying vec3 vW;
            void main(){ float t=position.y; float x=mod(iA.x-uScroll+uSpan*.5,uSpan)-uSpan*.5; vec2 d=vec2(x-uHole.x,(iA.y-uHole.z)*.4); float near=smoothstep(uHole.w*.95,uHole.w*1.7,length(d));
              float q=(cameraPosition.z-iA.y)/(cameraPosition.z-uHole.z); float lx=abs(x-mix(cameraPosition.x,uHole.x,q)); if(q<1.) near=min(near,mix(.16,1.,smoothstep(uHole.w*q*.8,uHole.w*q*1.5,lx)));
              float len=iA.z*near; float fan=x*.00022+iB.w; float ph=iB.x+uTime*iB.y; float hook=sin(iB.x*3.)*.22;
              float bend=(sin(ph*.8+t*3.2)*.10+sin(ph*.47+t*5.5+1.)*.05)*t*len + (fan*t+hook*t*t*t-.10*t*t)*len;
              float w=iA.w*pow(1.-t*.94,.75)*(1.+.13*sin(t*len*.16+iB.x));
              vec3 p=vec3(x+bend+position.x*w, uCeil-t*len*(1.-abs(fan)*.3), iA.y);
              vT=vec2(position.x,t*len); vI=vec3(iB.z,t,smoothstep(uHole.w*3.,uHole.w,length(d))); vW=p; gl_Position=projectionMatrix*viewMatrix*vec4(p,1.); }`,
            T2_DYN + `varying vec2 vT; varying vec3 vI,vW; uniform float uDark;
            void main(){ float u=vT.x*2.; float round_=sqrt(max(0.,1.-u*u)); float sun=clamp(-u*.75+.35*round_,0.,1.);
              vec3 c=mix(vec3(.15,.030,.050),vec3(.40,.085,.07),vI.x*vI.x); c*=.72+.28*step(.22,fract(vT.y/9.)); c=mix(c,c*vec3(1.5,1.25,1.1),vI.y*.6);
              vec3 l=vec3(.20,.16,.26)*(.35+.65*vI.y)+vec3(2.5,1.25,.5)*sun*uDusk*(.06+.94*vI.y*vI.y)+vec3(.10,.55,.65)*vI.z*(1.-vI.y*.5);
              gl_FragColor=vec4(fogIt(c*l*uDark,vW.z),1.); }`, { side: T.DoubleSide });
        const mesh = new T.Mesh(g, m); mesh.frustumCulled = false; scene.add(mesh);
    };
    layer(2400, -2500, -900, 200, 560, 7, 44, 5200, 1.15);
    layer(34, -1900, -800, 520, 700, 46, 92, 5200, 0.9);       // the limbs
    layer(1000, -900, -380, 150, 520, 4, 32, 2400, 0.62);
    layer(210, -380, -190, 130, 420, 3, 20, 1700, 0.32);       // nearest: almost silhouettes

    // daylight falling through the hole: where the ship is trying to go
    const sm = t2Mat({}, `varying vec2 vU; void main(){ vU=uv; gl_Position=projectionMatrix*viewMatrix*modelMatrix*vec4(position,1.); }`,
        `varying vec2 vU; uniform float uDusk; void main(){ float e=1.-abs(vU.x-.5)*2.; gl_FragColor=vec4(vec3(.06,.34,.42)*e*e*pow(vU.y,1.4)*1.1,1.); }`,
        { transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide });
    T2_SKY.shaft = new T.Mesh(new T.PlaneGeometry(1, 1), sm); scene.add(T2_SKY.shaft);
}

// ---- a grabbing tendril: a tube rebuilt every frame, coiled round one of our systems ----
const T2_TN = 54, T2_TK = 8, T2_COIL = 22;
function t2NewTendrilMesh(ship) {
    const n = (T2_TN + 1) * (T2_TK + 1), g = new T.BufferGeometry(), ix = [], uv = [];
    g.setAttribute("position", new T.BufferAttribute(new Float32Array(n * 3), 3).setUsage(T.DynamicDrawUsage)); g.setAttribute("normal", new T.BufferAttribute(new Float32Array(n * 3), 3).setUsage(T.DynamicDrawUsage));
    for (let i = 0; i <= T2_TN; i++) for (let j = 0; j <= T2_TK; j++) uv.push(j / T2_TK * 2, i * 0.28);
    for (let i = 0; i < T2_TN; i++) for (let j = 0; j < T2_TK; j++) { const a = i * (T2_TK + 1) + j, b = a + T2_TK + 1; ix.push(a, a + 1, b, b, a + 1, b + 1); }
    g.setAttribute("uv", new T.Float32BufferAttribute(uv, 2)); g.setAttribute("color", new T.BufferAttribute(new Float32Array(n * 3).fill(1), 3)); g.setIndex(ix);
    const m = new T.Mesh(g, t2Lit(t2FleshTex)); m.frustumCulled = false; ship.add(m);
    // the sac: swollen, veined, the one yellow thing in the sky
    const q = new T.IcosahedronGeometry(17, 3), p = q.attributes.position, c = [];
    for (let i = 0; i < p.count; i++) {
        const v = t2V(p.getX(i), p.getY(i), p.getZ(i)), d = v.clone().normalize(), w = t2VN(d.x * 2.2 + 5 + d.z, d.y * 2.2 + d.z * 1.7 + 9);
        v.addScaledVector(d, (w - 0.5) * 9); p.setXYZ(i, v.x * 0.92, v.y * 1.2, v.z * 0.85);
        const vein = Math.abs(t2VN(d.x * 3.2 + 20, d.y * 3.2 + d.z * 2 + 4) - 0.5) < 0.08, f = t2Cl(d.z * 1.1 - 0.1 + 0.4 * (w - 0.5), 0, 1);
        if (vein) c.push(0.8, 0.14, 0.04); else c.push(1 + 0.5 * f, 0.30 + 0.75 * f, 0.05 + 0.4 * f * f);
    }
    q.setAttribute("color", new T.Float32BufferAttribute(c, 3));
    const sac = new T.Mesh(q, new T.MeshBasicMaterial({ vertexColors: true })); ship.add(sac);
    const glow = t2Glow(0xff8a28, 110, 0.5); ship.add(glow);
    return { m: m, sac: sac, glow: glow, pts: Array.from({ length: T2_TN + 1 }, function () { return t2V(0, 0, 0); }), rad: new Float32Array(T2_TN + 1) };
}
const t2tA = t2V(0, 0, 0), t2tB = t2V(0, 0, 0), t2tC = t2V(0, 0, 0);
// pts[0] is the tip. Fill the tube from pts and rad.
function t2SkinTendril(t) {
    const P = t.pts, pos = t.m.geometry.attributes.position, nor = t.m.geometry.attributes.normal; let k = 0;
    for (let i = 0; i <= T2_TN; i++) {
        t2tA.copy(P[Math.min(T2_TN, i + 1)]).sub(P[Math.max(0, i - 1)]).normalize();
        t2tB.set(-t2tA.y, t2tA.x, 0); if (t2tB.lengthSq() < 0.02) t2tB.set(0, 1, 0); t2tB.normalize(); t2tC.crossVectors(t2tA, t2tB);
        const r = t.rad[i] * (1 + 0.1 * Math.sin(i * 1.9));
        for (let j = 0; j <= T2_TK; j++, k++) {
            const a = j / T2_TK * 6.28318, c = Math.cos(a), s = Math.sin(a), nx = t2tB.x * c + t2tC.x * s, ny = t2tB.y * c + t2tC.y * s, nz = t2tB.z * c + t2tC.z * s;
            pos.setXYZ(k, P[i].x + nx * r, P[i].y + ny * r, P[i].z + nz * r); nor.setXYZ(k, nx, ny, nz);
        }
    }
    pos.needsUpdate = nor.needsUpdate = true;
}

// ---- creatures ----
// Ribbons that hang and lash: one shader, one strip geometry per creature kind.
function t2Ribbons(n, len, wid, spread, top) {
    const P = [], N = [], C = [], D = [], I = [], S = 8;
    for (let k = 0; k < n; k++) {
        const u = n > 1 ? k / (n - 1) - 0.5 : 0, L = len * (0.75 + 0.5 * t2H2(k, 3)), z = (k % 3 - 1) * 2.6, b = P.length / 3;
        for (let i = 0; i <= S; i++) for (const e of [-0.5, 0.5]) { const t = i / S; P.push(u * spread * (1 + t * 0.9) + e * wid * Math.pow(1 - t * 0.85, 0.7), top - t * L, z); N.push(e * 1.4, 0.1, 0.7); const h = e < 0 ? 1 : 0.62; C.push(0.62 * h, 0.17 * h, 0.17 * h); D.push(t, k * 1.7); }
        for (let i = 0; i < S; i++) { const a = b + i * 2; I.push(a, a + 2, a + 1, a + 1, a + 2, a + 3); }
    }
    const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(P, 3)); g.setAttribute("normal", new T.Float32BufferAttribute(N, 3)); g.setAttribute("color", new T.Float32BufferAttribute(C, 3)); g.setAttribute("aT", new T.Float32BufferAttribute(D, 2)); g.setIndex(I);
    return g;
}
const T2_RIB_VS = `attribute vec3 color; attribute vec2 aT; varying vec3 vC,vP,vN; varying vec2 vUv; varying float vZ; uniform mat4 uShipInv; uniform float uTime,uPh,uReach; uniform vec2 uLean;
    void main(){ vec3 p=position; float t=aT.x; p.x+=(sin(uTime*3.1+uPh+aT.y+t*5.)*4.2+sin(uTime*1.7+aT.y*2.+t*3.)*3.)*t*(1.-.6*uReach); p.y+=cos(uTime*2.3+aT.y+t*4.)*1.5*t; p.xy+=uLean*t*t; p.x*=1.-.45*uReach*t;
    vec4 w=modelMatrix*vec4(p,1.); vP=(uShipInv*w).xyz; vZ=w.z; vN=mat3(uShipInv)*mat3(modelMatrix)*normal; vC=color; vUv=vec2(0.); gl_Position=projectionMatrix*viewMatrix*w; }`;
function t2RibMat() { return t2Mat({ uHot: { value: 0 }, uGlow: { value: new T.Vector3() }, map: { value: null }, uMap: { value: 0 }, uPh: { value: Math.random() * 9 }, uReach: { value: 0 }, uLean: { value: new T.Vector2() } }, T2_RIB_VS, T2_LIT_FS, { side: T.DoubleSide }); }

// A lung: smooth, lobed towards the spine, threaded with dark veins.
function t2Lung(r, side, base, vein, sq) {
    const q = new T.IcosahedronGeometry(r, 4), p = q.attributes.position, c = [], n = [];
    for (let i = 0; i < p.count; i++) {
        const d = t2V(p.getX(i), p.getY(i), p.getZ(i)).normalize(), w = t2VN(d.x * 2.1 + 7, d.y * 2.3 + d.z * 1.3 + 3);
        const k = r * (1 + (w - 0.5) * 0.16 - 0.14 * Math.max(0, -d.x * side) + 0.10 * Math.max(0, -d.y));
        p.setXYZ(i, d.x * k * sq[0], d.y * k * sq[1], d.z * k * sq[2]); n.push(d.x / sq[0], d.y / sq[1], d.z / sq[2]);
        const a = Math.abs(t2VN(d.x * 4.3 + 30, d.y * 4.3 + d.z * 3.3 + 8) - 0.5), b = Math.abs(t2VN(d.x * 6 + 60, d.y * 6 + d.z * 5 + 2) - 0.5), v = a < 0.06 ? 1 : b < 0.045 ? 0.55 : 0, m = 0.82 + 0.36 * w;
        for (let j = 0; j < 3; j++) c.push(t2Lerp(base[j] * m, vein[j], v));
    }
    q.setAttribute("color", new T.Float32BufferAttribute(c, 3)); q.setAttribute("normal", new T.Float32BufferAttribute(n, 3));
    return [q, null, true];
}
const T2_GEO = {};
function t2BuildCreatures() {
    const bone = [0.78, 0.62, 0.44], bone2 = [0.58, 0.42, 0.29], dk = [0.24, 0.10, 0.09];
    // Aircrab (approved sheet V3): two big sacs, a plated breastbone, a ringed windpipe, claws, ribbons.
    T2_GEO.sacL = t2Merge([t2Lung(12, -1, [0.86, 0.38, 0.36], [0.42, 0.05, 0.06], [1, 1.12, 0.92])]);
    T2_GEO.sacR = t2Merge([t2Lung(12, 1, [0.86, 0.38, 0.36], [0.42, 0.05, 0.06], [1, 1.12, 0.92])]);
    const b = [];
    for (let i = 0; i < 6; i++) { const w = 8.4 - Math.abs(i - 1.5) * 1.25; b.push(t2Box(0, 9 - i * 3.7, 9 - i * 0.35, w, 3.3, 5, i % 2 ? bone : bone.map(function (v) { return v * 0.88; }), 0, 0.14)); b.push(t2Box(0, 7.2 - i * 3.7, 8.6 - i * 0.35, w * 0.8, 0.7, 4.6, dk)); for (const s of [-1, 1]) if (i < 5) b.push(t2Box(s * (w * 0.5 + 2.2), 9 - i * 3.5, 8.3, 4.6, 1.3, 2, bone2, s * -0.5, 0, s * 0.5)); }
    let wx = 0, wy = 12; for (let i = 0; i < 6; i++) { const a = i * 0.16; b.push(t2Cyl(wx, wy, 5, 3.1 - i * 0.14, 3.1 - i * 0.14, 2, 7, i % 2 ? bone2 : bone, -a)); b.push(t2Cyl(wx, wy + 1.3, 5, 2.3, 2.3, 1, 6, dk, -a)); wx += Math.sin(a) * 2.6; wy += Math.cos(a) * 2.6; }
    b.push(t2Cyl(wx, wy, 5, 2.4, 3.3, 1.6, 7, dk, -1));
    for (const s of [-1, 1]) { b.push(t2Cyl(s * 4.6, -14, 9, 1.8, 2.3, 7, 5, bone, s * 0.5)); b.push(t2Cyl(s * 6.6, -19.5, 9.5, 1.3, 1.9, 7, 5, bone2, s * -0.25)); b.push(t2Cyl(s * 5, -25, 10, 0.15, 1.5, 7, 4, bone, s * -0.6)); b.push(t2Cyl(s * 7.3, -24.6, 10, 0.15, 1.1, 5.4, 4, bone, s * 0.15)); }
    T2_GEO.crabBone = t2Merge(b); T2_GEO.crabRib = t2Ribbons(8, 46, 5.2, 19, -9);
    // Airkrill: three magenta lobes, a crest, a whip of a tail.
    const mg = [0.72, 0.13, 0.42], mv = [0.28, 0.02, 0.20], k = [];
    const lobe = function (x, y, r, s) { const g = t2Lung(r, s, mg, mv, [1, 0.9, 0.9]); g[0].translate(x, y, 0); k.push(g); };
    lobe(-4, 0, 4.6, -1); lobe(4, 0, 4.6, 1); lobe(0, 3.6, 4.9, 1);
    for (let i = 0; i < 5; i++) k.push(t2Cyl(-4.8 + i * 2.4, 9 - Math.abs(i - 2) * 1.5, 0, 1.1, 0, 6.5 - Math.abs(i - 2), 4, [0.95, 0.55, 0.62], (2 - i) * 0.26));
    for (const s of [-1, 1]) k.push(t2Cyl(s * 2, -5, 3, 0.1, 1.1, 5, 4, bone, s * 0.35));
    T2_GEO.krill = t2Merge(k); T2_GEO.krillRib = t2Ribbons(4, 17, 2.2, 6, -3);
}
function t2NewCrab(ship) {
    const g = new T.Group(), flesh = t2Lit(), bone = t2Lit(), rib = t2RibMat();
    const L = new T.Mesh(T2_GEO.sacL, flesh), R = new T.Mesh(T2_GEO.sacR, flesh); g.add(L, R, new T.Mesh(T2_GEO.crabBone, bone), new T.Mesh(T2_GEO.crabRib, rib));
    const glow = t2Glow(0xffb030, 46, 0); glow.position.set(0, -2, 16); glow.material.depthTest = false; g.add(glow); ship.add(g);
    return { g: g, L: L, R: R, flesh: flesh, bone: bone, rib: rib, glow: glow };
}
function t2NewKrill(ship) {
    const g = new T.Group(), flesh = t2Lit(), rib = t2RibMat(); g.add(new T.Mesh(T2_GEO.krill, flesh), new T.Mesh(T2_GEO.krillRib, rib)); ship.add(g);
    return { g: g, flesh: flesh, rib: rib };
}
