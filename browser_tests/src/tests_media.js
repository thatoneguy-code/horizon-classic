/* Audio and video: what can be played (canPlayType matrix) and what ACTUALLY plays and decodes (the pass/fail rows). */
(function () {
  var V = document.createElement('video');
  var A = document.createElement('audio');
  function can(el, t) { return el.canPlayType(t) || 'no'; }

  info('Video', 'canPlayType: H.264 (baseline / main / high)', function () { return 'baseline=' + can(V, 'video/mp4; codecs="avc1.42E01E"') + ' main=' + can(V, 'video/mp4; codecs="avc1.4D401E"') + ' high=' + can(V, 'video/mp4; codecs="avc1.64001E"'); });
  info('Video', 'canPlayType: H.265/HEVC, VP8, VP9, AV1, Theora', function () { return 'hevc=' + can(V, 'video/mp4; codecs="hvc1.1.6.L93.B0"') + ' vp8=' + can(V, 'video/webm; codecs="vp8"') + ' vp9=' + can(V, 'video/webm; codecs="vp9"') + ' av1=' + can(V, 'video/mp4; codecs="av01.0.05M.08"') + ' theora=' + can(V, 'video/ogg; codecs="theora"'); });
  info('Video', 'canPlayType: HLS (.m3u8) native', function () { return can(V, 'application/vnd.apple.mpegurl'); });
  info('Video', 'Media Source Extensions: H.264 / VP9 / AV1 (what YouTube-style players use)', function () {
    if (!window.MediaSource) { return 'no MediaSource'; }
    var t = function (m) { return MediaSource.isTypeSupported(m); };
    return 'h264=' + t('video/mp4; codecs="avc1.42E01E"') + ' vp9=' + t('video/webm; codecs="vp9"') + ' av1=' + t('video/mp4; codecs="av01.0.05M.08"') + ' aac=' + t('audio/mp4; codecs="mp4a.40.2"') + ' opus=' + t('audio/webm; codecs="opus"');
  });
  info('Video', 'EME / DRM (Widevine) API present', function () { return 'requestMediaKeySystemAccess=' + !!navigator.requestMediaKeySystemAccess; });
  info('Audio', 'canPlayType: wav, mp3, ogg vorbis, opus, aac, flac', function () { return 'wav=' + can(A, 'audio/wav') + ' mp3=' + can(A, 'audio/mpeg') + ' vorbis=' + can(A, 'audio/ogg; codecs="vorbis"') + ' opus=' + can(A, 'audio/ogg; codecs="opus"') + ' aac=' + can(A, 'audio/mp4; codecs="mp4a.40.2"') + ' flac=' + can(A, 'audio/flac'); });

  // plays a clip and proves it moved forward and (for video) that real picture data came out
  function playClip(tag, url, wantPicture) {
    return new Promise(function (res, rej) {
      var el = document.createElement(tag);
      el.muted = true; el.setAttribute('playsinline', ''); el.preload = 'auto';
      if (tag === 'video') { el.width = 160; el.height = 90; document.getElementById('sandbox').appendChild(el); }
      var done = false;
      function fail(m) { if (!done) { done = true; el.pause(); rej(new Error(m)); } }
      el.onerror = function () { fail('media error code ' + (el.error ? el.error.code : '?') + ' (4 = format not supported)'); };
      el.onloadedmetadata = function () {
        var p = el.play();
        if (p && p.catch) { p.catch(function (e) { fail('play() refused: ' + e.name); }); }
      };
      var t = setInterval(function () {
        if (done) { clearInterval(t); return; }
        if (el.currentTime > 0.4) {
          clearInterval(t); done = true;
          var detail = 'played to ' + el.currentTime.toFixed(2) + ' s';
          if (wantPicture) {
            var c = document.createElement('canvas'); c.width = 32; c.height = 18; var g = c.getContext('2d');
            try { g.drawImage(el, 0, 0, 32, 18); var d = g.getImageData(0, 0, 32, 18).data; var sum = 0; for (var i = 0; i < d.length; i += 4) { sum += d[i] + d[i + 1] + d[i + 2]; }
              if (sum < 400) { el.pause(); rej(new Error('decoded picture was black (video size ' + el.videoWidth + 'x' + el.videoHeight + ')')); return; }
              detail += ', picture decoded ' + el.videoWidth + 'x' + el.videoHeight; } catch (e) { el.pause(); rej(new Error('could not read the picture: ' + e.name)); return; }
            if (el.getVideoPlaybackQuality) { var q = el.getVideoPlaybackQuality(); detail += ', frames ' + q.totalVideoFrames + ' dropped ' + q.droppedVideoFrames; }
          }
          el.pause(); res(detail);
        }
      }, 100);
      setTimeout(function () { fail('did not start within 6 s (readyState ' + el.readyState + ')'); }, 6000);
      el.src = url;
    });
  }

  test('Video', 'H.264 / AAC in MP4 plays and decodes', function () { return playClip('video', '/media/h264.mp4', true); }, 9000);
  test('Video', 'VP8 / Vorbis in WebM plays and decodes', function () { return playClip('video', '/media/vp8.webm', true); }, 9000);
  test('Video', 'VP9 / Opus in WebM plays and decodes', function () { return playClip('video', '/media/vp9.webm', true); }, 9000);
  test('Video', 'seeking works (needs byte ranges)', function () {
    return new Promise(function (res, rej) {
      var v = document.createElement('video'); v.muted = true; v.preload = 'auto'; v.src = '/media/h264.mp4';
      v.onloadedmetadata = function () { v.currentTime = 2; };
      v.onseeked = function () { Math.abs(v.currentTime - 2) < 0.3 ? res('now at ' + v.currentTime.toFixed(2) + ' s') : rej(new Error('landed at ' + v.currentTime)); };
      v.onerror = function () { rej(new Error('media error')); };
    });
  }, 9000);
  test('Video', 'playbackRate can be changed', function () { var v = document.createElement('video'); v.playbackRate = 2; return v.playbackRate === 2; });
  test('Audio', 'WAV plays', function () { return playClip('audio', '/media/tone.wav', false); }, 9000);
  test('Audio', 'MP3 plays', function () { return playClip('audio', '/media/tone.mp3', false); }, 9000);
  test('Audio', 'Ogg Vorbis plays', function () { return playClip('audio', '/media/tone.ogg', false); }, 9000);
  test('Audio', 'Web Audio API creates a context and oscillator', function () {
    var AC = window.AudioContext || window.webkitAudioContext; if (!AC) { throw new Error('no AudioContext'); }
    var c = new AC(); var o = c.createOscillator(); var g = c.createGain(); g.gain.value = 0; o.connect(g); g.connect(c.destination); o.start(); o.stop(c.currentTime + 0.05);
    var s = c.state; c.close(); return 'state ' + s + ', sample rate ' + c.sampleRate;
  });
  test('Audio', 'Web Audio decodes a WAV file', function () {
    var AC = window.AudioContext || window.webkitAudioContext; var c = new AC();
    return fetch('/media/tone.wav').then(function (r) { return r.arrayBuffer(); }).then(function (b) { return new Promise(function (res, rej) { c.decodeAudioData(b, function (buf) { c.close(); res(buf.duration.toFixed(1) + ' s'); }, function () { rej(new Error('decode failed')); }); }); });
  });
  test('Audio', 'Speech synthesis present (info)', function () { return 'speechSynthesis=' + !!window.speechSynthesis; });

  manual('Video', 'Play video, then go full screen', 'Tap, then wait for play. Then tap the fullscreen button on the video. Back / Exit in the launcher should return.', function () {
    var v = document.getElementById('manualvideo'); v.style.display = 'block'; v.play();
    return 'video shown; use its fullscreen button';
  });
})();
