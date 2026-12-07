package io.github.summers_aaron.halo3;

import android.app.Activity;
import android.os.Build;
import android.view.Display;
import java.util.LinkedHashMap;
import java.util.Map;

final class DisplayResolutions {
    static { System.loadLibrary("halo3_settings"); }
    private static native String[] choices(int width, int height, String current);
    private static native int defaultWidth(int width, int height);

    @SuppressWarnings("deprecation")
    static Display.Mode mode(Activity activity) {
        Display display = Build.VERSION.SDK_INT >= 30 ? activity.getDisplay() : activity.getWindowManager().getDefaultDisplay();
        return display.getMode();
    }

    final String selected;
    final Map<String, String> labels = new LinkedHashMap<>();

    DisplayResolutions(Activity activity, GameIni ini) {
        Display.Mode mode = mode(activity);
        int w = Math.max(mode.getPhysicalWidth(), mode.getPhysicalHeight());
        int h = Math.min(mode.getPhysicalWidth(), mode.getPhysicalHeight());
        int tier = defaultWidth(w, h);
        String fallback = tier > 0 ? tier + "x720" : "native";
        String value = ini.get("display", "resolution", fallback).trim();
        selected = value.isEmpty() || value.equalsIgnoreCase("native") ? "native" :
                value.replaceAll("^0*([0-9]+)\\s*[xX]\\s*0*([0-9]+)$", "$1x$2");
        String[] pairs = choices(w, h, selected);
        for (int i = 0; i < pairs.length; i += 2) labels.put(pairs[i], pairs[i + 1]);
        if (!labels.containsKey(selected)) labels.put(selected, selected);
    }
}
