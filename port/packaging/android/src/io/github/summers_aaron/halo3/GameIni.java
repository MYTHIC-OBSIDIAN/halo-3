package io.github.summers_aaron.halo3;

import java.io.*;
import java.nio.ByteBuffer;
import java.nio.charset.*;
import java.nio.file.*;
import java.util.regex.*;

final class GameIni {
    private static final int LIMIT = 32768; // port_config.c
    private static final Pattern LINE = Pattern.compile("[^\\r\\n]+|\\r\\n|[\\r\\n]");
    private static final Pattern SECTION = Pattern.compile("^\\s*\\[\\s*([^\\]]+?)\\s*\\]");
    private String text;
    private Charset encoding = StandardCharsets.UTF_8;
    final File file;
    GameIni(File file) throws IOException {
        this.file = file;
        if (file.length() > LIMIT) throw new IOException("halo3.ini exceeds the game's 32 KiB limit.");
        byte[] bytes = file.exists() ? Files.readAllBytes(file.toPath()) : new byte[0];
        try {
            text = encoding.newDecoder().decode(ByteBuffer.wrap(bytes)).toString();
        } catch (CharacterCodingException legacy) {
            // Round-trip comments from older editors byte-for-byte.
            encoding = StandardCharsets.ISO_8859_1;
            text = new String(bytes, encoding);
        }
    }

    // Match the native parser: last assignment wins, quotes can enclose comment
    // characters, and an unquoted comment starts at a whitespace boundary.
    private static final class Field {
        int start = -1, end, insert = -1;
    }
    private Field find(String section, String key) {
        Field f = new Field();
        boolean active = false;
        Matcher lines = LINE.matcher(text);
        while (lines.find()) {
            int at = lines.start();
            String line = lines.group();
            if (at == 0 && line.startsWith("\ufeff")) { at++; line = line.substring(1); }
            Matcher heading = SECTION.matcher(line);
            if (heading.find()) active = heading.group(1).trim().equalsIgnoreCase(section);
            if (!active) continue;
            f.insert = lines.end();
            int equals = line.indexOf('=');
            if (equals < 0 || !line.substring(0, equals).trim().equalsIgnoreCase(key)) continue;
            int first = equals + 1, end = line.length();
            while (first < end && Character.isWhitespace(line.charAt(first))) first++;
            if (first < end && line.charAt(first) == '"') {
                int close = line.indexOf('"', first + 1);
                if (close >= 0) end = close + 1;
            } else {
                for (int i = first; i < end; i++) {
                    if ((line.charAt(i) == ';' || line.charAt(i) == '#') &&
                            (i == first || Character.isWhitespace(line.charAt(i - 1)))) { end = i; break; }
                }
                while (end > first && Character.isWhitespace(line.charAt(end - 1))) end--;
            }
            f.start = at + first;
            f.end = at + end;
        }
        return f;
    }

    String get(String section, String key, String fallback) {
        Field f = find(section, key);
        if (f.start < 0) return fallback;
        String s = text.substring(f.start, f.end);
        return s.length() >= 2 && s.startsWith("\"") && s.endsWith("\"") ? s.substring(1, s.length() - 1) : s;
    }
    void set(String section, String key, String value) {
        if (value.equals(get(section, key, null))) return;
        Field f = find(section, key);
        if (value.contains("#") || value.contains(";")) value = "\"" + value + "\"";
        if (f.start >= 0) {
            if (f.end < text.length() && (text.charAt(f.end) == ';' || text.charAt(f.end) == '#')) value += " ";
            text = text.substring(0, f.start) + value + text.substring(f.end);
            return;
        }
        String newline = text.contains("\r\n") ? "\r\n" : "\n";
        int at = f.insert >= 0 ? f.insert : text.length();
        String prefix = text.substring(0, at);
        if (!prefix.isEmpty() && !prefix.endsWith("\n") && !prefix.endsWith("\r")) prefix += newline;
        if (f.insert < 0) prefix += "[" + section + "]" + newline;
        text = prefix + key + " = " + value + newline + text.substring(at);
    }
    void save() throws IOException {
        if (!encoding.newEncoder().canEncode(text)) throw new IOException("Save halo3.ini as UTF-8 to use this path.");
        byte[] bytes = text.getBytes(encoding);
        if (bytes.length > LIMIT) throw new IOException("halo3.ini exceeds the game's 32 KiB limit.");
        File tmp = File.createTempFile("halo3.ini-", ".tmp", file.getParentFile());
        try {
            Files.write(tmp.toPath(), bytes);
            Files.move(tmp.toPath(), file.toPath(), StandardCopyOption.ATOMIC_MOVE);
        } finally { Files.deleteIfExists(tmp.toPath()); }
    }
}
