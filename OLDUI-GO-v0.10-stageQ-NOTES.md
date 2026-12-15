# Stage Q notes - smoothness

Supersedes J-P. Install: copy over, import, re-export the APK, `adb install -r`. About says 0.10-stageQ.

Read OLDUI-GO-PERFORMANCE.md for the measurements. All numbers come from the PC rig with software rendering; **nothing was measured on the Go**.

Things to check when you are back (please tell me what you see):
1. Does dragging / resizing / opening windows feel smoother than Stage O? Is anything ever stale (a hover highlight that doesn't appear, a progress bar that updates late)? Idle windows refresh 4x/s, a window you point at updates every frame.
2. Settings > Experimental Lab: "Debug key console" and "Sharper UI edges (2x MSAA)" are both OFF now. Turn MSAA on if UI text edges look worse to you on the Go.
3. Pick Classic Home from Settings > Personalization: the screen should keep running while it loads (the background stays dark for a moment) instead of freezing.
