// Takeoff 2: the little that is drawn on top. The ship in outline with its five systems, arrows
// to trouble you can't see (only while the dish is up), a pixel crosshair. No words in play.
"use strict";
const t2HC = document.getElementById("t2Hud"), t2HX = t2HC.getContext("2d");
function t2Icon(c, id, x, y, s, col) {
    c.save(); c.translate(x, y); c.scale(s, s); c.fillStyle = c.strokeStyle = col; c.lineWidth = 2;
    const r = function (a, b, w, h) { c.fillRect(a, b, w, h); };
    if (id === "vent") { r(-7, -2, 4, 8); r(-2, -6, 4, 12); r(3, -2, 4, 8); }
    else if (id === "blaster") { r(-5, 0, 9, 6); c.save(); c.rotate(-0.5); r(-1, -5, 11, 2); r(-1, -1, 11, 2); c.restore(); }
    else if (id === "dish") { c.beginPath(); c.arc(1, -3, 7, 0.4, 2.9); c.fill(); r(-1, 1, 2, 6); r(2, -7, 2, 4); }
    else if (id === "shield") { c.beginPath(); c.moveTo(0, -7); c.lineTo(6, -4); c.lineTo(5, 2); c.lineTo(0, 7); c.lineTo(-5, 2); c.lineTo(-6, -4); c.closePath(); c.fill(); }
    else { r(-5, -7, 6, 9); r(-7, 2, 10, 4); r(1, -2, 8, 1.4); r(1, 0.4, 8, 1.4); }
    c.restore();
}
function t2SysCol(s) { if (!s.alive) return "#3a2a2c"; const w = Math.max(s.strain, 1 - s.hp / 100); if (w < 0.03) return "#6fe6ff"; const on = Math.sin(t2Time * (6 + w * 16)) > -0.2; return w > 0.6 ? (on ? "#ff3b2a" : "#7a1710") : on ? "#ffc23a" : "#7a5a1a"; }
function t2DrawHud() {
    const W = t2HC.width = innerWidth, H = t2HC.height = innerHeight, c = t2HX, u = Math.max(1, Math.round(H / 360)); c.clearRect(0, 0, W, H); c.textAlign = "center"; c.imageSmoothingEnabled = false;
    if (t2Phase === "title") {
        c.fillStyle = "rgba(8,3,6,.35)"; c.fillRect(0, 0, W, H); c.fillStyle = "#fff0d8"; c.font = "bold " + 44 * u + "px monospace"; c.fillText("TAKEOFF", W / 2, H * 0.34);
        c.font = 11 * u + "px monospace"; c.fillStyle = "#f1c48a"; c.fillText("WASD  fly      MOUSE  aim and fire      SPACE  boost", W / 2, H * 0.44); if (Math.sin(t2Time * 4) > -0.3) { c.fillStyle = "#6fe6ff"; c.fillText("click to launch", W / 2, H * 0.53); }
    }
    if (t2Phase === "play" || t2Phase === "win" || t2Phase === "lose") {
        // the ship, tail to nose
        const big = t2Phase !== "play" && t2PT > 3.4, k = big ? 2 : 1, w = 250 * u * k, x0 = W / 2 - w / 2, y = big ? H * 0.47 : 25 * u, X = function (x) { return x0 + (x + 1060) / 2720 * w; };
        if (big) { c.fillStyle = "rgba(8,3,6,.45)"; c.fillRect(0, 0, W, H); }
        c.fillStyle = "rgba(20,10,14,.72)"; c.strokeStyle = "rgba(241,229,214,.55)"; c.lineWidth = u; c.beginPath(); c.moveTo(X(-1060), y); c.lineTo(X(1160), y); c.lineTo(X(1660), y + 3 * u * k); c.lineTo(X(1160), y + 10 * u * k); c.lineTo(X(-1060), y + 10 * u * k); c.closePath(); c.fill(); c.stroke();
        for (const s of t2S) t2Icon(c, s.id, X(s.x), y - 9 * u * k, u * k * 0.95, t2SysCol(s));
        if (!big && t2P.dead <= 0) { c.fillStyle = "#fff"; c.fillRect(X(t2P.x) - u, y - 20 * u - t2Cl(t2P.y, 0, 300) * 0.02 * u, 2 * u, 3 * u); }
        // how far to the hole: a thread of light with the ship climbing it
        if (!big) { const tx = W - 14 * u, t0 = H * 0.22, t1 = H * 0.8; c.fillStyle = "rgba(241,229,214,.22)"; c.fillRect(tx, t0, u, t1 - t0); c.fillStyle = "#6fe6ff"; c.beginPath(); c.arc(tx + u / 2, t0, 4 * u, 0, 7); c.fill(); const py = t2Lerp(t1, t0, t2Prog); c.fillStyle = "#fff0d8"; c.beginPath(); c.moveTo(tx - 4 * u, py + 3 * u); c.lineTo(tx + u / 2, py - 4 * u); c.lineTo(tx + 5 * u, py + 3 * u); c.fill(); }
        if (big) { c.fillStyle = t2Phase === "win" ? "#6fe6ff" : "#ff5a3a"; c.font = "bold " + 22 * u + "px monospace"; c.fillText(t2Phase === "win" ? "ORBIT" : "LOST", W / 2, H * 0.27); c.font = 10 * u + "px monospace"; c.fillStyle = "#f1e5d6"; c.fillText(t2Saved + " tendrils cut     " + t2Kills + " killed", W / 2, H * 0.65); if (t2PT > 4.4) c.fillText("click to fly again", W / 2, H * 0.72); }
    }
    if (t2Phase === "play") {
        if (t2Has("dish")) for (const s of t2S) { if (!s.alive || (!s.grip && s.gnaw < 1)) continue; const p = t2Screen(s.x, 30); if (p.x > 30 * u && p.x < W - 30 * u) continue; const x = p.x < 0 ? 24 * u : W - 34 * u, y = t2Cl(p.y, H * 0.2, H * 0.78), col = t2SysCol(s), d = p.x < 0 ? -1 : 1; t2Icon(c, s.id, x, y, u * 1.3, col); c.fillStyle = col; c.beginPath(); c.moveTo(x + d * 18 * u, y); c.lineTo(x + d * 12 * u, y - 5 * u); c.lineTo(x + d * 12 * u, y + 5 * u); c.fill(); }
        if (t2P.dead <= 0 && t2P.fuel < 0.98) { const p = t2Screen(t2P.x, t2P.y); c.fillStyle = "rgba(0,0,0,.5)"; c.fillRect(p.x - 12 * u, p.y + 15 * u, 24 * u, 2 * u); c.fillStyle = "#6fe6ff"; c.fillRect(p.x - 12 * u, p.y + 15 * u, 24 * u * t2P.fuel, 2 * u); }
        if (t2P.hurt > 0.7) { c.fillStyle = "rgba(255,40,20," + (t2P.hurt - 0.7) * 0.7 + ")"; c.fillRect(0, 0, W, H); }
    }
    const mx = t2Mouse.x, my = t2Mouse.y; c.fillStyle = "#fff0d8"; for (const q of [[-7, 0, 4, 1], [4, 0, 4, 1], [0, -7, 1, 4], [0, 4, 1, 4]]) c.fillRect(mx + q[0] * u, my + q[1] * u, q[2] * u, q[3] * u);
}
