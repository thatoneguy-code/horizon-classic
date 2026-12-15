// PC-only: loads the browser test suite in a desktop Chrome (headless) through the DevTools protocol and writes the report.
//   node tools/browser_pc_run.js http://127.0.0.1:18765/ report.json
// These are PC / desktop-Chrome results. They say the TEST PAGE works; they say nothing about the Oculus Go.
const { spawn } = require('child_process');
const fs = require('fs');
const url = process.argv[2], out = process.argv[3];
const port = 9333 + Math.floor(Math.random() * 300);
const chrome = spawn('google-chrome', ['--headless=new', '--no-sandbox', '--disable-gpu-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
  '--autoplay-policy=no-user-gesture-required', '--remote-debugging-port=' + port, '--user-data-dir=/tmp/chrome-oldui-' + port, '--window-size=1150,602', 'about:blank'], { stdio: 'ignore' });
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
(async () => {
  let ver = null;
  for (let i = 0; i < 50 && !ver; i++) { try { ver = await (await fetch(`http://127.0.0.1:${port}/json/version`)).json(); } catch (e) { await sleep(200); } }
  if (!ver) { console.log('chrome did not start'); chrome.kill(); process.exit(2); }
  const tab = await (await fetch(`http://127.0.0.1:${port}/json/new?${encodeURIComponent(url)}`, { method: 'PUT' })).json();
  const ws = new WebSocket(tab.webSocketDebuggerUrl);
  await new Promise(r => ws.onopen = r);
  let id = 0; const wait = {};
  ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && wait[d.id]) { wait[d.id](d); delete wait[d.id]; } };
  const send = (method, params) => new Promise(r => { const i = ++id; wait[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
  const ev = async (e) => { const r = await send('Runtime.evaluate', { expression: e, returnByValue: true, awaitPromise: true }); return r.result && r.result.result ? r.result.result.value : undefined; };
  let done = false;
  for (let i = 0; i < 120 && !done; i++) { await sleep(500); done = await ev('window.__results && window.__results.done'); }
  const json = await ev('JSON.stringify(window.__results)');
  fs.writeFileSync(out, JSON.stringify({ chrome: ver.Browser, finishedInTime: !!done, results: JSON.parse(json || 'null') }, null, 1));
  const s = JSON.parse(json || '{}').summary;
  console.log('chrome', ver.Browser, 'done=', !!done, JSON.stringify(s));
  ws.close(); chrome.kill(); process.exit(0);
})().catch(e => { console.log('ERR', e); chrome.kill(); process.exit(1); });
