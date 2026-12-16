package com.kingatdhe.godseed.notify;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Shows a notification when its alarm goes off, and sets the alarms again after a restart or an app update. */
public class Receiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        if (Scheduler.ACTION_SHOW.equals(i.getAction())) {
            Scheduler.fire(c, i.getIntExtra("id", -1));
        } else {
            Scheduler.restore(c);
        }
    }
}
