#pragma once

static inline unsigned long text_length(const char *text)
{
    unsigned long n = 0;
    while (text[n] != 0)
        n++;
    return n;
}

static inline int same_text(const char *a, const char *b)
{
    while (*a != 0 && *a == *b) {
        a++;
        b++;
    }
    return *a == *b;
}

// Appends `text` to `to` (`capacity` bytes, NUL-terminated), never cutting a UTF-8 sequence.
static inline void append(char *to, unsigned long capacity, const char *text)
{
    unsigned long n = text_length(to);
    for (; *text != 0 && n + 1 < capacity; text++) {
        const unsigned char c = (unsigned char)*text;
        const unsigned long size = c < 0x80 ? 1 : c >= 0xf0 ? 4 : c >= 0xe0 ? 3 : c >= 0xc0 ? 2 : 1;
        if (n + size >= capacity)
            break;
        to[n++] = *text;
        for (unsigned long k = 1; k < size && text[1] != 0; k++)
            to[n++] = *++text;
    }
    to[n] = 0;
}

static inline void copy(char *to, unsigned long capacity, const char *text)
{
    to[0] = 0;
    append(to, capacity, text);
}

static inline void append_number(char *to, unsigned long capacity, unsigned long value)
{
    char digits[24];
    unsigned long n = 0;
    do {
        digits[n++] = (char)('0' + value % 10);
        value /= 10;
    } while (value != 0);
    char text[24];
    unsigned long at = 0;
    while (n != 0)
        text[at++] = digits[--n];
    text[at] = 0;
    append(to, capacity, text);
}
