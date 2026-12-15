/* OldUI-Go browser test runner. Plain ES5 on purpose: it must start on an old WebView and REPORT what is missing.
   Results end up in window.__results (JSON) so the launcher can save a report file. */
(function () {
  var R = { startedAt: new Date().toISOString(), ua: navigator.userAgent, href: location.href,
            tests: [], manual: [], summary: { pass: 0, fail: 0, skip: 0, info: 0 }, done: false, finished: false, input: {} };
  window.__results = R;
  var queue = [];
  var body = null;

  window.SKIP = function (why) { var e = new Error(why); e.skip = true; return e; };
  window.test = function (group, name, fn, ms) { queue.push({ g: group, n: name, f: fn, ms: ms || 6000, info: false }); };
  window.info = function (group, name, fn) { queue.push({ g: group, n: name, f: fn, ms: 4000, info: true }); };

  window.manual = function (group, name, how, fn) {
    var row = { group: group, name: name, how: how, result: 'not tried' };
    R.manual.push(row);
    var tr = document.createElement('div');
    tr.className = 'man';
    var b = document.createElement('button');
    b.textContent = name;
    var s = document.createElement('span');
    s.textContent = ' ' + how;
    b.onclick = function () {
      try { row.result = String(fn()) || 'ran'; } catch (e) { row.result = 'error: ' + e; }
      s.textContent = ' ' + how + '  ->  ' + row.result;
    };
    tr.appendChild(b); tr.appendChild(s);
    document.getElementById('manual').appendChild(tr);
  };

  function withTimeout(p, ms) {
    return new Promise(function (res, rej) {
      var t = setTimeout(function () { rej(new Error('timeout after ' + ms + ' ms')); }, ms);
      p.then(function (v) { clearTimeout(t); res(v); }, function (e) { clearTimeout(t); rej(e); });
    });
  }

  function add(g, n, status, detail) {
    var d = String(detail === undefined ? '' : detail);
    R.tests.push({ group: g, name: n, status: status, detail: d });
    R.summary[status]++;
    if (!body) { body = document.getElementById('rows'); }
    var tr = document.createElement('tr');
    tr.className = status;
    var cells = [g, n, status.toUpperCase(), d];
    for (var i = 0; i < cells.length; i++) { var td = document.createElement('td'); td.textContent = cells[i]; tr.appendChild(td); }
    body.appendChild(tr);
    document.title = 'tests: ' + R.summary.pass + ' pass, ' + R.summary.fail + ' fail, ' + R.summary.skip + ' skip';
  }

  function runOne(item) {
    var p;
    try { p = Promise.resolve(item.f()); } catch (e) { p = Promise.reject(e); }
    return withTimeout(p, item.ms).then(function (v) {
      if (item.info) { add(item.g, item.n, 'info', v); }
      else if (v === false) { add(item.g, item.n, 'fail', 'returned false'); }
      else { add(item.g, item.n, 'pass', typeof v === 'string' ? v : ''); }
    }, function (e) {
      if (e && e.skip) { add(item.g, item.n, 'skip', e.message); }
      else { add(item.g, item.n, item.info ? 'info' : 'fail', (e && e.message) ? e.message : String(e)); }
    });
  }

  window.runAll = function () {
    var i = 0;
    function next() {
      if (i >= queue.length) { R.done = true; document.getElementById('state').textContent = 'Done: ' + R.summary.pass + ' pass, ' + R.summary.fail + ' fail, ' + R.summary.skip + ' skipped'; return; }
      var item = queue[i++];
      document.getElementById('state').textContent = 'Running ' + i + ' / ' + queue.length + ': ' + item.g + ' - ' + item.n;
      runOne(item).then(next, next);
    }
    next();
  };

  window.finishReport = function () { R.finished = true; document.getElementById('state').textContent += '  (report finished)'; };
})();
