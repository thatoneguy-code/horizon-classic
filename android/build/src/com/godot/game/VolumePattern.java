package com.godot.game;

/**
 * Stage YZ.5: the "open the menu" gesture for the volume rocker. It fires after {@code need} volume CHANGES in a row that
 * alternate direction (down, up, down, up) inside {@code windowMs}. Alternating means the volume ends within one step of where it
 * started, and it works at the loudest and quietest settings too (the first change simply has to be the one that is possible).
 * Pressing the same direction several times, which is what normal volume use looks like, never fires. Pure Java so a PC test can run it.
 */
final class VolumePattern {
    private final int need;
    private final long windowMs;
    private final long[] times;
    private int count = 0;
    private int lastDir = 0;

    VolumePattern(int need, long windowMs) {
        this.need = Math.max(2, need);
        this.windowMs = Math.max(500L, windowMs);
        this.times = new long[this.need];
    }

    /** dir: +1 louder, -1 quieter, 0 ignored. Returns true on the change that completes the pattern (then it starts over). */
    boolean feed(long t, int dir) {
        if (dir == 0) {
            return false;
        }
        shiftOld(t);
        if (count > 0 && dir == lastDir) {
            count = 0;   // same direction twice is normal volume use: start a new run from this change
        }
        times[count++] = t;
        lastDir = dir;
        if (count >= need) {
            count = 0;
            lastDir = 0;
            return true;
        }
        return false;
    }

    private void shiftOld(long now) {
        int drop = 0;
        while (drop < count && now - times[drop] > windowMs) {
            drop++;
        }
        for (int i = drop; i < count; i++) {
            times[i - drop] = times[i];
        }
        count -= drop;
    }

    void reset() {
        count = 0;
        lastDir = 0;
    }

    int progress() {
        return count;
    }
}
