// Takeoff 2: sound. All made here, nothing loaded. Starts on the first click.
"use strict";
let t2AC = null, t2Out = null, t2Noise = null, t2Eng = null, t2Str = null; const t2Last = {};
function t2SfxStart() {
    if (t2AC || window.T2_TEST === 1) return;
    const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
    t2AC = new AC(); t2Out = t2AC.createGain(); t2Out.gain.value = 0.5; const cmp = t2AC.createDynamicsCompressor(); t2Out.connect(cmp); cmp.connect(t2AC.destination);
    t2Noise = t2AC.createBuffer(1, t2AC.sampleRate * 2, t2AC.sampleRate); const d = t2Noise.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    const loop = function (f, q, type) { const s = t2AC.createBufferSource(); s.buffer = t2Noise; s.loop = true; const b = t2AC.createBiquadFilter(); b.type = type; b.frequency.value = f; b.Q.value = q; const g = t2AC.createGain(); g.gain.value = 0; s.connect(b); b.connect(g); g.connect(t2Out); s.start(); return { f: b, g: g }; };
    t2Eng = loop(110, 0.8, "lowpass"); t2Str = loop(300, 14, "bandpass");
}
function t2Tone(type, f0, f1, len, vol, when) { const t = t2AC.currentTime + (when || 0), o = t2AC.createOscillator(), g = t2AC.createGain(); o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + len); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0008, t + len); o.connect(g); g.connect(t2Out); o.start(t); o.stop(t + len); }
function t2Hiss(f0, f1, len, vol, q) { const t = t2AC.currentTime, s = t2AC.createBufferSource(), b = t2AC.createBiquadFilter(), g = t2AC.createGain(); s.buffer = t2Noise; b.type = "bandpass"; b.Q.value = q || 0.8; b.frequency.setValueAtTime(f0, t); b.frequency.exponentialRampToValueAtTime(Math.max(30, f1), t + len); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0008, t + len); s.connect(b); b.connect(g); g.connect(t2Out); s.start(t, Math.random()); s.stop(t + len); }
function t2Sfx(n) {
    if (!t2AC) return; const now = t2AC.currentTime, gap = { shot: 0.05, turret: 0.07, phx: 0.05, hit: 0.05, ping: 0.06, gnaw: 0.25 }[n] || 0; if (gap && now - (t2Last[n] || 0) < gap) return; t2Last[n] = now;
    if (n === "shot") { t2Tone("square", 880, 180, 0.09, 0.07); t2Hiss(3000, 900, 0.06, 0.08); }
    else if (n === "turret") t2Tone("square", 420, 110, 0.12, 0.05);
    else if (n === "phx") t2Hiss(1500, 700, 0.05, 0.10);
    else if (n === "hit") t2Hiss(700, 200, 0.10, 0.20);
    else if (n === "ping") t2Tone("triangle", 2100, 1500, 0.08, 0.10);
    else if (n === "gnaw") t2Hiss(1900, 1200, 0.09, 0.07, 5);
    else if (n === "pop") { t2Hiss(900, 120, 0.22, 0.35); t2Tone("sine", 300, 60, 0.2, 0.2); }
    else if (n === "latch") { t2Tone("sine", 95, 32, 0.9, 0.7); t2Tone("sawtooth", 70, 45, 1.1, 0.16); t2Hiss(400, 90, 0.5, 0.4); }
    else if (n === "snap") { t2Hiss(1400, 90, 0.7, 0.7); t2Tone("sine", 240, 35, 0.6, 0.5); [523, 659, 784].forEach(function (f, i) { t2Tone("triangle", f, f, 0.25, 0.12, 0.12 + i * 0.07); }); }
    else if (n === "tear") { t2Hiss(2600, 300, 1.1, 0.6, 3); t2Tone("sine", 120, 24, 1.4, 0.9); t2Hiss(300, 40, 1.4, 0.8); [392, 330, 262].forEach(function (f, i) { t2Tone("square", f, f, 0.2, 0.05, 0.3 + i * 0.16); }); }
    else if (n === "boom") { t2Hiss(700, 50, 0.8, 0.8); t2Tone("sine", 130, 28, 0.7, 0.6); }
    else if (n === "hurt") { t2Tone("sawtooth", 220, 60, 0.25, 0.25); t2Hiss(1200, 200, 0.2, 0.3); }
    else if (n === "win") [392, 523, 659, 784, 1046].forEach(function (f, i) { t2Tone("triangle", f, f, 0.9, 0.16, i * 0.14); });
}
// rumble of the ship, and the groan of the worst-strained part rising in pitch
function t2SfxFrame(power, strain) { if (!t2AC) return; const t = t2AC.currentTime; t2Eng.g.gain.setTargetAtTime(0.10 + 0.20 * power, t, 0.3); t2Eng.f.frequency.setTargetAtTime(70 + 70 * power, t, 0.3); t2Str.g.gain.setTargetAtTime(strain > 0.05 ? 0.15 + strain * 0.55 : 0, t, 0.15); t2Str.f.frequency.setTargetAtTime(160 + strain * strain * 620 + Math.sin(t * 9) * 20 * strain, t, 0.1); }
