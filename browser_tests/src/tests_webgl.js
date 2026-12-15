/* WebGL: a context, a real draw (shader + triangle) read back from the framebuffer, and capability numbers. */
(function () {
  function ctx(kind) { var c = document.createElement('canvas'); c.width = 16; c.height = 16; return { c: c, gl: c.getContext(kind, { preserveDrawingBuffer: true }) || c.getContext('experimental-' + kind, { preserveDrawingBuffer: true }) }; }

  test('WebGL', 'WebGL 1 context', function () { var o = ctx('webgl'); if (!o.gl) { throw new Error('no WebGL context'); } return true; });
  test('WebGL', 'clear colour reads back', function () {
    var gl = ctx('webgl').gl; if (!gl) { throw SKIP('no WebGL'); }
    gl.clearColor(0, 1, 0, 1); gl.clear(gl.COLOR_BUFFER_BIT);
    var p = new Uint8Array(4); gl.readPixels(2, 2, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, p);
    return p[1] === 255 && p[0] === 0 ? true : 'read ' + p[0] + ',' + p[1] + ',' + p[2] + ',' + p[3];
  });
  test('WebGL', 'shader compiles and a triangle draws', function () {
    var gl = ctx('webgl').gl; if (!gl) { throw SKIP('no WebGL'); }
    function sh(t, s) { var o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) { throw new Error('shader: ' + gl.getShaderInfoLog(o)); } return o; }
    var pr = gl.createProgram();
    gl.attachShader(pr, sh(gl.VERTEX_SHADER, 'attribute vec2 p;void main(){gl_Position=vec4(p,0.,1.);}'));
    gl.attachShader(pr, sh(gl.FRAGMENT_SHADER, 'precision mediump float;void main(){gl_FragColor=vec4(1.,0.,0.,1.);}'));
    gl.linkProgram(pr); if (!gl.getProgramParameter(pr, gl.LINK_STATUS)) { throw new Error('link failed'); }
    gl.useProgram(pr);
    var b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    var l = gl.getAttribLocation(pr, 'p'); gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l, 2, gl.FLOAT, false, 0, 0);
    gl.viewport(0, 0, 16, 16); gl.clearColor(0, 0, 0, 1); gl.clear(gl.COLOR_BUFFER_BIT); gl.drawArrays(gl.TRIANGLES, 0, 3);
    var p = new Uint8Array(4); gl.readPixels(8, 8, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, p);
    return p[0] === 255 && p[1] === 0 ? true : 'centre pixel was ' + p[0] + ',' + p[1] + ',' + p[2];
  });
  test('WebGL', 'a video frame can be uploaded as a texture', function () {
    var gl = ctx('webgl').gl; if (!gl) { throw SKIP('no WebGL'); }
    return new Promise(function (res, rej) {
      var v = document.createElement('video'); v.muted = true; v.src = '/media/h264.mp4';
      v.onerror = function () { rej(new Error('video would not load')); };
      v.onloadeddata = function () {
        var t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t);
        try { gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, v); var e = gl.getError(); e === 0 ? res(true) : rej(new Error('GL error ' + e)); } catch (x) { rej(new Error('texImage2D threw ' + x.name)); }
      };
    });
  }, 9000);
  test('WebGL', 'WebGL 2 context', function () { var o = ctx('webgl2'); if (!o.gl) { throw new Error('no WebGL 2 context'); } return true; });
  info('WebGL', 'renderer', function () { var gl = ctx('webgl').gl; if (!gl) { return 'no WebGL'; } var e = gl.getExtension('WEBGL_debug_renderer_info'); return e ? gl.getParameter(e.UNMASKED_VENDOR_WEBGL) + ' / ' + gl.getParameter(e.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER); });
  info('WebGL', 'limits', function () { var gl = ctx('webgl').gl; if (!gl) { return 'no WebGL'; } return 'max texture ' + gl.getParameter(gl.MAX_TEXTURE_SIZE) + ', extensions ' + (gl.getSupportedExtensions() || []).length + ', float textures ' + !!gl.getExtension('OES_texture_float'); });
})();
