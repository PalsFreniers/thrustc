/* Reads the values of a `Cva_list` with `va_arg`, as a C function after `...`: built without a libc for each
   target by `va_lists_go_to_c`. Each letter of `kinds` names the type of a value; its bytes go to `out`. */
#include <stdarg.h>

struct Small { int a, b; };
struct Pair { double x, y; };
struct Big { long long a, b, c; };
union Word { int i; float f; };

static unsigned long put(unsigned char *out, unsigned long at, const void *value, unsigned long size)
{
	const unsigned char *bytes = value;
	for (unsigned long i = 0; i < size; i++) out[at + i] = bytes[i];
	return at + size;
}

unsigned long c_dump(const char *kinds, va_list args, unsigned char *out)
{
	unsigned long at = 0;
	for (; *kinds; kinds++)
	{
		switch (*kinds)
		{
			case 'i': { int v = va_arg(args, int); at = put(out, at, &v, sizeof v); break; }
			case 'l': { long long v = va_arg(args, long long); at = put(out, at, &v, sizeof v); break; }
			case 'd': { double v = va_arg(args, double); at = put(out, at, &v, sizeof v); break; }
			case 'p': { void *v = va_arg(args, void *); at = put(out, at, &v, sizeof v); break; }
			case 's': { struct Small v = va_arg(args, struct Small); at = put(out, at, &v, sizeof v); break; }
			case 'q': { struct Pair v = va_arg(args, struct Pair); at = put(out, at, &v, sizeof v); break; }
			case 'g': { struct Big v = va_arg(args, struct Big); at = put(out, at, &v, sizeof v); break; }
			case 'u': { union Word v = va_arg(args, union Word); at = put(out, at, &v, sizeof v); break; }
		}
	}
	return at;
}
