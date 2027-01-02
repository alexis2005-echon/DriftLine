package com.alekchi.driftline.push;

import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.util.Log;

import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.FirebaseMessaging;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Collections;
import java.util.Set;

/** Gives the game its FCM device token. The system tray shows background notifications by itself. */
public class DriftlinePush extends GodotPlugin {
    private static final String TAG = "DriftlinePush";
    private static final SignalInfo TOKEN = new SignalInfo("token_received", String.class);

    public DriftlinePush(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "DriftlinePush";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(TOKEN);
    }

    @UsedByGodot
    public void fetchToken() {
        try {
            initFirebase(getActivity().getApplicationContext());
            FirebaseMessaging.getInstance().getToken().addOnCompleteListener(task -> {
                if (task.isSuccessful() && task.getResult() != null) {
                    emitSignal(TOKEN.getName(), task.getResult());
                } else {
                    Log.w(TAG, "No FCM token", task.getException());
                }
            });
        } catch (Exception e) {
            Log.w(TAG, "Firebase is not set up", e);
        }
    }

    /** The values come from manifest meta-data written at export time, so none of them is in the repository. */
    private void initFirebase(Context context) throws PackageManager.NameNotFoundException {
        if (!FirebaseApp.getApps(context).isEmpty()) {
            return;
        }
        ApplicationInfo info = context.getPackageManager()
                .getApplicationInfo(context.getPackageName(), PackageManager.GET_META_DATA);
        Bundle meta = info.metaData;
        FirebaseApp.initializeApp(context, new FirebaseOptions.Builder()
                .setApplicationId(value(meta, "app_id"))
                .setApiKey(value(meta, "api_key"))
                .setProjectId(value(meta, "project_id"))
                .setGcmSenderId(value(meta, "sender_id"))
                .build());
    }

    /** Values carry an "s:" prefix so that Android does not read the numeric sender id as a number. */
    private static String value(Bundle meta, String key) {
        String raw = meta.getString("driftline.firebase." + key, "");
        return raw.startsWith("s:") ? raw.substring(2) : raw;
    }
}
