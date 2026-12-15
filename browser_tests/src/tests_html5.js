/* HTML5 APIs, networking against the launcher's own test server, storage, workers, canvas. */
(function () {
  function need(cond, what) { if (!cond) { throw new Error('missing: ' + what); } return true; }

  test('HTML5', 'localStorage and sessionStorage', function () { localStorage.setItem('oldui', '1'); sessionStorage.setItem('oldui', '2'); var ok = localStorage.getItem('oldui') === '1' && sessionStorage.getItem('oldui') === '2'; localStorage.removeItem('oldui'); return ok; });
  test('HTML5', 'cookies (document.cookie)', function () { document.cookie = 'oldui_c=1; path=/'; return document.cookie.indexOf('oldui_c=1') >= 0; });
  test('HTML5', 'IndexedDB opens and stores', function () {
    need(window.indexedDB, 'indexedDB');
    return new Promise(function (res, rej) {
      var q = indexedDB.open('oldui_test', 1);
      q.onupgradeneeded = function () { q.result.createObjectStore('s'); };
      q.onerror = function () { rej(new Error('open failed: ' + (q.error && q.error.name))); };
      q.onsuccess = function () { var db = q.result; var tx = db.transaction('s', 'readwrite'); tx.objectStore('s').put(42, 'k'); tx.oncomplete = function () { db.close(); indexedDB.deleteDatabase('oldui_test'); res(true); }; tx.onerror = function () { rej(new Error('tx failed')); }; };
    });
  });
  test('HTML5', 'fetch() JSON from the test server', function () {
    need(window.fetch, 'fetch');
    return fetch('/api/echo?x=1').then(function (r) { return r.json(); }).then(function (j) { return j.query === 'x=1' ? true : 'unexpected reply ' + JSON.stringify(j); });
  });
  test('HTML5', 'fetch() POST body arrives', function () {
    return fetch('/api/echo', { method: 'POST', body: 'hello=world', headers: { 'Content-Type': 'application/x-www-form-urlencoded' } }).then(function (r) { return r.json(); }).then(function (j) { return j.body === 'hello=world'; });
  });
  test('HTML5', 'XMLHttpRequest', function () { return new Promise(function (res, rej) { var x = new XMLHttpRequest(); x.open('GET', '/api/echo?xhr=1'); x.onload = function () { res(x.status === 200 && x.responseText.indexOf('xhr=1') > 0); }; x.onerror = function () { rej(new Error('network error')); }; x.send(); }); });
  test('HTML5', 'redirects are followed (3 hops)', function () { return fetch('/redirect/3').then(function (r) { return r.json(); }).then(function (j) { return j.query === 'redirected=1'; }); });
  test('HTML5', 'HTTP error status is visible (404)', function () { return fetch('/status/404').then(function (r) { return r.status === 404; }); });
  test('HTML5', 'cookie set by the server comes back', function () {
    return fetch('/api/cookie', { credentials: 'include' }).then(function () { return fetch('/api/cookie', { credentials: 'include' }); }).then(function (r) { return r.json(); }).then(function (j) { return j.cookie.indexOf('oldui_srv=1') >= 0 ? true : 'cookie header was "' + j.cookie + '"'; });
  });
  test('HTML5', 'Web Worker from a Blob', function () {
    need(window.Worker, 'Worker');
    return new Promise(function (res, rej) {
      var w = new Worker(URL.createObjectURL(new Blob(['onmessage=function(e){postMessage(e.data*2)}'], { type: 'text/javascript' })));
      w.onmessage = function (e) { w.terminate(); res(e.data === 42); }; w.onerror = function (e) { rej(new Error('worker error ' + e.message)); }; w.postMessage(21);
    });
  });
  test('HTML5', 'WebSocket object exists', function () { return need(window.WebSocket, 'WebSocket'); });
  test('HTML5', 'Canvas 2D draws and reads back', function () {
    var c = document.createElement('canvas'); c.width = 8; c.height = 8; var g = c.getContext('2d');
    g.fillStyle = 'rgb(255,0,0)'; g.fillRect(0, 0, 8, 8); var p = g.getImageData(1, 1, 1, 1).data;
    return p[0] === 255 && p[1] === 0 && p[2] === 0;
  });
  test('HTML5', 'Canvas text, paths and toDataURL', function () { var c = document.createElement('canvas'); c.width = 40; c.height = 20; var g = c.getContext('2d'); g.font = '12px sans-serif'; g.fillText('Hi', 2, 14); return c.toDataURL('image/png').indexOf('data:image/png') === 0; });
  test('HTML5', 'OffscreenCanvas', function () { return need(window.OffscreenCanvas, 'OffscreenCanvas'); });
  test('HTML5', 'inline SVG renders (has size)', function () { var d = document.createElement('div'); d.innerHTML = '<svg width="40" height="20"><rect width="40" height="20"/></svg>'; document.getElementById('sandbox').appendChild(d); var r = d.firstChild.getBoundingClientRect(); return r.width === 40 && r.height === 20; });
  test('HTML5', 'images decode (data: PNG)', function () {
    return new Promise(function (res, rej) { var i = new Image(); i.onload = function () { res(i.naturalWidth === 1); }; i.onerror = function () { rej(new Error('decode failed')); }; i.src = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='; });
  });
  info('HTML5', 'WebP and AVIF image support', function () {
    function probe(src) { return new Promise(function (res) { var i = new Image(); i.onload = function () { res(true); }; i.onerror = function () { res(false); }; i.src = src; }); }
    return Promise.all([probe('data:image/webp;base64,UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA'), probe('data:image/avif;base64,AAAAIGZ0eXBhdmlmAAAAAGF2aWZtaWYxbWlhZk1BMUIAAADybWV0YQAAAAAAAAAoaGRscgAAAAAAAAAAcGljdAAAAAAAAAAAAAAAAGxpYmF2aWYAAAAADnBpdG0AAAAAAAEAAAAeaWxvYwAAAABEAAABAAEAAAABAAABGgAAAB0AAAAoaWluZgAAAAAAAQAAABppbmZlAgAAAAABAABhdjAxQ29sb3IAAAAAamlwcnAAAABLaXBjbwAAABRpc3BlAAAAAAAAAAIAAAACAAAAEHBpeGkAAAAAAwgICAAAAAxhdjFDgQ0MAAAAABNjb2xybmNseAACAAIAAYAAAAAXaXBtYQAAAAAAAAABAAEEAQKDBAAAAB9tZGF0EgAKCBgANogQEAwgMg8f8D///8WfhwB8+ErK42A=')]).then(function (r) { return 'webp=' + r[0] + ' avif=' + r[1]; });
  });
  test('HTML5', 'History API (pushState / popstate)', function () { var n = history.length; history.pushState({ a: 1 }, '', '#oldui'); var ok = location.hash === '#oldui' && history.state.a === 1; history.replaceState(null, '', location.pathname + location.search); return ok; });
  test('HTML5', 'URL, URLSearchParams, FormData, Blob, FileReader', function () {
    var u = new URL('https://a.b/c?d=1#e'); var f = new FormData(); f.append('k', 'v'); var b = new Blob(['abc']);
    return new Promise(function (res) { var r = new FileReader(); r.onload = function () { res(u.searchParams.get('d') === '1' && f.get('k') === 'v' && r.result === 'abc'); }; r.readAsText(b); });
  });
  test('HTML5', 'MutationObserver / IntersectionObserver / ResizeObserver', function () { need(window.MutationObserver, 'MutationObserver'); need(window.IntersectionObserver, 'IntersectionObserver'); return need(window.ResizeObserver, 'ResizeObserver'); });
  test('HTML5', '<dialog>, <details>, <template>', function () { var d = document.createElement('dialog'); return typeof d.showModal === 'function' && 'open' in document.createElement('details') && 'content' in document.createElement('template'); });
  test('HTML5', 'custom elements + shadow DOM', function () { need(window.customElements, 'customElements'); return typeof document.createElement('div').attachShadow === 'function'; });
  test('HTML5', 'Fullscreen API present', function () { return !!(document.documentElement.requestFullscreen || document.documentElement.webkitRequestFullscreen); });
  test('HTML5', 'crypto.getRandomValues and crypto.subtle', function () { var a = new Uint8Array(4); crypto.getRandomValues(a); need(window.isSecureContext, 'secure context (http://127.0.0.1 counts)'); return need(crypto.subtle, 'crypto.subtle'); });
  info('HTML5', 'Service Worker API (needs HTTPS or localhost)', function () { return 'serviceWorker=' + !!navigator.serviceWorker; });
  info('HTML5', 'Clipboard / Share APIs', function () { return 'clipboard=' + !!navigator.clipboard + ' share=' + !!navigator.share; });
  info('HTML5', 'Gamepad / WebXR', function () { return 'gamepad=' + !!navigator.getGamepads + ' xr=' + !!navigator.xr; });
  info('HTML5', 'navigator', function () { return 'online=' + navigator.onLine + ' cores=' + navigator.hardwareConcurrency + ' mem=' + navigator.deviceMemory + ' lang=' + navigator.language; });
  info('HTML5', 'storage quota', function () { return navigator.storage && navigator.storage.estimate ? navigator.storage.estimate().then(function (e) { return Math.round(e.quota / 1048576) + ' MB quota'; }) : 'no estimate API'; });
})();
