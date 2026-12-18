package com.kingatdhe.godseed.notify;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/** Planned notifications: kept in SharedPreferences, one alarm each. Knows nothing of Godot, so it can be tested alone. */
final class Scheduler {
    static final String ACTION_SHOW = "com.kingatdhe.godseed.notify.SHOW";
    static final String CHANNEL_NEWS = "godseed_news";
    static final String CHANNEL_ATTACK = "godseed_attack";
    /** Android may move an alarm of an app without the exact-alarm right; an attack alert may only move earlier. */
    static final long EARLY_MS = 10 * 60 * 1000L;

    static final class Item {
        final int id;
        final String title;
        final String text;
        final long at;
        final boolean alert;

        Item(int id, String title, String text, long at, boolean alert) {
            this.id = id;
            this.title = title;
            this.text = text;
            this.at = at;
            this.alert = alert;
        }
    }

    private Scheduler() {
    }

    static synchronized void add(Context c, Item n) {
        List<Item> all = load(c);
        for (int i = all.size() - 1; i >= 0; i--) {
            if (all.get(i).id == n.id) {
                all.remove(i);
            }
        }
        all.add(n);
        store(c, all);
        setAlarm(c, n);
    }

    static synchronized void cancelAll(Context c) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        for (Item n : load(c)) {
            am.cancel(alarmIntent(c, n.id));
        }
        store(c, new ArrayList<Item>());
        notifications(c).cancelAll();
    }

    /** After a restart of the phone: what is still to come gets its alarm again, what was missed is shown now. */
    static synchronized void restore(Context c) {
        for (Item n : load(c)) {
            setAlarm(c, n);
        }
    }

    static synchronized void fire(Context c, int id) {
        List<Item> all = load(c);
        for (int i = 0; i < all.size(); i++) {
            Item n = all.get(i);
            if (n.id == id) {
                all.remove(i);
                store(c, all);
                show(c, n);
                return;
            }
        }
    }

    static List<Item> load(Context c) {
        List<Item> out = new ArrayList<>();
        try {
            JSONArray a = new JSONArray(prefs(c).getString("planned", "[]"));
            for (int i = 0; i < a.length(); i++) {
                JSONObject o = a.getJSONObject(i);
                out.add(new Item(o.getInt("id"), o.getString("title"), o.getString("text"), o.getLong("at"),
                        o.getBoolean("alert")));
            }
        } catch (JSONException e) {
            out.clear();
        }
        return out;
    }

    private static void store(Context c, List<Item> all) {
        JSONArray a = new JSONArray();
        try {
            for (Item n : all) {
                a.put(new JSONObject().put("id", n.id).put("title", n.title).put("text", n.text).put("at", n.at)
                        .put("alert", n.alert));
            }
        } catch (JSONException e) {
            return;
        }
        // commit, not apply: the app may be killed right after it goes to the background
        prefs(c).edit().putString("planned", a.toString()).commit();
    }

    private static void setAlarm(Context c, Item n) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        PendingIntent pi = alarmIntent(c, n.id);
        long now = System.currentTimeMillis();
        if (!n.alert) {
            wakeAround(am, n.at, pi);
        } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, n.at, pi);
                } else {
                    am.setExact(AlarmManager.RTC_WAKEUP, n.at, pi);
                }
            } catch (SecurityException e) {  // the right was taken back in between
                wakeAround(am, n.at, pi);
            }
        } else {
            // The window ends when the alert is due. Android widens windows under 10 minutes to 75% of the wait before
            // them, so for a near alert the window takes 3/7 of the time left (75% of the other 4/7).
            long early = Math.min(EARLY_MS, (n.at - now) * 3 / 7);
            if (early > 0) {
                am.setWindow(AlarmManager.RTC_WAKEUP, n.at - early, early, pi);
            } else {
                wakeAround(am, n.at, pi);   // overdue, as after a restart of the phone
            }
        }
    }

    private static void wakeAround(AlarmManager am, long at, PendingIntent pi) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
        } else {
            am.set(AlarmManager.RTC_WAKEUP, at, pi);
        }
    }

    private static void show(Context c, Item n) {
        NotificationManager nm = notifications(c);
        String channel = n.alert ? CHANNEL_ATTACK : CHANNEL_NEWS;
        Notification.Builder b;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(new NotificationChannel(channel, c.getString(n.alert ? R.string.godseed_notify_channel_attacks : R.string.godseed_notify_channel_news),
                    n.alert ? NotificationManager.IMPORTANCE_HIGH : NotificationManager.IMPORTANCE_DEFAULT));
            b = new Notification.Builder(c, channel);
        } else {
            b = new Notification.Builder(c);
            b.setPriority(n.alert ? Notification.PRIORITY_HIGH : Notification.PRIORITY_DEFAULT);
        }
        b.setSmallIcon(R.drawable.godseed_notify).setColor(0xFFE0A030).setContentTitle(n.title).setContentText(n.text)
                .setStyle(new Notification.BigTextStyle().bigText(n.text)).setAutoCancel(true);
        Intent open = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        if (open != null) {
            b.setContentIntent(PendingIntent.getActivity(c, 0, open, flags()));
        }
        nm.notify(n.id, b.build());
    }

    private static PendingIntent alarmIntent(Context c, int id) {
        Intent i = new Intent(c, Receiver.class).setAction(ACTION_SHOW).putExtra("id", id);
        return PendingIntent.getBroadcast(c, id, i, flags());
    }

    private static int flags() {
        return PendingIntent.FLAG_UPDATE_CURRENT
                | (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M ? PendingIntent.FLAG_IMMUTABLE : 0);
    }

    private static NotificationManager notifications(Context c) {
        return (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
    }

    private static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences("godseed_notifications", Context.MODE_PRIVATE);
    }
}
