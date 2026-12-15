extends Reference

# The one web page the headset serves on your own Wi-Fi (Settings > System > Wi-Fi Transfer). Plain HTML + a little JavaScript,
# no outside files. File names are put on the page with textContent, never as HTML.

const PAGE = """<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Horizon Classic Wi-Fi Transfer</title>
<style>
body{font-family:system-ui,sans-serif;background:#1c1f26;color:#eef;margin:0;padding:24px;max-width:760px;margin:auto}
h1{font-size:22px}h2{font-size:17px;margin-top:28px}
input,button,select{font-size:16px;padding:10px 14px;border-radius:10px;border:0;margin:4px 4px 4px 0}
input,select{background:#2c313c;color:#eef}button{background:#0a63e0;color:#fff;cursor:pointer}
button.g{background:#3a404d}.row{display:flex;align-items:center;gap:8px;padding:8px 0;border-bottom:1px solid #2c313c}
.row span{flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.s{color:#9ab;font-size:14px}
#bar{height:10px;background:#2c313c;border-radius:6px;overflow:hidden;margin-top:8px}#fill{height:10px;width:0;background:#0a63e0}
a{color:#7bf}
</style></head><body>
<h1>Horizon Classic Wi-Fi Transfer</h1>
<p class="s">Only works while Wi-Fi Transfer is switched on in the headset. This page is not encrypted (plain http on your own network).</p>
<div id="login"><input id="pin" placeholder="PIN shown on the headset" inputmode="numeric" maxlength="6"><button onclick="go()">Connect</button><div id="msg" class="s"></div></div>
<div id="main" style="display:none">
<select id="dir" onchange="list()"><option value="store">Store folder (APKs for the Store and Files)</option><option value="transfer">Transfer folder (anything else)</option></select>
<h2>Send a file to the headset</h2>
<input type="file" id="f" multiple><button onclick="up()">Send</button>
<div id="bar"><div id="fill"></div></div><div id="st" class="s"></div>
<h2>Files on the headset</h2><div id="list"></div>
<p class="s">Nothing is installed by itself. To install an APK, open it from Files on the headset, or use the Store.</p>
</div>
<script>
var P="";function q(s){return document.getElementById(s)}
function api(path,opt){opt=opt||{};opt.headers={"X-Pin":P};return fetch(path,opt)}
function go(){P=q("pin").value;api("/api/list?dir=store").then(function(r){if(r.status==200){q("login").style.display="none";q("main").style.display="block";list()}else if(r.status==429){q("msg").textContent="Too many wrong PINs. Wait a minute."}else{q("msg").textContent="Wrong PIN."}}).catch(function(){q("msg").textContent="Can't reach the headset."})}
function mb(n){return n>1048576?(n/1048576).toFixed(1)+" MB":Math.ceil(n/1024)+" KB"}
function list(){var d=q("dir").value;api("/api/list?dir="+d).then(function(r){return r.json()}).then(function(a){var L=q("list");L.textContent="";if(!a.length){L.textContent="Nothing here yet.";return}
a.forEach(function(x){var r=document.createElement("div");r.className="row";var n=document.createElement("span");n.textContent=x.name;var s=document.createElement("span");s.className="s";s.style.flex="0 0 80px";s.textContent=mb(x.size);
var g=document.createElement("button");g.className="g";g.textContent="Download";g.onclick=function(){location.href="/api/get?dir="+d+"&pin="+encodeURIComponent(P)+"&name="+encodeURIComponent(x.name)};
var t=document.createElement("button");t.className="g";t.textContent="Delete";t.onclick=function(){if(confirm("Delete "+x.name+" from the headset?"))api("/api/del?dir="+d+"&name="+encodeURIComponent(x.name),{method:"POST"}).then(list)};
r.appendChild(n);r.appendChild(s);r.appendChild(g);r.appendChild(t);L.appendChild(r)})})}
function up(){var fs=q("f").files,d=q("dir").value,i=0;if(!fs.length)return;
function next(){if(i>=fs.length){q("st").textContent="Done.";list();return}var f=fs[i++];var x=new XMLHttpRequest();x.open("POST","/api/put?dir="+d+"&name="+encodeURIComponent(f.name));x.setRequestHeader("X-Pin",P);
x.upload.onprogress=function(e){if(e.lengthComputable){q("fill").style.width=(100*e.loaded/e.total)+"%";q("st").textContent=f.name+": "+mb(e.loaded)+" of "+mb(e.total)}};
x.onload=function(){q("st").textContent=x.status==200?f.name+" sent.":f.name+": "+x.responseText;next()};x.onerror=function(){q("st").textContent="Upload failed."};x.send(f)}
next()}
</script></body></html>"""
