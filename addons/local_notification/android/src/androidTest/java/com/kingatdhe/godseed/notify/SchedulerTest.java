package com.kingatdhe.godseed.notify;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import android.app.NotificationManager;
import android.content.Context;
import android.os.Build;
import android.service.notification.StatusBarNotification;

import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;

import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;

/** Runs on an emulator in GitHub Actions: real alarms, real notifications. */
@RunWith(AndroidJUnit4.class)
public class SchedulerTest {
    private Context c;
    private NotificationManager nm;

    @Before
    public void setUp() {
        c = InstrumentationRegistry.getInstrumentation().getTargetContext();
        nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        if (Build.VERSION.SDK_INT >= 33) {
            InstrumentationRegistry.getInstrumentation().getUiAutomation()
                    .grantRuntimePermission(c.getPackageName(), "android.permission.POST_NOTIFICATIONS");
        }
        Scheduler.cancelAll(c);
    }

    private static Scheduler.Item in(int id, int seconds, boolean alert) {
        return new Scheduler.Item(id, "Title " + id, "Text \"" + id + "\"", System.currentTimeMillis() + seconds * 1000L,
                alert);
    }

    private StatusBarNotification waitFor(int id, int seconds) throws InterruptedException {
        for (int i = 0; i < seconds * 4; i++) {
            for (StatusBarNotification s : nm.getActiveNotifications()) {
                if (s.getId() == id) {
                    return s;
                }
            }
            Thread.sleep(250);
        }
        return null;
    }

    @Test
    public void anAlarmShowsItsNotification() throws InterruptedException {
        Scheduler.add(c, in(1, 5, false));
        Scheduler.add(c, in(2, 6, true));
        assertEquals("nothing early for news", null, waitFor(1, 1));
        StatusBarNotification news = waitFor(1, 60);
        StatusBarNotification alert = waitFor(2, 60);
        assertTrue("news shown", news != null);
        assertTrue("attack alert shown", alert != null);
        assertEquals("Title 1", news.getNotification().extras.getString("android.title"));
        assertEquals(Scheduler.CHANNEL_NEWS, news.getNotification().getChannelId());
        assertEquals(Scheduler.CHANNEL_ATTACK, alert.getNotification().getChannelId());
        assertTrue("nothing left planned", Scheduler.load(c).isEmpty());
    }

    @Test
    public void cancelAllStopsWhatIsPlanned() throws InterruptedException {
        Scheduler.add(c, in(3, 4, false));
        assertEquals(1, Scheduler.load(c).size());
        Scheduler.cancelAll(c);
        assertTrue(Scheduler.load(c).isEmpty());
        assertEquals(null, waitFor(3, 15));
    }

    @Test
    public void restoreShowsWhatWasMissed() throws InterruptedException {
        Scheduler.add(c, in(4, 3600, false));
        Scheduler.add(c, in(5, 3600, false));
        assertEquals(2, Scheduler.load(c).size());
        // as after a restart: the list is there, one is overdue
        c.getSharedPreferences("godseed_notifications", Context.MODE_PRIVATE).edit().putString("planned",
                "[{\"id\":4,\"title\":\"Title 4\",\"text\":\"t\",\"at\":" + (System.currentTimeMillis() - 60000)
                        + ",\"alert\":false}]").commit();
        new Receiver().onReceive(c, new android.content.Intent(android.content.Intent.ACTION_BOOT_COMPLETED));
        assertTrue("the missed one is shown", waitFor(4, 60) != null);
    }
}
