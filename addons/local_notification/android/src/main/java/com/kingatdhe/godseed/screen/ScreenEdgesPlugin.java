package com.kingatdhe.godseed.screen;

import android.app.Activity;
import android.content.Context;
import android.graphics.Color;
import android.hardware.display.DisplayManager;
import android.os.Handler;
import android.os.Looper;
import android.view.DisplayCutout;
import android.view.View;
import android.view.WindowInsets;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;

/**
 * Keeps the picture beside the camera hole, as builds up to Godot 4.3 had it. An app for Android 15 and later is drawn
 * under the hole whether it wants to or not, and the game's buttons stand at the screen's edges. The game itself needs to
 * know nothing: its window is that much narrower.
 */
public class ScreenEdgesPlugin extends GodotPlugin {
    private final Handler ui = new Handler(Looper.getMainLooper());
    private DisplayManager.DisplayListener listener;

    public ScreenEdgesPlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "ScreenEdges";
    }

    @Override
    public View onMainCreate(Activity activity) {
        // turning the phone from one landscape to the other moves the hole to the other side, without a new layout
        listener = new DisplayManager.DisplayListener() {
            @Override
            public void onDisplayAdded(int id) {
            }

            @Override
            public void onDisplayRemoved(int id) {
            }

            @Override
            public void onDisplayChanged(int id) {
                fitSoon();
            }
        };
        displays(activity).registerDisplayListener(listener, ui);
        fitSoon();
        return null;
    }

    @Override
    public void onMainResume() {
        fitSoon();
    }

    @Override
    public void onMainDestroy() {
        ui.removeCallbacksAndMessages(null);
        Activity a = getActivity();
        if (a != null && listener != null) {
            displays(a).unregisterDisplayListener(listener);
        }
        listener = null;
    }

    private static DisplayManager displays(Context c) {
        return (DisplayManager) c.getSystemService(Context.DISPLAY_SERVICE);
    }

    /** The window learns its new edges a little after the display has turned. */
    private void fitSoon() {
        ui.post(this::fit);
        ui.postDelayed(this::fit, 300);
        ui.postDelayed(this::fit, 1500);
    }

    private void fit() {
        Activity a = getActivity();
        if (a == null) {
            return;
        }
        View content = a.findViewById(android.R.id.content);
        WindowInsets insets = a.getWindow().getDecorView().getRootWindowInsets();
        if (content == null || insets == null) {
            return;
        }
        DisplayCutout hole = insets.getDisplayCutout();
        int left = hole == null ? 0 : hole.getSafeInsetLeft();
        int right = hole == null ? 0 : hole.getSafeInsetRight();
        if (content.getPaddingLeft() != left || content.getPaddingRight() != right) {
            content.setBackgroundColor(Color.BLACK);
            content.setPadding(left, 0, right, 0);
        }
    }
}
