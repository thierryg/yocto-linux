/* SPDX-License-Identifier: MIT */
#include "greeting.h"

int main(int argc, char *argv[])
{
	return greeting_print(argc > 1 ? argv[1] : "Yocto") ? 1 : 0;
}
