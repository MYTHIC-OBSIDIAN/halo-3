package io.github.summers_aaron.halo3;

import java.io.*;
import java.nio.*;
import java.nio.channels.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

final class Xdvdfs {
    private static final int SECTOR = 2048;
    private static final long[] BASES = {0, 0x0fd90000, 0x02080000, 0x18300000};
    private static final String MAGIC = "MICROSOFT*XBOX*MEDIA";
    private final FileChannel channel;
    private final Set<Long> directories = new HashSet<>();
    private final long length;
    private long base;
    private int nodes;

    Xdvdfs(FileChannel channel) throws IOException {
        this.channel = channel;
        length = channel.size();
        if (length == 0) throw new IOException("Save the ISO on this device and choose the local copy so it can be read by sector.");
    }

    void scan(DiscImport disc, DiscImport.Progress progress) throws IOException {
        for (long offset : BASES) {
            long descriptor = offset + 32 * SECTOR;
            if (descriptor + SECTOR > length) continue;
            ByteBuffer header = read(descriptor, SECTOR);
            if (magic(header, 0) && magic(header, 0x7ec)) {
                base = offset;
                directory(disc, progress, "", unsigned(header, 20), unsigned(header, 24), 0);
                return;
            }
        }
        throw new IOException("No Xbox game partition found. Choose an uncompressed Xbox 360 disc ISO.");
    }

    private static boolean magic(ByteBuffer bytes, int at) {
        for (int i = 0; i < MAGIC.length(); i++) if (bytes.get(at + i) != MAGIC.charAt(i)) return false;
        return true;
    }
    private static long unsigned(ByteBuffer b, int at) { return Integer.toUnsignedLong(b.getInt(at)); }
    private ByteBuffer read(long at, int size) throws IOException {
        ByteBuffer buf = ByteBuffer.allocate(size).order(ByteOrder.LITTLE_ENDIAN);
        while (buf.hasRemaining()) {
            if (channel.read(buf, at + buf.position()) <= 0) throw new EOFException("Incomplete Xbox disc image.");
        }
        return buf;
    }

    private void directory(DiscImport disc, DiscImport.Progress progress, String prefix,
                           long sector, long size, int depth) throws IOException {
        if (size == 0) return;
        long offset = base + sector * SECTOR;
        if (depth > 16 || size > 1024 * 1024 || size > length - offset || !directories.add(sector))
            throw new IOException("Invalid Xbox directory table.");
        ByteBuffer table = read(offset, (int)size);
        ArrayDeque<Integer> pending = new ArrayDeque<>();
        BitSet visited = new BitSet();
        pending.push(0);
        while (!pending.isEmpty()) {
            int at = pending.pop();
            if (at + 14 > size || visited.get(at) || ++nodes > 100000) throw new IOException("Invalid Xbox directory entry.");
            visited.set(at);
            int left = Short.toUnsignedInt(table.getShort(at));
            if (left == 0xffff) continue;
            int right = Short.toUnsignedInt(table.getShort(at + 2));
            if (left != 0) pending.push(left * 4);
            if (right != 0) pending.push(right * 4);
            long child = unsigned(table, at + 4), bytes = unsigned(table, at + 8);
            int nameSize = Byte.toUnsignedInt(table.get(at + 13));
            if (at + 14 + nameSize > size) throw new IOException("Invalid Xbox file name.");
            String path = prefix + DiscImport.component(new String(table.array(), at + 14, nameSize, StandardCharsets.ISO_8859_1));
            progress.show("Reading disc directory", 0, -1);
            if ((table.get(at + 12) & 0x10) != 0) {
                if (disc.directory(path)) directory(disc, progress, path + "/", child, bytes, depth + 1);
            } else {
                long start = base + child * SECTOR;
                if (bytes > 0 && bytes > length - start) throw new IOException("Truncated disc file: " + path);
                disc.add(path, bytes, (out, buffer, tick) ->
                        DiscImport.copy(Channels.newInputStream(channel.position(start)), out, bytes, buffer, tick));
            }
        }
    }
}
