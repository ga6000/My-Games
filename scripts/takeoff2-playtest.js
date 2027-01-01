#!/usr/bin/env node
// Takeoff 2: does a round run from launch to the end card, without errors?
// node scripts/takeoff2-playtest.js [--runs N] [--idle] [--shots DIR]   (bot, stepped by hand)
// node scripts/takeoff2-playtest.js --real                              (real keys and mouse, real time)
"use strict";
const path = require("path"), fs = require("fs"), { chromium } = require("playwright");
const A = process.argv.slice(2), opt = (k, d) => A.includes(k) ? A[A.indexOf(k) + 1] : d, runs = +opt("--runs", 1), shots = opt("--shots", null), idle = A.includes("--idle"), real = A.includes("--real");
(async () => {
    const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
    const p = await b.newPage({ viewport: { width: 1280, height: 720 } }), err = [];
    p.on("pageerror", e => err.push(e.stack)); p.on("console", m => { if (m.type() === "error" || (/WebGL|shader/i.test(m.text()) && !/GPU stall/.test(m.text()))) err.push(m.text()); });
    if (!real) await p.addInitScript(() => { window.T2_TEST = 1; });
    await p.goto("file://" + path.resolve(__dirname, "../takeoff/takeoff-2.html")); await p.waitForFunction("t2Ready", null, { timeout: 60000 });
    if (shots) fs.mkdirSync(shots, { recursive: true });
    const shot = async n => { if (!shots) return; await p.evaluate(() => { for (let i = 0; i < 40; i++) t2View(1 / 60); t2Draw(1 / 60); }); await p.screenshot({ path: path.join(shots, n + ".png") }); };
    if (real) {
        const st = () => p.evaluate(() => ({ ph: t2Phase, pt: +t2PT.toFixed(1), x: Math.round(t2P.x), y: Math.round(t2P.y), bolts: t2Bolts.length, ten: t2Ten.map(t => [t.s.id, t.st, +t.strain.toFixed(2), Math.round(t.hp)]), saved: t2Saved }));
        console.log("title", await st()); await p.mouse.click(640, 300); await p.waitForFunction("t2Phase==='play'", null, { timeout: 90000 }); console.log("play", await st());
        await p.keyboard.down("d"); await p.waitForTimeout(2500); await p.keyboard.up("d"); console.log("held D", await st());
        await p.waitForFunction("t2Ten.some(t=>t.st==='hold')", null, { timeout: 120000 });
        for (let i = 0; i < 60; i++) { const q = await p.evaluate(() => { const t = t2Ten.find(t => t.st === "hold"); return t ? Object.assign(t2Screen(t.sx, t.sy), { dx: t.sx - t2P.x }) : null; }); if (!q) break; for (const [k, on] of [["d", q.dx > 260], ["a", q.dx < -260]]) on ? await p.keyboard.down(k) : await p.keyboard.up(k); await p.mouse.move(Math.max(5, Math.min(1275, q.x)), Math.max(5, Math.min(715, q.y))); if (i === 0) await p.mouse.down(); await p.waitForTimeout(250); }
        await p.mouse.up(); console.log("after firing", await st()); await p.screenshot({ path: "/tmp/real.png" });
    } else for (let r = 0; r < runs; r++) {
        if (r === 0) await shot("00-title"); await p.evaluate(() => t2Reset()); const seen = {}; let t = 0, s;
        for (; t < 400; t += 0.5) {
            s = await p.evaluate(idle => {
                for (let i = 0; i < 30; i++) { if (!idle && t2Phase === "play") {
                    const P = t2P; let g = null, w = -1; for (const q of t2Ten) if (q.st === "hold" && q.strain > w) { w = q.strain; g = { x: q.sx, y: q.sy }; }
                    const near = t2Crab.find(c => Math.hypot(c.x - P.x, c.y - P.y) < 130); const kr = t2Krill.find(k => k.st === "gnaw"); if (!g && kr) g = kr; if (near && near.puff < .5) g = near; if (!g) g = { x: 430, y: 150 };
                    const dx = g.x - P.x; t2Keys.d = dx > 190; t2Keys.a = dx < -190; t2Keys.w = P.y < Math.min(200, g.y - 10); t2Keys.s = P.y > g.y + 60; t2Keys[" "] = Math.abs(dx) > 400; if (near && near.puff > .5) { t2Keys.a = near.x > P.x; t2Keys.d = !t2Keys.a; }
                    for (const t of t2Ten) t2Shape(t); t2Mouse.wx = g.x + (Math.random() - .5) * 26; t2Mouse.wy = g.y + (Math.random() - .5) * 26; t2Mouse.down = Math.abs(dx) < 420; } t2Update(1 / 60); if (idle) for (const t of t2Ten) t2Shape(t); }
                return { ph: t2Phase, pt: t2PT, prog: t2Prog, alive: t2Alive().map(s => s.id).join(), ten: t2Ten.map(t => [t.st, t.strain]), crab: t2Crab.map(c => c.puff), krill: t2Krill.length, saved: t2Saved, kills: t2Kills };
            }, idle);
            if (shots && r === 0) for (const [n, ok] of [["01-intro", s.ph === "intro" && s.pt > 1], ["02-launch", s.ph === "play"], ["03-latch", s.ten.some(q => q[0] === "hold" && q[1] > .03)], ["04-strain", s.ten.some(q => q[0] === "hold" && q[1] > .7)], ["05-tear", s.ten.some(q => q[0] === "tear")], ["06-crabfull", s.crab.some(c => c > .9)], ["07-crabsoft", s.crab.some(c => c < .1)], ["08-krill", s.krill > 5 && s.prog > .25], ["09-late", s.prog > .85], ["10-end1", /win|lose/.test(s.ph) && s.pt > 1.5], ["11-card", /win|lose/.test(s.ph) && s.pt > 5]]) if (ok && !seen[n]) { seen[n] = 1; await shot(n); }
            if (/win|lose/.test(s.ph) && s.pt > 5.5) break;
        }
        console.log("run " + (r + 1), t.toFixed(0) + "s", JSON.stringify({ end: s.ph, prog: +s.prog.toFixed(2), alive: s.alive, saved: s.saved, kills: s.kills })); if (!/win|lose/.test(s.ph)) err.push("run never ended");
    }
    await b.close(); if (err.length) { console.log("ERRORS\n" + [...new Set(err)].slice(0, 6).join("\n").slice(0, 4000)); process.exit(1); } console.log("no errors");
})();
