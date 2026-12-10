#include <stdio.h>

long thrust_add(long, long);
long visible(long);

int main(void)
{
	printf("%ld %ld\n", thrust_add(40, 2), visible(5));
	return 0;
}
