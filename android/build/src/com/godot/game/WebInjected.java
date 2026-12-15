package com.godot.game;

import org.json.JSONObject;

/** JavaScript the browser plugin runs inside pages. Kept in one place so a PC browser can test it (tools/browser_tests). */
final class WebInjected {
    private WebInjected() {
    }

    /** Tells the launcher when a text field gets or loses focus (so its keyboard can open). Needs the "OldUIGo" JS interface. */
    static final String FOCUS_HOOK =
            "(function(){if(window.__oldui){return;}window.__oldui=1;"
                    + "function kind(e){if(!e||!e.tagName){return null;}var t=e.tagName.toLowerCase();"
                    + "if(t==='textarea'){return 'textarea';}"
                    + "if(t==='input'){var y=(e.type||'text').toLowerCase();"
                    + "if(['button','submit','checkbox','radio','range','color','file','image','reset','hidden'].indexOf(y)<0){return y;}return null;}"
                    + "if(e.isContentEditable){return 'editable';}return null;}"
                    + "document.addEventListener('focusin',function(ev){var k=kind(ev.target);"
                    + "if(k){var v=ev.target.value!==undefined?ev.target.value:(ev.target.textContent||'');OldUIGo.focus(k,String(v));}},true);"
                    + "document.addEventListener('focusout',function(){OldUIGo.blur();},true);"
                    + "var lastM=0;function rep(ev){var e=ev.target;if(!e||!e.tagName){return;}var t=e.tagName.toLowerCase();"
                    + "if(t!=='video'&&t!=='audio'){return;}var n=Date.now();if(ev.type==='timeupdate'&&n-lastM<2000){return;}lastM=n;"
                    + "try{OldUIGo.media(JSON.stringify({el:t,paused:e.paused,muted:e.muted,vol:e.volume,"
                    + "audioBytes:e.webkitAudioDecodedByteCount||0,videoBytes:e.webkitVideoDecodedByteCount||0,"
                    + "t:Math.round(e.currentTime||0),src:String(e.currentSrc||'').slice(0,80)}));}catch(x){}}"
                    + "['play','playing','pause','volumechange','timeupdate'].forEach(function(n){document.addEventListener(n,rep,true);});})();";

    /** a short beep made by the page itself (tests the browser engine's sound path) */
    static final String BEEP =
            "(function(){try{var C=window.AudioContext||window.webkitAudioContext;var c=new C();if(c.resume){c.resume();}"
                    + "var o=c.createOscillator();var g=c.createGain();g.gain.value=0.4;o.frequency.value=660;o.connect(g);g.connect(c.destination);"
                    + "o.start();setTimeout(function(){o.stop();},600);}catch(e){}})();";

    /** Sets the focused field's text the way a user would (works with React-style controlled inputs). */
    static String setFocusedValue(String text) {
        return "(function(t){var e=document.activeElement;if(!e){return;}"
                + "if(e.isContentEditable){e.textContent=t;}else if('value' in e){"
                + "var d=Object.getOwnPropertyDescriptor(Object.getPrototypeOf(e),'value');"
                + "if(d&&d.set){d.set.call(e,t);}else{e.value=t;}"
                + "try{e.selectionStart=e.selectionEnd=t.length;}catch(x){}}"
                + "e.dispatchEvent(new Event('input',{bubbles:true}));"
                + "e.dispatchEvent(new Event('change',{bubbles:true}));})(" + JSONObject.quote(text) + ")";
    }

    /** Inserts characters Android has no key event for (emoji, accents) into the focused field. */
    static String insertText(String text) {
        return "(function(t){var e=document.activeElement;if(!e){return;}"
                + "if(e.isContentEditable){document.execCommand('insertText',false,t);return;}"
                + "if('value' in e){var a=e.selectionStart,b=e.selectionEnd;if(a==null){a=e.value.length;b=a;}"
                + "e.value=e.value.slice(0,a)+t+e.value.slice(b);"
                + "try{e.selectionStart=e.selectionEnd=a+t.length;}catch(x){}"
                + "e.dispatchEvent(new Event('input',{bubbles:true}));}})(" + JSONObject.quote(text) + ")";
    }
}
