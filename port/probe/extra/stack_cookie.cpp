// port/probe/extra (x64 Windows): the stack cookie runtime for -fstack-protector-strong (port/build/CMakeLists.txt).
// A function with a stack buffer stores __security_cookie ^ rsp below its saved registers and, before it returns, hands
// the stored value ^ rsp to __security_check_cookie. A write that runs past the buffer (a struct laid out for the 360's
// 32-bit pointers filled at its x64 size, say) changes the stored value first, so the function that overran its frame
// is named here, before it returns into a caller whose registers it has damaged. The report gives the overrunning
// function as exe+RVA (resolve it with stage1/halo3.map), then the trap gives the crash report's frames.
#if defined(_WIN64)
extern "C" void port_write_error(const char *text);
extern "C" char __ImageBase;

extern "C" {
// The MSVC default cookie; any nonzero value tells a cleared slot from an intact one.
unsigned long long __security_cookie = 0x00002b992ddfa232ull;

__attribute__((no_stack_protector, noinline)) void __security_check_cookie(unsigned long long cookie)
{
    if (cookie == __security_cookie)
        return;
    static const char k_digits[] = "0123456789abcdef";
    char line[] = "port: stack overrun: the function returning to exe+0x0000000000000000 wrote past its stack frame\n";
    const unsigned long long rva =
        (unsigned long long)((const char *)__builtin_return_address(0) - &__ImageBase);
    char *digits = line + sizeof("port: stack overrun: the function returning to exe+0x") - 1;
    for (int i = 0; i < 16; i++)
        digits[i] = k_digits[(rva >> (60 - 4 * i)) & 15];
    port_write_error(line);
    __builtin_trap();
}
}
#endif
