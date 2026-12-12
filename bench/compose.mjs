// Mac CI benchmark video: the real terminal logs of one race (push, then one watcher per runner, recorded at the
// same time) and a closing card whose numbers are read from results.json.
//   node compose.mjs <push.jsonl> <left.jsonl> <right.jsonl> <results.json> <out.mp4> [tall]
// The race plays at one constant speed for both sides, and the frame says how fast.
import { createRequire } from 'module'
import { spawn } from 'child_process'
import fs from 'fs'
import path from 'path'
import { fileURLToPath } from 'url'
const require = createRequire(process.env.PW_DIR + '/')
const { chromium } = require('playwright')
const here = path.dirname(fileURLToPath(import.meta.url))
const [pushF, leftF, rightF, resF, out, tallArg] = process.argv.slice(2)
const tall = tallArg === 'tall', W = tall ? 1080 : 1920, H = tall ? 1350 : 1080, FPS = 30
const load = f => { const l = fs.readFileSync(f, 'utf8').trim().split('\n').map(x => JSON.parse(x)); const M = {}; for (const e of l.slice(1)) if (e.mark) M[e.mark] = e.t; return { hdr: l[0], ev: l.slice(1), M } }
const P = load(pushF), A = load(leftF), B = load(rightF), R = JSON.parse(fs.readFileSync(resF))
const S = R.summary, a = S['instabox-macos'], b = S['macos-26'], al = S['instabox-macos-large'], bl = S['macos-26-xlarge']
const pct = (x, y) => (y - x) / y * 100
const dur = x => { const s = Math.round(x); return `${Math.floor(s / 60)}m ${String(s % 60).padStart(2, '0')}s` }
const usd = x => '$' + x.toFixed(x < 1 ? 3 : 2)
const word = (p, good, bad) => `${Math.abs(p).toFixed(0)}% ${p >= 0 ? good : bad}`
const fast = pct(a.wall_median_s, b.wall_median_s), cheap = pct(a.cost_per_run_usd, b.cost_per_run_usd)
// InstaBox billed 2 minutes for each standard run (checked against the workspace's usage); one minute more is the upper bound shown
const aHi = a.cost_per_run_usd + a.price_per_min, cheapLo = pct(aHi, b.cost_per_run_usd), fastL = pct(al.wall_median_s, bl.wall_median_s)
const card = {
  title: 'Same iOS job, same commit', sub: `${a.runs} runs on each runner, one at a time · measured ${R.rows[0].created_at.slice(0, 10)}`,
  cols: [
    { name: 'instabox-macos', hw: `InstaBox · 6 vCPU, 8 GiB · $${a.price_per_min.toFixed(2)} a minute`, best: fast >= 0 && cheap >= 0,
      rows: [['Median run', dur(a.wall_median_s)], ['Cost per run', `$${a.cost_per_run_usd.toFixed(2)}–$${aHi.toFixed(2)}`], ['1,000 runs', `$${a.cost_per_1000_runs_usd.toFixed(0)}–$${(aHi * 1000).toFixed(0)}`], ['Wait for a machine', a.queue_median_s.toFixed(0) + ' s']] },
    { name: 'macos-26', hw: `GitHub-hosted · 3 cores, 7 GiB · $${b.price_per_min.toFixed(3)} a minute`, best: fast < 0 && cheap < 0,
      rows: [['Median run', dur(b.wall_median_s)], ['Cost per run', usd(b.cost_per_run_usd)], ['1,000 runs', '$' + b.cost_per_1000_runs_usd.toFixed(0)], ['Wait for a machine', b.queue_median_s.toFixed(0) + ' s']] }],
  verdict: `InstaBox: ${word(fast, 'faster', 'slower')}, ${cheapLo.toFixed(0)}–${cheap.toFixed(0)}% cheaper`,
  pair2: al && bl ? `Larger machines, speed only: instabox-macos-large ${dur(al.wall_median_s)} · macos-26-xlarge ${dur(bl.wall_median_s)} (${word(fastL, 'faster', 'slower')})` : '',
  foot: 'Xcode 26.6, iPhone 17 simulator: resolve 5 Swift packages, build, 23 tests. Medians of all runs. GitHub cost: job time rounded up to the minute × its price. InstaBox billed 2 minutes for each of these runs ($0.08); a run that reaches a third minute is $0.12.<br>Prices: docs.github.com/billing/reference/actions-runner-pricing and instabox.sh/docs (Pricing, CI), read 2026-12-12.' }
const fsz = tall ? 22 : 22
const cfg = { W, H, tall, card, terms: [
  { rows: P.hdr.rows, cols: P.hdr.cols, fs: 20, title: 'mac-runner-bench — zsh' },
  { rows: A.hdr.rows + 3, cols: A.hdr.cols, fs: fsz, title: `InstaBox · instabox-macos · $${a.price_per_min.toFixed(2)} a minute` },
  { rows: B.hdr.rows + 3, cols: B.hdr.cols, fs: fsz, title: `GitHub-hosted · macos-26 · $${b.price_per_min.toFixed(3)} a minute` }] }
const browser = await chromium.launch()
const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 })
await page.goto(`file://${here}/compose.html`)
const sz = await page.evaluate(c => window.setup(c), cfg)
// timeline
const T_PUSH = 3.0, T_RACE = 11.0, T_HOLD = 1.2, T_CARD = 5.5
const pushK = [[0, P.M.type1 - 0.2], [0.2, P.M.type1], [1.1, P.M.enter1], [1.25, P.M.done1], [1.45, P.M.type2], [1.75, P.M.enter2], [2.6, P.M.done2], [T_PUSH, P.M.done2 + 0.3]]
const at = (K, t) => { for (let i = 1; i < K.length; i++) if (t <= K[i][0]) { const [x, rx] = K[i - 1], [y, ry] = K[i]; return rx + (ry - rx) * (t - x) / (y - x) } return K[K.length - 1][1] }
// the race: wall clock from the first watcher's Enter to the slower one's last line, at one constant speed
const w0 = Math.min(A.hdr.t0 + A.M.enter1, B.hdr.t0 + B.M.enter1), w1 = Math.max(A.hdr.t0 + A.M.done1, B.hdr.t0 + B.M.done1)
const SPEED = (w1 - w0) / T_RACE
console.log(`race: ${(w1 - w0).toFixed(1)} s of real time in ${T_RACE} s of video = ${SPEED.toFixed(1)}x`)
const END = T_PUSH + T_RACE + T_HOLD + T_CARD, n = Math.ceil(END * FPS)
const ff = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', String(FPS), '-c:v', 'png', '-i', '-',
  '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', '-r', String(FPS), out], { stdio: ['pipe', 'inherit', 'inherit'] })
const ease = x => { x = Math.min(1, Math.max(0, x)); return x * x * (3 - 2 * x) }
const feedUpTo = async (i, L, k, t) => { let s = ''; while (k < L.ev.length && L.ev[k].t <= t) { if (L.ev[k].d) s += L.ev[k].d; k++ } if (s) await page.evaluate(([i, s]) => window.feed(i, s), [i, s]); return k }
// unseen: what each terminal printed before its take starts (the cd and clear)
let kp = await feedUpTo(0, P, 0, P.M.type1 - 0.2), ka = await feedUpTo(1, A, 0, A.M.type1 - 0.05), kb = await feedUpTo(2, B, 0, B.M.type1 - 0.05)
// the watchers' commands are typed before the race starts; show them already typed when the windows appear
ka = await feedUpTo(1, A, ka, A.M.enter1 - 0.01); kb = await feedUpTo(2, B, kb, B.M.enter1 - 0.01)
const s0 = Math.min((W - 80) / sz[0].w, 1.4)
const sR = tall ? Math.min((W - 60) / sz[1].w, (H - 150) / 2 / sz[1].h) : Math.min((W - 90) / 2 / sz[1].w, (H - 190) / sz[1].h)
for (let i = 0; i < n; i++) {
  const now = i / FPS
  kp = await feedUpTo(0, P, kp, at(pushK, Math.min(now, T_PUSH)))
  const rt = now - T_PUSH, wall = w0 + Math.min(Math.max(rt, 0), T_RACE) * SPEED
  // each watcher is shown up to its own last line; the shell prompt that follows it is not part of the race
  if (rt >= 0) { ka = await feedUpTo(1, A, ka, Math.min(wall - A.hdr.t0, A.M.done1)); kb = await feedUpTo(2, B, kb, Math.min(wall - B.hdr.t0, B.M.done1)) }
  const inR = ease((now - T_PUSH + 0.35) / 0.35), outR = ease((now - (T_PUSH + T_RACE + T_HOLD)) / 0.4)
  const wins = [{ x: (W - sz[0].w * s0) / 2, y: (H - sz[0].h * s0) / 2 - 40 * inR, s: s0, o: 1 - inR }]
  if (tall) { const x = (W - sz[1].w * sR) / 2, gap = (H - 110 - 2 * sz[1].h * sR) / 3
    wins.push({ x, y: gap, s: sR, o: inR * (1 - outR) }, { x, y: 2 * gap + sz[1].h * sR, s: sR, o: inR * (1 - outR) })
  } else { const gap = (W - 2 * sz[1].w * sR) / 3, y = (H - 100 - sz[1].h * sR) / 2
    wins.push({ x: gap, y, s: sR, o: inR * (1 - outR) }, { x: 2 * gap + sz[1].w * sR, y, s: sR, o: inR * (1 - outR) }) }
  const el = Math.min(Math.max(rt, 0), T_RACE) * SPEED
  const speed = { y: H - 84, o: inR * (1 - outR), html: `sped up <b>${SPEED.toFixed(0)}×</b> · real time <b>${Math.floor(el / 60)}:${String(Math.floor(el % 60)).padStart(2, '0')}</b>` }
  await page.evaluate(f => window.frame(f), { wins, speed, card: outR })
  const png = await page.screenshot({ type: 'png' })
  if (!ff.stdin.write(png)) await new Promise(r => ff.stdin.once('drain', r))
}
ff.stdin.end()
await new Promise(r => ff.on('close', r))
await browser.close()
console.log('frames', n, 'seconds', END.toFixed(2), 'card:', card.verdict, '|', card.pair2)
