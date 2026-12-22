package io.github.balaurent.balatrovr.host;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

/** Launcher: imports the user's Balatro.exe once, then starts HostActivity. */
public class ImportActivity extends Activity {
    private static final int PICK = 1;
    private TextView status;
    private Button button;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        layout.setGravity(Gravity.CENTER);
        layout.setPadding(48, 48, 48, 48);
        status = new TextView(this);
        status.setTextSize(20);
        status.setGravity(Gravity.CENTER);
        button = new Button(this);
        button.setText("Choisir Balatro.exe");
        button.setOnClickListener(v -> startActivityForResult(
                new Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("*/*"), PICK));
        layout.addView(status);
        layout.addView(button);
        setContentView(layout);

        File exe = new File(getFilesDir(), "Balatro.exe");
        // fallback without the picker: Android/data/<package>/files/Balatro.exe, copied over USB
        File dir = getExternalFilesDir(null);
        File dropped = dir == null ? null : new File(dir, "Balatro.exe");

        if (game().exists() && stamp() == installStamp()) start();
        else if (exe.exists()) run(null); // app updated: rebuild with the new bridge
        else if (dropped != null && dropped.exists()) run(Uri.fromFile(dropped));
        else status.setText("Copiez Balatro.exe (Steam, 1.0.1o) sur le casque, puis choisissez-le.");
    }

    @Override
    protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request == PICK && result == RESULT_OK && data != null) run(data.getData());
    }

    private File game() {
        return new File(getFilesDir(), "game.love");
    }

    private long stamp() {
        return getPreferences(MODE_PRIVATE).getLong("stamp", 0);
    }

    private long installStamp() {
        try {
            return getPackageManager().getPackageInfo(getPackageName(), 0).lastUpdateTime;
        } catch (android.content.pm.PackageManager.NameNotFoundException e) {
            throw new IllegalStateException(e);
        }
    }

    /** source == null rebuilds from the private copy of the exe. */
    private void run(Uri source) {
        button.setEnabled(false);
        status.setText("Préparation du jeu…");
        new Thread(() -> {
            File exe = new File(getFilesDir(), "Balatro.exe");
            File candidate = new File(getFilesDir(), "Balatro.exe.new");
            try {
                if (source != null) {
                    try (InputStream in = getContentResolver().openInputStream(source);
                         OutputStream out = new FileOutputStream(candidate)) {
                        byte[] buf = new byte[65536];
                        for (int r; (r = in.read(buf)) > 0; ) out.write(buf, 0, r);
                    }
                }
                try (InputStream bridge = getAssets().open("BalatroVRBridge.lua")) {
                    GameImporter.importGame(source != null ? candidate : exe, bridge, game());
                }
                // keep the copy only once the import worked
                if (source != null && !candidate.renameTo(exe)) throw new IOException("Copie impossible");
                getPreferences(MODE_PRIVATE).edit().putLong("stamp", installStamp()).apply();
                runOnUiThread(this::start);
            } catch (Exception e) {
                Log.e("BalatroVRHost", "import failed", e);
                candidate.delete();
                runOnUiThread(() -> {
                    status.setText("Échec : " + e.getMessage());
                    button.setEnabled(true);
                });
            }
        }).start();
    }

    private void start() {
        startActivity(new Intent(this, HostActivity.class)
                .setAction(Intent.ACTION_MAIN)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        finish();
    }
}
