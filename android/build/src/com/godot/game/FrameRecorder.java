package com.godot.game;

import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaFormat;
import android.media.MediaMuxer;
import android.util.Log;
import android.view.Surface;
import java.io.File;
import java.io.RandomAccessFile;
import java.nio.ByteBuffer;

/**
 * Records the launcher's own windows into an .mp4 (H.264, no audio).
 * The scripts write each frame as raw RGBA bytes into one file in the app's private folder; this class reads that file,
 * draws it onto the encoder's input surface and writes the encoded frames with MediaMuxer. Only plain Strings and ints
 * cross the Godot bridge. This records OldUI-Go's own screen; it cannot record other apps or the 3D room.
 */
final class FrameRecorder {
    private static final String TAG = "OldUIRec";
    private MediaCodec codec;
    private MediaMuxer muxer;
    private Surface surface;
    private Bitmap bmp;
    private byte[] raw;
    private int w, h, track = -1;
    private boolean muxing = false;
    private int frames = 0;
    private String outPath = "";
    private final MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();

    /** "" when started, otherwise a short reason. */
    synchronized String start(String path, int width, int height, int fps, int bitrate) {
        stopQuiet();
        try {
            w = width;
            h = height;
            outPath = path;
            File f = new File(path);
            File dir = f.getParentFile();
            if (dir != null && !dir.exists()) dir.mkdirs();
            MediaFormat fmt = MediaFormat.createVideoFormat("video/avc", w, h);
            fmt.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface);
            fmt.setInteger(MediaFormat.KEY_BIT_RATE, bitrate);
            fmt.setInteger(MediaFormat.KEY_FRAME_RATE, fps);
            fmt.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2);
            codec = MediaCodec.createEncoderByType("video/avc");
            codec.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE);
            surface = codec.createInputSurface();
            codec.start();
            muxer = new MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);
            bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
            raw = new byte[w * h * 4];
            track = -1;
            muxing = false;
            frames = 0;
            return "";
        } catch (Throwable t) {
            Log.e(TAG, "start failed", t);
            String why = t.getClass().getSimpleName() + ": " + t.getMessage();
            stopQuiet();
            return why;
        }
    }

    /** Reads one raw RGBA frame (w*h*4 bytes) from the file and encodes it. "" = ok. */
    synchronized String frame(String rawPath) {
        if (codec == null || surface == null) return "not recording";
        RandomAccessFile in = null;
        try {
            in = new RandomAccessFile(rawPath, "r");
            in.readFully(raw, 0, raw.length);
            bmp.copyPixelsFromBuffer(ByteBuffer.wrap(raw));
            Canvas c = surface.lockCanvas(null);
            try {
                c.drawBitmap(bmp, 0, 0, null);
            } finally {
                surface.unlockCanvasAndPost(c);
            }
            frames++;
            drain(false);
            return "";
        } catch (Throwable t) {
            Log.e(TAG, "frame failed", t);
            return t.getClass().getSimpleName() + ": " + t.getMessage();
        } finally {
            try {
                if (in != null) in.close();
            } catch (Exception ignored) {
            }
        }
    }

    private void drain(boolean end) {
        int spins = 0;
        while (true) {
            int idx = codec.dequeueOutputBuffer(info, end ? 10000 : 0);
            if (idx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!end) return;
                if (++spins > 300) return;   // about 3 s: give up waiting for the end of the stream
            } else if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                if (!muxing) {
                    track = muxer.addTrack(codec.getOutputFormat());
                    muxer.start();
                    muxing = true;
                }
            } else if (idx >= 0) {
                ByteBuffer buf = codec.getOutputBuffer(idx);
                if ((info.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) info.size = 0;
                if (info.size > 0 && muxing && buf != null) {
                    buf.position(info.offset);
                    buf.limit(info.offset + info.size);
                    muxer.writeSampleData(track, buf, info);
                }
                codec.releaseOutputBuffer(idx, false);
                if ((info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) return;
            }
        }
    }

    /** Finishes the file. Returns the path, or "ERR:" + reason. */
    synchronized String stop() {
        if (codec == null) return "ERR:not recording";
        String result = outPath;
        try {
            codec.signalEndOfInputStream();
            drain(true);
            if (!muxing || frames == 0) result = "ERR:no frames were recorded";
        } catch (Throwable t) {
            Log.e(TAG, "stop failed", t);
            result = "ERR:" + t.getClass().getSimpleName() + ": " + t.getMessage();
        }
        stopQuiet();
        return result;
    }

    synchronized int frameCount() {
        return frames;
    }

    synchronized boolean active() {
        return codec != null;
    }

    private void stopQuiet() {
        try {
            if (codec != null) codec.stop();
        } catch (Throwable ignored) {
        }
        try {
            if (codec != null) codec.release();
        } catch (Throwable ignored) {
        }
        try {
            if (muxer != null && muxing) muxer.stop();
        } catch (Throwable ignored) {
        }
        try {
            if (muxer != null) muxer.release();
        } catch (Throwable ignored) {
        }
        try {
            if (surface != null) surface.release();
        } catch (Throwable ignored) {
        }
        codec = null;
        muxer = null;
        surface = null;
        bmp = null;
        raw = null;
        muxing = false;
    }
}
