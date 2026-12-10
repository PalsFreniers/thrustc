#include <stdio.h>
#include <stdbool.h>

long add(long, long);
bool is_big(long);

int main(void)
{
	printf("%ld %d %d\n", add(40, 2), is_big(500), is_big(5));
	return 0;
}
