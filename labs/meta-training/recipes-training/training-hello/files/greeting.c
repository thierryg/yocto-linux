/* SPDX-License-Identifier: MIT */
#include <stdio.h>
#include "greeting.h"

int greeting_print(const char *name)
{
	return printf("Hello, %s!\n", name) < 0 ? -1 : 0;
}
