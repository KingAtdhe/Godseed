package com.kingatdhe.godseed.notify;

import android.app.Activity;
import android.content.Context;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** The "LocalNotification" singleton that scripts/game/notify.gd talks to. */
public class LocalNotificationPlugin extends GodotPlugin {
    public LocalNotificationPlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "LocalNotification";
    }

    /** Shows a notification `seconds` from now, also when the game is closed. `alert`: an attack. */
    @UsedByGodot
    public void show(String title, String text, int seconds, int id, boolean alert) {
        Context c = context();
        if (c != null) {
            Scheduler.add(c, new Scheduler.Item(id, title, text, System.currentTimeMillis() + seconds * 1000L, alert));
        }
    }

    /** Drops everything planned and clears what is already shown. */
    @UsedByGodot
    public void cancelAll() {
        Context c = context();
        if (c != null) {
            Scheduler.cancelAll(c);
        }
    }

    private Context context() {
        Activity a = getActivity();
        return a == null ? null : a.getApplicationContext();
    }
}
