import sys
L=[]
a=L.append
def seg(name, setup, frames_ops, settle=40):
    a("wait 5")
    a("ftstart")
    for op in setup: a(op)
    for op in frames_ops: a(op)
    a("wait %d"%settle)
    a("ftend "+name)
a("wait 40")
a("gap 0")
a("eval recovery.set_safe_mode(false)")
a("wait 60")
# idle baseline with only launcher
seg("idle launcher only", [], ["wait 60"], 0)
# first-time opens (cold)
seg("cold open Files", ["tm _on_Tab_pressed(\"files\")"], [])
seg("cold open Gallery", ["tm _on_Tab_pressed(\"gallery\")"], [])
seg("cold open Browser (3rd, drops oldest)", ["tm _on_Tab_pressed(\"browser\")"], [])
seg("idle 3 windows", [], ["wait 60"], 0)
# move: 60 frames of drag
mv=[]
for i in range(60):
    mv.append("eval windows.debug_set_pose(\"files\", %.3f, %.3f)"%(0.3*i/60.0, 1.5))
seg("drag window (60 frames)", [], mv)
rs=[]
for i in range(40):
    rs.append("eval windows.wins[\"files\"].set(\"size\", %.3f)"%(1.0+0.01*i))
    rs.append("eval windows.apply_all()")
seg("resize window (40 frames)", [], rs)
seg("snap layout side", ["tm windows.set_layout(\"side\")"], [])
seg("snap layout three", ["tm windows.set_layout(\"three\")"], [])
seg("snap layout free", ["tm windows.set_layout(\"free\")"], [])
sw=[]
for i in range(6):
    sw.append("tm windows.focus(\"%s\")"%["launcher","files","gallery"][i%3])
    sw.append("wait 8")
seg("focus switch x6", [], sw, 10)
seg("minimize+restore files", ["tm windows.minimize(\"files\")","wait 20","tm windows.show_window(\"files\")"], [])
seg("close gallery", ["tm windows.close_window(\"gallery\")"], [])
seg("reopen gallery", ["tm _on_Tab_pressed(\"gallery\")"], [])
pg=[]
for p in ["system","personalization","store","wifi","display","experimental","windows","storage"]:
    pg.append("tm settings_pages.show_page(\"%s\")"%p)
    pg.append("wait 6")
seg("settings pages x8", ["tm _on_Tab_pressed(\"settings_page\")"], pg, 10)
seg("apps tab", ["tm _on_Tab_pressed(\"apps\")"], [])
seg("env switch Bubbles", ["tm env_manager.apply_env(\"bubbles\")"] if False else ["tm set_background_style(\"env_bubbles\")"], [], 60)
seg("env switch Desert Trance", ["tm set_background_style(\"env_desert-trance\")"], [], 60)
seg("env back to default", ["tm set_background_style(\"default\")"], [], 40)
a("wait 5")
open(sys.argv[1],"w").write("\n".join(L)+"\n")
