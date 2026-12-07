#ifndef PORT_CPU_H
#define PORT_CPU_H

static inline void port_cpu_relax(void)
{
#if defined(__aarch64__)
    __asm__ volatile("yield");
#else
    __builtin_ia32_pause();
#endif
}

static inline void port_cpu_lwsync(void)
{
#if defined(__aarch64__)
    // A full inner-shareable barrier also orders the required load/store pairs.
    __asm__ volatile("dmb ish" ::: "memory");
#else
    __atomic_signal_fence(__ATOMIC_SEQ_CST);
#endif
}

static inline void port_cpu_eieio(void)
{
#if defined(__aarch64__)
    __asm__ volatile("dmb ishst" ::: "memory");
#else
    __atomic_signal_fence(__ATOMIC_SEQ_CST);
#endif
}

#endif
