/* JavaScript language and runtime. Syntax is probed with new Function so an old engine reports "fail" instead of breaking the page. */
(function () {
  function syntax(code) { return function () { new Function(code); return true; }; }
  function evalOk(code, expect) { return function () { var v = new Function(code)(); if (v !== expect) { throw new Error('got ' + v); } return true; }; }

  test('JavaScript', 'basic arithmetic, strings, arrays', evalOk('var a=[3,1,2].sort().join("");return a+(2+3)*4;', '12320'));
  test('JavaScript', 'ES5: JSON round trip', function () { var o = JSON.parse(JSON.stringify({ a: [1, { b: 2 }] })); return o.a[1].b === 2; });
  test('JavaScript', 'ES2015: let / const / arrow / template', evalOk('let a=2;const b=3;var f=(x)=>x*a+b;return `${f(4)}`;', '11'));
  test('JavaScript', 'ES2015: class + inheritance', evalOk('class A{constructor(){this.v=1;}get x(){return this.v+1;}} class B extends A{get x(){return super.x*2;}} return new B().x;', 4));
  test('JavaScript', 'ES2015: destructuring, spread, default params', evalOk('var [a,,b=5]=[1,2];var {c,...d}={c:1,e:2};var f=(x=3,...r)=>x+r.length;return a+b+c+d.e+f(undefined,1,2);', 1 + 5 + 1 + 2 + 5));
  test('JavaScript', 'ES2015: Map / Set / Symbol / for-of / generators', evalOk('var m=new Map([[1,2]]);var s=new Set([1,1,2]);function*g(){yield 1;yield 2;}var t=0;for(var v of g()){t+=v;}return m.get(1)+s.size+t+(typeof Symbol());', '7symbol'));
  test('JavaScript', 'ES2015: Promise + microtask order', function () {
    var order = [];
    var p = Promise.resolve().then(function () { order.push('p'); });
    order.push('sync');
    return p.then(function () { return order.join(',') === 'sync,p'; });
  });
  test('JavaScript', 'ES2017: async / await', function () { return (new Function('return (async function(){ await null; return 7; })()'))().then(function (v) { return v === 7; }); });
  test('JavaScript', 'ES2017: Object.entries / padStart', evalOk('return Object.entries({a:1})[0][0]+"5".padStart(3,"0");', 'a005'));
  test('JavaScript', 'ES2018: object spread, regex named groups, lookbehind', evalOk('var o={...{a:1},b:2};var m=/(?<y>\\d{4})/.exec("in 2024");var l=/(?<=\\$)\\d+/.exec("$42");return o.a+o.b+m.groups.y+l[0];', '3202442'));
  test('JavaScript', 'ES2019: Array.flat, Object.fromEntries, optional catch', evalOk('var a=[1,[2,[3]]].flat(2);try{throw 1;}catch{}return a.join("")+Object.fromEntries([["k",1]]).k;', '1231'));
  test('JavaScript', 'ES2020: optional chaining, nullish, BigInt', evalOk('var o={a:{b:null}};return (o?.a?.b ?? "z")+(o.x?.y)+(2n**64n).toString();', 'zundefined18446744073709551616'));
  test('JavaScript', 'ES2021: replaceAll, logical assignment, numeric separators', evalOk('var a=null;a??=5;return "a-b-c".replaceAll("-","")+a+1_000;', 'abc51000'));
  test('JavaScript', 'ES2022: class fields, at(), Object.hasOwn, top-level private', evalOk('class A{#p=2;x=1;get(){return this.#p+this.x;}} return new A().get()+[1,2,3].at(-1)+(Object.hasOwn({a:1},"a")?1:0);', 7));
  test('JavaScript', 'ES2023: findLast, toSorted', evalOk('return [1,2,3].findLast(function(x){return x<3;})+[3,1,2].toSorted().join("");', '2123'));
  test('JavaScript', 'ES modules: dynamic import() syntax', syntax('return import("data:text/javascript,export default 1");'));
  test('JavaScript', 'Typed arrays, DataView, ArrayBuffer', function () { var b = new ArrayBuffer(8); new DataView(b).setFloat32(0, 1.5); return new Float32Array(1).length === 1 && new DataView(b).getFloat32(0) === 1.5; });
  test('JavaScript', 'Timers: setTimeout fires about on time', function () { return new Promise(function (res, rej) { var t0 = Date.now(); setTimeout(function () { var d = Date.now() - t0; d >= 90 && d < 1500 ? res('fired after ' + d + ' ms') : rej(new Error('fired after ' + d + ' ms')); }, 100); }); });
  test('JavaScript', 'requestAnimationFrame runs', function () { return new Promise(function (res, rej) { if (!window.requestAnimationFrame) { rej(new Error('missing')); return; } requestAnimationFrame(function () { res(true); }); }); });
  test('JavaScript', 'Intl and Date formatting', function () { return typeof Intl === 'object' && new Intl.NumberFormat('en-US').format(1234.5) === '1,234.5'; });
  test('JavaScript', 'RegExp unicode + sticky flags', evalOk('return /\\u{1F600}/u.test("\\u{1F600}") && /a/y.test("a");', true));
  test('JavaScript', 'WebAssembly runs a tiny module', function () {
    if (typeof WebAssembly === 'undefined') { throw new Error('no WebAssembly'); }
    var bytes = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 1, 7, 1, 96, 2, 127, 127, 1, 127, 3, 2, 1, 0, 7, 7, 1, 3, 97, 100, 100, 0, 0, 10, 9, 1, 7, 0, 32, 0, 32, 1, 106, 11]);
    return WebAssembly.instantiate(bytes).then(function (m) { return m.instance.exports.add(2, 40) === 42; });
  });
  info('JavaScript', 'speed: 3M loop iterations (ms, lower is better)', function () { var t = Date.now(), x = 0; for (var i = 0; i < 3000000; i++) { x += i % 7; } return (Date.now() - t) + ' ms (x=' + x + ')'; });
  info('JavaScript', 'engine', function () { var m = /Chrome\/([\d.]+)/.exec(navigator.userAgent) || /Firefox\/([\d.]+)/.exec(navigator.userAgent); return m ? m[0] : navigator.userAgent; });
})();
