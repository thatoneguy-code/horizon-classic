package com.godot.game;

import android.app.usage.UsageStats;
import android.app.usage.UsageStatsManager;
import android.content.Context;
import android.util.Log;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.Map;

/**
 * Which apps were really in front lately, newest first, from Android's usage statistics (same "Usage access" permission the
 * return watcher uses). Lets the dock's "recent apps" include apps opened any way, not only from OldUI-Go's own Library.
 * Read-only; returns {"access":false,...} when the permission isn't granted.
 */
final class RecentUsage {
    private static final String TAG = "OldUI-RecentUsage";
    private RecentUsage() {}

    static String json(Context c) {
        if (!AutoReturn.usageAccess(c)) {
            return "{\"access\":false,\"apps\":[]}";
        }
        try {
            UsageStatsManager usm = (UsageStatsManager) c.getSystemService(Context.USAGE_STATS_SERVICE);
            if (usm == null) {
                return "{\"access\":true,\"apps\":[],\"error\":\"no UsageStatsManager\"}";
            }
            long now = System.currentTimeMillis();
            Map<String, UsageStats> m = usm.queryAndAggregateUsageStats(now - 14L * 86400000L, now);
            List<UsageStats> list = new ArrayList<>();
            if (m != null) {
                for (UsageStats u : m.values()) {
                    if (u.getLastTimeUsed() > 0 && !u.getPackageName().equals(c.getPackageName())) {
                        list.add(u);
                    }
                }
            }
            Collections.sort(list, new Comparator<UsageStats>() {
                @Override
                public int compare(UsageStats a, UsageStats b) {
                    return Long.compare(b.getLastTimeUsed(), a.getLastTimeUsed());
                }
            });
            StringBuilder sb = new StringBuilder("{\"access\":true,\"apps\":[");
            int n = 0;
            for (UsageStats u : list) {
                if (n >= 40) {
                    break;
                }
                if (n > 0) {
                    sb.append(',');
                }
                sb.append("{\"p\":\"").append(u.getPackageName().replace("\"", "")).append("\",\"t\":").append(u.getLastTimeUsed()).append('}');
                n++;
            }
            return sb.append("]}").toString();
        } catch (Throwable t) {
            Log.w(TAG, "usage query failed", t);
            return "{\"access\":true,\"apps\":[],\"error\":\"" + String.valueOf(t.getMessage()).replace("\"", "'") + "\"}";
        }
    }
}
