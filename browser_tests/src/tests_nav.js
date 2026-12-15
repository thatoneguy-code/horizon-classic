/* Navigation. The automatic rows use the page itself; the buttons need a real tap (pop-ups, downloads and typing need a user gesture). */
(function () {
  test('Navigation', 'location, hash change and hashchange event', function () {
    return new Promise(function (res, rej) {
      var got = false; function h() { got = true; }
      window.addEventListener('hashchange', h);
      location.hash = '#nav-test';
      setTimeout(function () { window.removeEventListener('hashchange', h); history.replaceState(null, '', location.pathname + location.search); got ? res(true) : rej(new Error('no hashchange event')); }, 150);
    });
  });
  test('Navigation', 'iframe loads a second page from the server', function () {
    return new Promise(function (res, rej) {
      var f = document.createElement('iframe'); f.style.width = '10px'; f.style.height = '10px'; f.onload = function () { try { res(f.contentDocument.title === 'Test page two'); } catch (e) { rej(new Error('cannot read iframe: ' + e.name)); } }; f.onerror = function () { rej(new Error('iframe error')); };
      f.src = '/nav2.html'; document.getElementById('sandbox').appendChild(f);
    });
  });
  test('Navigation', 'window.open without a tap is blocked (as it should be)', function () { var w = window.open('/nav2.html'); if (w) { w.close(); return 'a pop-up opened without a tap (not blocked)'; } return true; });
  test('Navigation', 'page one has a target=_blank link (to try by hand)', function () { return fetch('/nav1.html').then(function (r) { return r.text(); }).then(function (t) { return t.indexOf('target="_blank"') > 0; }); });

  manual('Navigation', 'Open a link in a new tab', 'Tap: a pop-up from a tap should open as a NEW tab in the launcher.', function () { var w = window.open('/nav2.html', '_blank'); return w ? 'window.open returned a window' : 'blocked'; });
  manual('Navigation', 'Go to page two (then use Back)', 'Tap: the page changes. Back in the toolbar should come back here with this page intact.', function () { location.href = '/nav1.html'; return 'navigating'; });
  manual('Downloads', 'Download a 1 MB file', 'Tap: the launcher should say a download started, then finished. File: Download/oldui-sample.bin', function () { location.href = '/download/sample.bin'; return 'requested'; });

  // input panel: counts what really reaches the page, so a report shows whether the pointer, wheel and keys work
  var I = window.__results.input = { pointerdown: 0, pointermove: 0, click: 0, wheel: 0, keydown: 0, keys: '', touchstart: 0, mouseenter: 0, focusin: 0 };
  function on(el, ev, f) { el.addEventListener(ev, f, false); }
  window.setupInput = function () {
    var pad = document.getElementById('pad'); var out = document.getElementById('padout');
    function show() { out.textContent = JSON.stringify(I); }
    on(pad, 'pointerdown', function () { I.pointerdown++; show(); });
    on(pad, 'pointermove', function () { I.pointermove++; if (I.pointermove % 10 === 0) { show(); } });
    on(pad, 'click', function () { I.click++; show(); });
    on(pad, 'wheel', function (e) { I.wheel++; e.preventDefault(); show(); }, false);
    on(pad, 'touchstart', function () { I.touchstart++; show(); });
    on(pad, 'mouseenter', function () { I.mouseenter++; show(); });
    on(document, 'keydown', function (e) { I.keydown++; if (I.keys.length < 40) { I.keys += e.key.length === 1 ? e.key : '<' + e.key + '>'; } show(); });
    on(document.getElementById('textbox'), 'focusin', function () { I.focusin++; show(); });
    show();
  };
})();
