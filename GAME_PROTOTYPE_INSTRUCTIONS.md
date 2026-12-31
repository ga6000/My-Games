# Game Prototype Instructions

How to spec, build, and integrate a new game in this repo. `CLAUDE.md` at the repo root has the
short working rules for every pass; this file has the detail. Per-game status and open technical debt
are in `PROJECT_MEMORY.md`. This file states what is true now: replace a line that has gone out of
date, don't strike it through (git keeps the history).

---

## 1. Hard constraints (do not violate)

- **`file://` compatibility is required.** Games must run via double-click, no server, no
  build step. Classic `<script>` tags, not real ES modules — **with one accepted exception**:
  a game that wants Firestore leaderboard integration must load `firebase-config.js` via
  `<script type="module">`, which `file://` refuses to load. The game should still degrade
  gracefully (everything else on the page works; only the score-submission piece silently
  no-ops) when opened locally instead of served over http(s). See `PROJECT_MEMORY.md` →
  Technical Debt for the full note.
- **Color/identity is name-hash based (djb2-style), never session-ID based**, so it survives
  reconnects and matches across the hub and every game. The server's answer wins at runtime
  (`MP.selfColor`). The only client fallback is `shared/identity.js` (`IDENTITY.colorFromName`), for
  a double-clicked `file://` game with no server. `node scripts/check-identity-parity.js` proves the
  two agree. **Never write a name-to-colour function anywhere else.**
- **All timers go through `trackTimeout`/`trackInterval`; all listeners through one
  `AbortController`**, so a game's teardown (however it's eventually triggered) can fully clean
  up. No current game is embedded/torn down dynamically yet (see §2), but write new games this
  way regardless — it's cheap to do up front and expensive to retrofit.
- **Every hub game has player movement, sound effects, animation, and its own music loop**
  (Ry, 2026-11-16). The loops share one theme (instrumentation, key, tempo family) so the hub
  sounds like one album, while each stays catchy on its own.
- **Every hub game opens with a skippable chapter crawl** (Star Wars style rolling text, or 8-bit
  slides) that places it in the hub story (Ry, 2026-11-16). The text lives in the story doc, not
  in the game.
- **No controller or couch (same-screen) work for now** (Ry, 2026-11-16, trimmed as scope creep).
  Don't add gamepad input or shared-screen play to a game. Zombie's existing pad support stays
  as it is but isn't a pattern to copy.

---

## 2. How games are structured

- **One game = one top-level folder at the repo root**, folder name matching the game's slug
  (`javelin-battle/`, `gyro-space/`, etc.), containing that game's `.html` file under its
  original filename plus any assets it owns (audio, images). Not `games/<name>/index.html` —
  that's a different project's convention.
- **Every active game is split into classic-script files**, named with a short prefix
  (`zombie/zombie-*.js`, `gyro-space/st-*.js`, `desert-code-racer/dc-*.js`), and so is the hub
  (`hub/*.js`). Several shelved games under `under-development/` are still single-file.

  **Two rules for splitting a file:**
  1. **Cut in strict source order and reorder nothing.** Load-time statements are often scattered
     through a file rather than gathered at the end, and preserving the sequence is what makes a
     split safe without hoisting anything.
  2. **A split file needs its own `"use strict"` if the original had one.** The directive is
     scoped per file, so omitting it silently drops every file but the first into sloppy mode.

  Run `node scripts/check-global-collisions.js` from the repo root before calling a split done —
  it flags duplicate top-level identifiers across every script that loads on the same page.
- **The hub opens each game as a separate full page**, not an embed. Tiles are votes: the hub
  navigates to the game when the room's ready-check launches it, or from a solo button when the
  server is unreachable (`HUB_LOBBY_PLAN.md` §9).
- **Write new games to the `window.GameInstance` contract**
  (`init`/`start`/`pause`/`resume`/`destroy`/`getState`). The hub doesn't call `destroy()` today,
  but it is cheap up front and expensive to retrofit. `cliff-run/cr-core.js` is an example.
- **Shared infrastructure lives at the repo root**, not nested under a game: `firebase-config.js`
  (Firestore config, imported by any game wanting leaderboard integration — use `../firebase-config.js`
  from inside a game's own folder), `leaderboard.html`, `index.html`.

---

## 3. Multiplayer (when a game's "Multiplayer goal" is Yes)

Reference implementation: `gyro-space/space-tracer.html` + `gyro-space-server-main/server.js`
(a separate repo, deployed to Render, connected at `wss://my-games-faxi.onrender.com`).

**Pattern:**
- Client connects with `new WebSocket(SERVER_URL)`, sends `{type: "join-room", room, name, color}`
  on open. `room` defaults to `"public"` if the player left it blank.
- Server tracks rooms as `Map<roomCode, Map<playerId, {socket, player}>>`, created on first join
  and deleted when empty. It broadcasts `join`/`leave`/`players`(snapshot) to the room.
- Per-game live state (position, score, etc.) rides on top of that same room connection with
  whatever message types the game needs (`update`, `score-update`, etc. — see `server.js` for
  Gyro Space's actual message set). **Score/kill attribution in Gyro Space is
  victim-reported and trivially spoofable by a modified client** — accepted as fine for a
  3-10 person friend group; don't treat it as a bug to fix, it's a deliberate scope call
  documented in `server.js`'s own comments.
- Final score persistence (if the game wants a leaderboard) goes to Firestore directly from the
  client at game-end — the WebSocket server is for live coordination only, not persistence.

Take colour and identity from `shared/mp-core.js` and `shared/identity.js` (§1). Don't copy a hash
into the game.

**Concurrency note:** Render's free tier is what this project runs on. It's fine for a
3-10 person friend group; don't design for larger scale than that without discussing it first.

---

### 3a. Party sessions (added 2026-11-13)

A game joins hub party sessions (`HUB_1_0_PLAN.md` Phase 7) by doing four things. Wired
games each keep them in one file (`zombie-party.js`, `st-party.js`, `fp-party.js` and others); copy
the nearest one.

1. **Load the shared modules** after `mp-core.js`: `shared/hubscore.js`, `shared/party.js`,
   `shared/bootflow.js`. One global each (`HUBSCORE`, `PARTY`, `BOOTFLOW`).
2. **Report the round.** `PARTY.live(score)` now and then while playing, and
   `PARTY.finish({ score, cleared })` once when this player's round ends. Outside a session both
   do nothing and `finish()` returns false, so the game's own game-over flow is untouched. After
   `finish()` returns true, do not restart: the result card takes the group back to the hub.
3. **End the round on a count, not a clock** (`SCOPE_RULES.md` rule 0): rounds, sites, levels or
   waves, then a win or a loss. If it runs long, trim the count. Don't use `PARTY.timeLeft` in a
   new game. RD Arena, Space Tracer and Glass City Escape still run on it from before this rule.
4. **Score on the hub scale and toast it** (`AESTHETIC_GUIDE.md` §4.13), and boot through
   `BOOTFLOW` (§4.8).

Then add `party: true` to the game's entry in `hub/hub-core.js`, and place it on the story path
in `hub/hub-party.js`. Test with `node scripts/party-session-playtest.js <game>`.

## 4. Mobile & performance

No formal performance budget has been measured for any game in this repo — the generic targets
this document used to state (5000 particles desktop, 30fps mobile, etc.) were invented for a
different project, not measured here. If you need a real number, profile the actual game in
DevTools rather than assuming a target.

**What is known and real:**
- Most games in this repo are marked "Stable on mobile: No" in `Game dev tracking.xlsx` — mobile
  is a known weak spot across the roster, not a solved problem to build on top of by default.
- Gyro Space has a known mobile audio-freezing bug (top current priority to fix — see
  `PROJECT_MEMORY.md`).
- Audio playback requires a user gesture on mobile browsers; don't autoplay on load.

---

## 5. Firestore integration (only for games that want leaderboard support)

```javascript
import { firebaseConfig } from "../firebase-config.js"; // adjust ../ depth to the game's folder
```

See `gyro-space/space-tracer.html` and `leaderboard.html` for the real, working import and
usage pattern — copy their approach rather than inventing a new one. Remember: this requires
`<script type="module">`, so it only actually submits scores when the page is served over
http(s) (GitHub Pages in production; a local static server for testing — plain double-click
`file://` won't submit, per the hard-constraints note above).

---

## 6. Testing checklist

**Play it like a person first.** Bots and headless runs prove a game runs, not that it plays.

- [ ] Name the first one to three things a player will do ("build a box", "jump the barricade at full
  speed"). Do each one with real mouse or key input, not a bot or a spawned state.
- [ ] Check motion at two different frame rates: nothing may speed up, slow down or drift.
- [ ] The look was approved from a still or screenshot before the full build or restyle.
- [ ] In the reply, say what was tested, and list what no person has played yet.
- [ ] It is done: merged to main, pushed, and playable on Ry's laptop, with the launch link in the
  reply. If the laptop can't be reached, the reply opens with that and the one step left.

**Then the technical checks.**

- [ ] Opens via double-click (`file://`) and is playable (Firestore submission may no-op — that's expected, not a bug)
- [ ] If multiplayer: join-room works, identity/color matches the hub, survives a reconnect
- [ ] Listed in `hub/hub-core.js`, if it's meant to be hub-visible
- [ ] `node scripts/check-global-collisions.js` passes (once the game has more than one local script file)
- [ ] Status recorded in `Game dev tracking.xlsx`
- [ ] **Removed means removed.** When something leaves the world (killed, shed, burst, scrapped), find
  every system that reads it (`grep` its fields: radius, position, `hp`, list membership), not only
  the draw call: collisions, bounces, push-outs, maps and radar. A flag that only the draw code reads
  does not remove anything. Then test the removal by *touching* it: headless, move the player and a
  shot into where it was and check nothing collides, bounces or shows on a map. (Gyro Fleet
  2026-11-18: a freed satellite's growth stopped drawing but stayed solid and stayed on the site map.)
- [ ] On the hub board: reports a score through `shared/party.js` (`PARTY.live`, `PARTY.finish`), alone or in a room, so a Free Play run reaches the leaderboard (Ry, 2026-11-14)
- [ ] Loads `shared/party.js`, which gives it the shared Esc menu (RESUME / BACK TO BOARD) when opened from the hub; the game binds nothing else to Esc there
- [ ] Text names things and stops: no instructions a player would learn in ten seconds of play, no specifics on cards (`AESTHETIC_GUIDE.md`, "Hub text says less")
- [ ] A player shown as a person is drawn from `shared/crew.js`, so the six read the same in every game
- [ ] Says "Story" for the chained mode and "Free Play" for single games; "party" only ever means the group of players
- [ ] Passes once with reduced motion on (Playwright `reducedMotion: "reduce"`): nothing may depend on an animation to become visible

---

## 7. Updating this document

Add to it when:
- A repeated architectural issue shows up across games (record it in `PROJECT_MEMORY.md`'s
  Recurring Technical Challenges section, then summarize the prevention step here)
- The server (`gyro-space-server-main/server.js`) gains a new message type other games should
  reuse
- A real, measured performance number replaces a guess

Track per-game history and decisions in `PROJECT_MEMORY.md`. Use `GAME_POSTMORTEM_TEMPLATE.md`
when a game reaches a stable, shipped state worth writing up.

<!-- doc-sync: 91954134 | 2026-12-31 -->
