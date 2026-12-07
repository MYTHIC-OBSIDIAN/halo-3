// Compiler-rt emutls descriptor ABI, emitted by the MS frontend for Mach-O.
// A thread owns one block per touched descriptor, including its initial image.
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

typedef struct emutls_control {
    size_t size, alignment, index;
    const void *initial;
} emutls_control;

typedef struct emutls_thread {
    void **slots;
    size_t count;
} emutls_thread;

static pthread_once_t once = PTHREAD_ONCE_INIT;
static pthread_key_t key;
static size_t next_index;

static void release_thread(void *ptr)
{
    emutls_thread *t = ptr;
    for (size_t i = 0; i < t->count; ++i) free(t->slots[i]);
    free(t->slots);
    free(t);
}

static void create_key(void)
{
    if (pthread_key_create(&key, release_thread)) abort();
}

void *__emutls_get_address(emutls_control *control)
{
    size_t slot = __atomic_load_n(&control->index, __ATOMIC_ACQUIRE);
    if (!slot) {
        static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
        pthread_mutex_lock(&lock);
        slot = __atomic_load_n(&control->index, __ATOMIC_RELAXED);
        if (!slot) {
            slot = ++next_index;
            __atomic_store_n(&control->index, slot, __ATOMIC_RELEASE);
        }
        pthread_mutex_unlock(&lock);
    }
    pthread_once(&once, create_key);
    emutls_thread *t = pthread_getspecific(key);
    if (!t) {
        t = calloc(1, sizeof(*t));
        if (!t || pthread_setspecific(key, t)) abort();
    }
    if (slot > t->count) {
        size_t count = (slot + 15) & ~(size_t)15;
        void **slots = realloc(t->slots, count * sizeof(*slots));
        if (!slots) abort();
        memset(slots + t->count, 0, (count - t->count) * sizeof(*slots));
        t->slots = slots;
        t->count = count;
    }
    if (!t->slots[slot - 1]) {
        void *p;
        if (posix_memalign(&p, control->alignment < sizeof(void *) ? sizeof(void *) : control->alignment,
                           control->size)) abort();
        if (control->initial) memcpy(p, control->initial, control->size);
        else memset(p, 0, control->size);
        t->slots[slot - 1] = p;
    }
    return t->slots[slot - 1];
}
