package io.github.balaurent.balatrovr.host;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.zip.*;

/** On-device version of read_game() + patch_game() from build_host.py. Run off the UI thread. */
public final class GameImporter {
    private static final String VERSION = "1.0.1o";

    /** Builds the patched game.love from the user's Balatro.exe. */
    public static void importGame(File exe, InputStream bridgeLua, File outLove) throws IOException {
        File zip = new File(outLove.getPath() + ".zip.tmp");
        File tmp = new File(outLove.getPath() + ".tmp");
        try {
            stripExe(exe, zip);
            Map<String, byte[]> files = new LinkedHashMap<>();
            try (ZipFile z = new ZipFile(zip)) {
                for (ZipEntry e : Collections.list(z.entries())) {
                    if (e.isDirectory()) continue;
                    try (InputStream in = z.getInputStream(e)) {
                        files.put(e.getName(), readAll(in));
                    }
                }
            }
            checkVersion(files);
            patchGame(files);
            files.put("BalatroVRBridge.lua", readAll(bridgeLua));
            try (ZipOutputStream out = new ZipOutputStream(new FileOutputStream(tmp))) {
                for (Map.Entry<String, byte[]> f : files.entrySet()) {
                    out.putNextEntry(new ZipEntry(f.getKey()));
                    out.write(f.getValue());
                    out.closeEntry();
                }
            }
            if (!tmp.renameTo(outLove)) throw new IOException("Impossible d'écrire " + outLove);
        } finally {
            zip.delete();
            tmp.delete();
        }
    }

    /** Copies only the zip appended to the exe: Android's ZipFile may refuse the prefix. */
    private static void stripExe(File exe, File out) throws IOException {
        try (RandomAccessFile f = new RandomAccessFile(exe, "r")) {
            int n = (int) Math.min(f.length(), 65557); // end record + longest comment
            byte[] tail = new byte[n];
            f.seek(f.length() - n);
            f.readFully(tail);
            for (int i = n - 22; i >= 0; i--) {
                if (tail[i] != 'P' || tail[i + 1] != 'K' || tail[i + 2] != 5 || tail[i + 3] != 6) continue;
                long end = f.length() - n + i;
                long start = end - le32(tail, i + 12) - le32(tail, i + 16);
                if (start < 0) break;
                f.seek(start);
                try (OutputStream o = new FileOutputStream(out)) {
                    byte[] buf = new byte[65536];
                    for (int r; (r = f.read(buf)) > 0; ) o.write(buf, 0, r);
                }
                return;
            }
        }
        throw new IOException("Ce fichier n'est pas un Balatro.exe valide.");
    }

    private static long le32(byte[] b, int p) {
        return (b[p] & 0xffL) | (b[p + 1] & 0xffL) << 8 | (b[p + 2] & 0xffL) << 16 | (b[p + 3] & 0xffL) << 24;
    }

    private static byte[] readAll(InputStream in) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[65536];
        for (int r; (r = in.read(buf)) > 0; ) out.write(buf, 0, r);
        return out.toByteArray();
    }

    private static void checkVersion(Map<String, byte[]> files) throws IOException {
        String found = text(files, "version.jkr").split("\\R", 2)[0].trim();
        if (!found.startsWith(VERSION))
            throw new IOException("Version " + found + " non prise en charge (attendue : " + VERSION + ").");
    }

    private static String text(Map<String, byte[]> files, String name) throws IOException {
        byte[] data = files.get(name);
        if (data == null) throw new IOException(name + " absent de Balatro.exe");
        return new String(data, StandardCharsets.UTF_8);
    }

    private static void put(Map<String, byte[]> files, String name, String text) {
        files.put(name, text.getBytes(StandardCharsets.UTF_8));
    }

    /** Replaces old, which must occur exactly once (or at least once with firstOnly). */
    private static String patch(String t, String old, String neu, boolean firstOnly, String name) throws IOException {
        int i = t.indexOf(old);
        if (i < 0 || (!firstOnly && t.indexOf(old, i + old.length()) >= 0))
            throw new IOException(name + " : point de patch introuvable ou ambigu : " + old.trim());
        return t.substring(0, i) + neu + t.substring(i + old.length());
    }

    private static String patch(String t, String old, String neu, String name) throws IOException {
        return patch(t, old, neu, false, name);
    }

    private static void patchGame(Map<String, byte[]> files) throws IOException {
        String flags = "    if love.system.getOS() == 'Android' then\n"
            + "        self.F_SAVE_TIMER = 5\n"
            + "        self.F_DISCORD = true\n"
            + "        self.F_NO_ACHIEVEMENTS = true\n"
            + "        self.F_CRASH_REPORTS = false\n"
            + "        self.F_SOUND_THREAD = true\n"
            + "        self.F_VIDEO_SETTINGS = false\n"
            + "        self.F_ENGLISH_ONLY = false\n"
            + "        self.F_QUIT_BUTTON = false\n"
            + "    end\n";
        String win = "    if love.system.getOS() == 'Windows' then\n";

        String t = text(files, "globals.lua");
        t = patch(t, win, flags + win, "globals.lua");
        put(files, "globals.lua", patch(t, "crt = 70,", "crt = 0,", "globals.lua"));

        put(files, "game.lua", patch(text(files, "game.lua"),
            "        love.graphics.setShader( G.SHADERS['CRT'])\n", "\n", "game.lua"));

        String fs = "resources/shaders/flame.fs";
        t = text(files, fs).replace("\r\n", "\n");
        t = patch(t, "#endif\n", "#endif\n#ifdef GL_ES\n\tprecision MY_HIGHP_OR_MEDIUMP float;\n#endif\n", true, fs);
        put(files, fs, patch(t,
            "vec4 effect( vec4 colour, Image texture, vec2 texture_coords, vec2 screen_coords )",
            "mediump vec4 effect( mediump vec4 colour, Image texture, mediump vec2 texture_coords, mediump vec2 screen_coords )",
            fs));

        t = patch(text(files, "main.lua"), "G.FPS_CAP = G.FPS_CAP or 500", "G.FPS_CAP = 60", "main.lua");
        put(files, "main.lua", t
            + "\n-- Balatro in VR (Quest host): the bridge, loaded after every game file\nrequire(\"BalatroVRBridge\")\n");
    }
}
