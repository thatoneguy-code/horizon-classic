# Performance benchmark (PC rig)

`rt.gd` is a Godot 3.2.2 SceneTree script that loads MainLauncher.tscn and runs the commands in a steps file
(`RT_STEPS=steps.txt godot --path . -s tools/perf/rt.gd`, under `xvfb-run` on a machine without a display).
`genbench.py out.txt` writes the steps for the window benchmark (open / close / drag / resize / snap / focus /
settings pages / environments). `ftstart` ... `ftend <label>` print mean / p50 / p95 / max frame time between them,
`tm <expr>` prints how long one call took on the main thread.

The rig renders in software, so absolute milliseconds are NOT Go numbers. Only compare two runs on the same machine,
preferably interleaved (see ab-steps.txt, which flips the old and new settings back and forth 3 times).
