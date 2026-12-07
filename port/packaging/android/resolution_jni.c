#include <jni.h>
#include "../../sdk/runtime/resolution_choices.h"

// Keep the launcher independent of the game process and its renderer initialization.
JNIEXPORT jobjectArray JNICALL Java_io_github_summers_1aaron_halo3_DisplayResolutions_choices(
    JNIEnv *env, jclass type, jint w, jint h, jstring selected)
{
    (void)type;
    const char *current = (*env)->GetStringUTFChars(env, selected, NULL);
    if (!current) return NULL;
    port_resolution_choice choices[PORT_RESOLUTION_CHOICES];
    int count = port_resolution_choices(w, h, current, choices);
    (*env)->ReleaseStringUTFChars(env, selected, current);
    jclass string = (*env)->FindClass(env, "java/lang/String");
    jobjectArray result = string ? (*env)->NewObjectArray(env, count * 2, string, NULL) : NULL;
    for (int i = 0; result && i < count * 2; ++i) {
        jstring text = (*env)->NewStringUTF(env, i % 2 ? choices[i / 2].label : choices[i / 2].value);
        if (!text) return NULL;
        (*env)->SetObjectArrayElement(env, result, i, text);
        (*env)->DeleteLocalRef(env, text);
        if ((*env)->ExceptionCheck(env)) return NULL;
    }
    return result;
}

JNIEXPORT jint JNICALL Java_io_github_summers_1aaron_halo3_DisplayResolutions_defaultWidth(
    JNIEnv *env, jclass type, jint w, jint h)
{
    (void)env;
    (void)type;
    return port_resolution_tier_width(w, h, 720);
}
