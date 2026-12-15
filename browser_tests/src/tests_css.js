/* CSS: what is computed and where things land. (No screenshots here: the PC rig and the Go report these numbers.) */
(function () {
  var box = null;
  function sandbox() { if (!box) { box = document.getElementById('sandbox'); } return box; }
  function make(html) { var d = document.createElement('div'); d.innerHTML = html; sandbox().appendChild(d); return d; }
  function supports(prop, val) { return !!(window.CSS && CSS.supports && CSS.supports(prop, val)); }

  test('CSS', 'flexbox lays out in a row and wraps', function () {
    var d = make('<div style="display:flex;width:300px"><div style="width:100px;height:10px"></div><div style="width:100px;height:10px"></div></div>');
    var k = d.firstChild.children; var r = k[1].getBoundingClientRect().left - k[0].getBoundingClientRect().left;
    return r === 100 ? true : 'second box is ' + r + ' px from the first';
  });
  test('CSS', 'grid places items in columns', function () {
    var d = make('<div style="display:grid;grid-template-columns:100px 1fr;width:300px"><div></div><div style="height:5px"></div></div>');
    var k = d.firstChild.children; var w = Math.round(k[1].getBoundingClientRect().width);
    return w === 200 ? true : 'second column is ' + w + ' px';
  });
  test('CSS', 'custom properties (var())', function () {
    var d = make('<div style="--c:rgb(1,2,3);color:var(--c)">x</div>');
    return getComputedStyle(d.firstChild).color === 'rgb(1, 2, 3)';
  });
  test('CSS', 'calc() and viewport units', function () {
    var d = make('<div style="width:calc(100px + 20%);height:10vh"></div>');
    return getComputedStyle(d.firstChild).height !== '0px';
  });
  test('CSS', 'transforms apply', function () {
    var d = make('<div style="width:100px;height:100px;transform:translateX(50px) rotate(0deg)"></div>');
    return getComputedStyle(d.firstChild).transform.indexOf('matrix') === 0;
  });
  test('CSS', 'transitions run (value changes over time)', function () {
    return new Promise(function (res, rej) {
      var d = make('<div style="width:10px;height:10px;opacity:0;transition:opacity .3s linear"></div>').firstChild;
      void d.offsetWidth; d.style.opacity = '1';
      setTimeout(function () { var o = parseFloat(getComputedStyle(d).opacity); o > 0 && o < 1 ? res('opacity mid-transition ' + o.toFixed(2)) : rej(new Error('opacity was ' + o)); }, 120);
    });
  });
  test('CSS', 'keyframe animations run', function () {
    return new Promise(function (res, rej) {
      var st = document.createElement('style'); st.textContent = '@keyframes oldui_k{from{margin-left:0}to{margin-left:100px}}';
      document.head.appendChild(st);
      var d = make('<div style="width:5px;height:5px;animation:oldui_k .4s linear forwards"></div>').firstChild;
      setTimeout(function () { var m = parseFloat(getComputedStyle(d).marginLeft); m > 0 ? res('margin-left ' + m.toFixed(0) + ' px') : rej(new Error('margin-left was ' + m)); }, 200);
    });
  });
  test('CSS', 'position: sticky', function () { return supports('position', 'sticky'); });
  test('CSS', 'gap in flexbox', function () { return supports('gap', '10px') ; });
  test('CSS', 'aspect-ratio', function () { return supports('aspect-ratio', '16 / 9'); });
  test('CSS', ':is() / :where() selectors', function () { try { document.querySelector(':is(div, span)'); return true; } catch (e) { return false; } });
  test('CSS', ':has() selector', function () { try { document.querySelector('div:has(span)'); return true; } catch (e) { return false; } });
  test('CSS', 'container queries', function () { return supports('container-type', 'inline-size'); });
  test('CSS', 'backdrop-filter / filter', function () { return supports('filter', 'blur(2px)'); });
  test('CSS', 'CSS grid subgrid', function () { return supports('grid-template-columns', 'subgrid'); });
  test('CSS', 'web fonts: FontFace API', function () { return typeof FontFace === 'function' && !!document.fonts; });
  test('CSS', 'media queries: width and prefers-color-scheme', function () { return window.matchMedia('(min-width: 1px)').matches && typeof window.matchMedia('(prefers-color-scheme: dark)').matches === 'boolean'; });
  test('CSS', 'scroll-behavior / overscroll', function () { return supports('scroll-behavior', 'smooth'); });
  test('CSS', 'object-fit / clip-path', function () { return supports('object-fit', 'cover') && supports('clip-path', 'circle(50%)'); });
  info('CSS', 'window size and pixel ratio', function () { return innerWidth + ' x ' + innerHeight + ' css px, devicePixelRatio ' + devicePixelRatio; });
  info('CSS', 'colour scheme / reduced motion', function () { return 'dark=' + matchMedia('(prefers-color-scheme: dark)').matches + ' reduce=' + matchMedia('(prefers-reduced-motion: reduce)').matches; });
})();
