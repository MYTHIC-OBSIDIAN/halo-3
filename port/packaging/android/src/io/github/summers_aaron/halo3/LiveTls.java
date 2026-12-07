package io.github.summers_aaron.halo3;

import android.os.ParcelFileDescriptor;
import android.os.SystemClock;
import android.system.ErrnoException;
import android.system.Os;
import android.system.OsConstants;
import android.system.StructPollfd;

import java.io.EOFException;
import java.io.FileInputStream;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.SocketTimeoutException;
import java.nio.ByteBuffer;
import java.security.GeneralSecurityException;
import java.security.KeyStore;
import java.security.cert.Certificate;
import java.security.cert.CertificateFactory;
import java.util.Collections;

import javax.net.ssl.SNIHostName;
import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLEngine;
import javax.net.ssl.SSLEngineResult;
import javax.net.ssl.SSLException;
import javax.net.ssl.SSLParameters;
import javax.net.ssl.TrustManagerFactory;

// One Live connection. The native HTTP pool retains the original nonblocking fd for polling.
final class LiveTls {
    private static final ByteBuffer EMPTY = ByteBuffer.allocate(0);
    private static final int WOULD_BLOCK = -2; // LIVE_HOST_WOULD_BLOCK
    private final ParcelFileDescriptor socket;
    private final SSLEngine engine;
    private final int timeoutMs;
    private final StructPollfd pollfd = new StructPollfd();
    private final StructPollfd[] pollfds = {pollfd};
    private ByteBuffer incoming, outgoing, plaintext;

    private static SSLContext context(String caFile) throws IOException, GeneralSecurityException {
        if (caFile == null) return SSLContext.getDefault();
        KeyStore roots = KeyStore.getInstance(KeyStore.getDefaultType());
        roots.load(null, null);
        CertificateFactory factory = CertificateFactory.getInstance("X.509");
        try (FileInputStream file = new FileInputStream(caFile)) {
            int i = 0;
            for (Certificate cert : factory.generateCertificates(file))
                roots.setCertificateEntry(Integer.toString(i++), cert);
            if (i == 0) throw new SSLException("Empty Live CA file");
        }
        TrustManagerFactory managers = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm());
        managers.init(roots);
        SSLContext context = SSLContext.getInstance("TLS");
        context.init(null, managers.getTrustManagers(), null);
        return context;
    }

    static LiveTls connect(int fd, String host, String caFile, int timeoutMs)
            throws IOException, GeneralSecurityException, ErrnoException {
        ParcelFileDescriptor socket = ParcelFileDescriptor.fromFd(fd);
        boolean connected = false;
        try {
            int port = ((InetSocketAddress) Os.getpeername(socket.getFileDescriptor())).getPort();
            // SNI uses the DNS name without its optional trailing root label.
            String peer = host.endsWith(".") ? host.substring(0, host.length() - 1) : host;
            SSLEngine engine = context(caFile).createSSLEngine(peer, port);
            engine.setUseClientMode(true);
            SSLParameters params = engine.getSSLParameters();
            params.setEndpointIdentificationAlgorithm("HTTPS");
            if (Os.inet_pton(OsConstants.AF_INET, peer) == null)
                params.setServerNames(Collections.singletonList(new SNIHostName(peer)));
            engine.setSSLParameters(params);

            LiveTls tls = new LiveTls(socket, engine, timeoutMs);
            engine.beginHandshake();
            tls.handshake(tls.deadline());
            if (engine.isInboundDone() || engine.isOutboundDone())
                throw new SSLException("Peer closed during Live TLS handshake");
            connected = true;
            return tls;
        } finally {
            if (!connected) socket.close();
        }
    }

    private LiveTls(ParcelFileDescriptor socket, SSLEngine engine, int timeoutMs) {
        this.socket = socket;
        this.engine = engine;
        this.timeoutMs = timeoutMs;
        pollfd.fd = socket.getFileDescriptor();
        int packet = engine.getSession().getPacketBufferSize();
        incoming = ByteBuffer.allocateDirect(packet);
        incoming.flip(); // read mode between unwraps
        outgoing = ByteBuffer.allocateDirect(packet);
        plaintext = ByteBuffer.allocateDirect(engine.getSession().getApplicationBufferSize());
    }

    private long deadline() {
        return SystemClock.elapsedRealtime() + timeoutMs;
    }

    private static int remaining(long deadline) throws SocketTimeoutException {
        long ms = deadline - SystemClock.elapsedRealtime();
        if (ms <= 0) throw new SocketTimeoutException("Live TLS timed out");
        return (int) ms;
    }

    // Os.read/write advance the buffer. One deadline covers all partial records and retries.
    private void transfer(ByteBuffer buffer, boolean write, long deadline) throws IOException, ErrnoException {
        pollfd.events = (short) (write ? OsConstants.POLLOUT : OsConstants.POLLIN);
        for (;;) {
            try {
                if (Os.poll(pollfds, remaining(deadline)) == 0) throw new SocketTimeoutException("Live TLS timed out");
                int n = write ? Os.write(pollfd.fd, buffer) : Os.read(pollfd.fd, buffer);
                if (n <= 0) throw new EOFException("Live TLS socket closed without close_notify");
                return;
            } catch (ErrnoException e) {
                if (e.errno != OsConstants.EAGAIN && e.errno != OsConstants.EINTR) throw e;
            }
        }
    }

    private void wrap(ByteBuffer source, long deadline) throws IOException, ErrnoException {
        outgoing.clear();
        SSLEngineResult result = engine.wrap(source, outgoing);
        if (result.getStatus() == SSLEngineResult.Status.BUFFER_OVERFLOW) {
            outgoing = ByteBuffer.allocateDirect(engine.getSession().getPacketBufferSize());
            result = engine.wrap(source, outgoing);
        }
        if (result.getStatus() != SSLEngineResult.Status.OK) throw new SSLException("Live TLS wrap: " + result);
        outgoing.flip();
        while (outgoing.hasRemaining()) transfer(outgoing, true, deadline);
    }

    private void unwrap(long deadline) throws IOException, ErrnoException {
        SSLEngineResult result = engine.unwrap(incoming, plaintext);
        switch (result.getStatus()) {
            case BUFFER_UNDERFLOW:
                incoming.compact();
                int packet = engine.getSession().getPacketBufferSize();
                if (packet > incoming.capacity()) {
                    ByteBuffer larger = ByteBuffer.allocateDirect(packet);
                    incoming.flip();
                    larger.put(incoming);
                    incoming = larger;
                }
                if (!incoming.hasRemaining()) throw new SSLException("Oversized Live TLS record");
                try {
                    transfer(incoming, false, deadline);
                } finally {
                    incoming.flip();
                }
                break;
            case BUFFER_OVERFLOW:
                int capacity = plaintext.position() + engine.getSession().getApplicationBufferSize();
                if (capacity <= plaintext.capacity()) throw new SSLException("Oversized Live TLS plaintext");
                ByteBuffer larger = ByteBuffer.allocateDirect(capacity);
                plaintext.flip();
                larger.put(plaintext);
                plaintext = larger;
                break;
            case CLOSED: // verified close_notify
            case OK:
                break;
        }
    }

    // Also drive handshake messages interleaved with application records (e.g. TLS 1.3).
    private void handshake(long deadline) throws IOException, ErrnoException {
        for (;;) {
            remaining(deadline);
            switch (engine.getHandshakeStatus()) {
                case NEED_WRAP:
                    wrap(EMPTY, deadline);
                    break;
                case NEED_UNWRAP:
                    if (engine.isInboundDone()) throw new EOFException("Live TLS peer closed");
                    unwrap(deadline);
                    break;
                case NEED_TASK:
                    Runnable task;
                    while ((task = engine.getDelegatedTask()) != null) task.run();
                    break;
                case FINISHED:
                case NOT_HANDSHAKING:
                    return;
                default:
                    throw new SSLException("Unsupported Live TLS handshake state");
            }
        }
    }

    int send(ByteBuffer src) throws IOException, ErrnoException {
        long deadline = deadline();
        int start = src.position();
        try {
            while (src.position() == start && src.hasRemaining()) {
                handshake(deadline);
                wrap(src, deadline);
            }
            return src.position() - start;
        } catch (SocketTimeoutException e) {
            return WOULD_BLOCK;
        }
    }

    int recv(ByteBuffer dst) throws IOException, ErrnoException {
        long deadline = deadline();
        try {
            while (plaintext.position() == 0) {
                if (engine.isInboundDone()) return 0;
                handshake(deadline);
                if (plaintext.position() == 0 && !engine.isInboundDone()) unwrap(deadline);
            }
            plaintext.flip();
            int end = plaintext.limit();
            int count = Math.min(end, dst.remaining());
            plaintext.limit(count);
            dst.put(plaintext);
            plaintext.limit(end);
            plaintext.compact();
            return count;
        } catch (SocketTimeoutException e) {
            return WOULD_BLOCK;
        }
    }

    boolean pending() {
        return plaintext.position() != 0 || incoming.hasRemaining() || engine.isInboundDone();
    }

    void close() throws IOException {
        try {
            // Send close_notify if the nonblocking socket still accepts writes.
            engine.closeOutbound();
            outgoing.clear();
            engine.wrap(EMPTY, outgoing);
            outgoing.flip();
            while (outgoing.hasRemaining()) {
                if (Os.write(pollfd.fd, outgoing) == 0) break;
            }
        } catch (IOException | ErrnoException ignored) {
            // The pool also evicts sockets that the peer has already closed.
        } finally {
            socket.close(); // closes only the duplicate
        }
    }
}
