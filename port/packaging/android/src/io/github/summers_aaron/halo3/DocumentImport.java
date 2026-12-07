package io.github.summers_aaron.halo3;

import android.content.ContentResolver;
import android.database.Cursor;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.provider.DocumentsContract;
import android.provider.DocumentsContract.Document;
import java.io.*;
import java.util.*;

final class DocumentImport {
    static void iso(ContentResolver resolver, Uri uri, DiscImport disc, File root, DiscImport.Progress progress) throws IOException {
        ParcelFileDescriptor descriptor = resolver.openFileDescriptor(uri, "r");
        if (descriptor == null) throw new IOException("The document provider could not open the ISO.");
        try (FileInputStream input = new ParcelFileDescriptor.AutoCloseInputStream(descriptor)) {
            new Xdvdfs(input.getChannel()).scan(disc, progress);
            disc.install(root, progress);
        }
    }

    private static final String[] COLUMNS = { Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME,
            Document.COLUMN_MIME_TYPE, Document.COLUMN_SIZE };
    final ContentResolver resolver;
    final Uri tree;
    private final Set<String> visited = new HashSet<>();

    DocumentImport(ContentResolver resolver, Uri tree) { this.resolver = resolver; this.tree = tree; }

    void scan(DiscImport disc, DiscImport.Progress progress) throws IOException {
        walk(disc, progress, DocumentsContract.getTreeDocumentId(tree), "", 0);
    }

    private void walk(DiscImport disc, DiscImport.Progress progress, String parent, String prefix, int depth) throws IOException {
        if (depth > 16 || visited.size() > 50000 || !visited.add(parent)) throw new IOException("Invalid folder tree.");
        Uri children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parent);
        try (Cursor cursor = resolver.query(children, COLUMNS, null, null, null)) {
            if (cursor == null) throw new IOException("Allow the file picker to read the selected folder.");
            while (cursor.moveToNext()) {
                progress.show("Reading folder", 0, -1);
                String id = cursor.getString(0);
                String path = prefix + DiscImport.component(cursor.getString(1));
                if (Document.MIME_TYPE_DIR.equals(cursor.getString(2))) {
                    if (disc.directory(path)) walk(disc, progress, id, path + "/", depth + 1);
                } else {
                    long size = cursor.isNull(3) ? -1 : cursor.getLong(3);
                    Uri file = DocumentsContract.buildDocumentUriUsingTree(tree, id);
                    disc.add(path, size, (out, buffer, tick) -> {
                        try (InputStream in = resolver.openInputStream(file)) {
                            if (in == null) throw new IOException("Cannot open " + path);
                            DiscImport.copy(in, out, size, buffer, tick);
                        }
                    });
                }
            }
        }
    }
}
