// Android TLS on the connected POSIX socket. Each connection has one owner at a time,
// but the Live pool can hand it to a different worker for its next request.
#include "live_android.h"
#include "live_host.h"

#include <android/log.h>
#include <pthread.h>

static JavaVM *vm;
static pthread_key_t attached;
static jclass tls_class;
static jmethodID connect_method, send_method, recv_method, pending_method, close_method;

static void detach_thread(void *unused)
{
    (void)unused;
    (*vm)->DetachCurrentThread(vm);
}

// Locals on attached native workers are not reclaimed at a Java method boundary.
static JNIEnv *enter_jni(void)
{
    JNIEnv *env = NULL;
    if (!vm)
        return NULL;
    jint status = (*vm)->GetEnv(vm, (void **)&env, JNI_VERSION_1_6);
    if (status == JNI_EDETACHED) {
        if ((*vm)->AttachCurrentThread(vm, &env, NULL) != JNI_OK)
            return NULL;
        if (pthread_setspecific(attached, vm) != 0) {
            (*vm)->DetachCurrentThread(vm);
            return NULL;
        }
    } else if (status != JNI_OK) {
        return NULL;
    }
    if ((*env)->PushLocalFrame(env, 12) == JNI_OK)
        return env;
    (*env)->ExceptionClear(env);
    return NULL;
}

static int clear_exception(JNIEnv *env)
{
    if (!(*env)->ExceptionCheck(env))
        return 0;
    (*env)->ExceptionDescribe(env);
    (*env)->ExceptionClear(env);
    return 1;
}

static int leave_jni(JNIEnv *env, int result, int failure)
{
    int failed = clear_exception(env);
    (*env)->PopLocalFrame(env, NULL);
    return failed ? failure : result;
}

void live_android_init(ANativeActivity *activity)
{
    if (tls_class)
        return;
    if (!vm) {
        if (pthread_key_create(&attached, detach_thread) != 0)
            return;
        vm = activity->vm;
    }
    JNIEnv *env = enter_jni();
    if (!env)
        return;
    // android_main is native_app_glue's pthread. FindClass there uses the boot loader.
    jclass activity_class = (*env)->GetObjectClass(env, activity->clazz);
    jmethodID get_loader = activity_class ? (*env)->GetMethodID(env, activity_class, "getClassLoader",
        "()Ljava/lang/ClassLoader;") : NULL;
    jobject loader = get_loader ? (*env)->CallObjectMethod(env, activity->clazz, get_loader) : NULL;
    jclass loader_class = loader ? (*env)->GetObjectClass(env, loader) : NULL;
    jmethodID load = loader_class ? (*env)->GetMethodID(env, loader_class, "loadClass",
        "(Ljava/lang/String;)Ljava/lang/Class;") : NULL;
    jstring name = load ? (*env)->NewStringUTF(env, "io.github.summers_aaron.halo3.LiveTls") : NULL;
    jclass cls = name ? (*env)->CallObjectMethod(env, loader, load, name) : NULL;
    if (cls &&
        (connect_method = (*env)->GetStaticMethodID(env, cls, "connect",
            "(ILjava/lang/String;Ljava/lang/String;I)Lio/github/summers_aaron/halo3/LiveTls;")) &&
        (send_method = (*env)->GetMethodID(env, cls, "send", "(Ljava/nio/ByteBuffer;)I")) &&
        (recv_method = (*env)->GetMethodID(env, cls, "recv", "(Ljava/nio/ByteBuffer;)I")) &&
        (pending_method = (*env)->GetMethodID(env, cls, "pending", "()Z")) &&
        (close_method = (*env)->GetMethodID(env, cls, "close", "()V"))) {
        tls_class = (*env)->NewGlobalRef(env, cls);
    }
    leave_jni(env, 0, 0);
    if (!tls_class)
        __android_log_write(ANDROID_LOG_ERROR, "Halo3", "live: could not initialize Android TLS bridge");
}

const char *live_host_tls_connect(live_host_socket sock, const char *host, const char *ca_file,
    unsigned int timeout_ms, live_host_tls **out)
{
    *out = NULL;
    JNIEnv *env = tls_class ? enter_jni() : NULL;
    if (!env)
        return "live: Android HTTPS unavailable";
    jstring hostname = (*env)->NewStringUTF(env, host);
    jstring ca = hostname && ca_file ? (*env)->NewStringUTF(env, ca_file) : NULL;
    if (hostname && (!ca_file || ca)) {
        jobject tls = (*env)->CallStaticObjectMethod(env, tls_class, connect_method, (jint)sock,
            hostname, ca, (jint)timeout_ms);
        if (tls && !(*env)->ExceptionCheck(env)) {
            *out = (live_host_tls *)(*env)->NewGlobalRef(env, tls);
            if (!*out) {
                clear_exception(env);
                (*env)->CallVoidMethod(env, tls, close_method);
            }
        }
    }
    leave_jni(env, 0, 0);
    return *out ? NULL : "live: Android HTTPS TLS handshake failed";
}

static int tls_io(live_host_tls *tls, jmethodID method, void *buffer, int size)
{
    JNIEnv *env = enter_jni();
    if (!env)
        return LIVE_HOST_FAILED;
    jobject bytes = (*env)->NewDirectByteBuffer(env, buffer, size);
    int result = bytes ? (*env)->CallIntMethod(env, (jobject)tls, method, bytes) : LIVE_HOST_FAILED;
    return leave_jni(env, result, LIVE_HOST_FAILED);
}

int live_host_tls_send(live_host_tls *tls, const void *data, int size)
{
    return tls_io(tls, send_method, (void *)data, size);
}

int live_host_tls_recv(live_host_tls *tls, void *buffer, int size)
{
    return tls_io(tls, recv_method, buffer, size);
}

int live_host_tls_pending(live_host_tls *tls)
{
    JNIEnv *env = enter_jni();
    if (!env)
        return 1;
    return leave_jni(env, (*env)->CallBooleanMethod(env, (jobject)tls, pending_method), 1);
}

void live_host_tls_close(live_host_tls *tls)
{
    JNIEnv *env = enter_jni();
    if (env) {
        (*env)->CallVoidMethod(env, (jobject)tls, close_method);
        (*env)->DeleteGlobalRef(env, (jobject)tls);
        leave_jni(env, 0, 0);
    }
}
