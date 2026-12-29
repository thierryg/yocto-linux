/* SPDX-License-Identifier: MIT */
#include <stdio.h>
#include <string.h>
#include <sys/utsname.h>
#ifdef WITH_JSON
#include <json-c/json.h>
#endif

/* Read the first line of a file. The device tree model ends with a NUL byte. */
static int read_line(const char *path, char *buf, size_t size)
{
	FILE *f = fopen(path, "r");

	if (!f)
		return -1;
	if (!fgets(buf, (int)size, f))
		buf[0] = '\0';
	fclose(f);
	buf[strcspn(buf, "\n")] = '\0';
	return 0;
}

static void read_label(char *buf, size_t size)
{
	FILE *f = fopen(SYSCONFDIR "/boardinfo.conf", "r");
	char line[128];

	snprintf(buf, size, "none");
	if (!f)
		return;
	while (fgets(line, sizeof(line), f)) {
		line[strcspn(line, "\n")] = '\0';
		if (!strncmp(line, "label=", 6))
			snprintf(buf, size, "%s", line + 6);
	}
	fclose(f);
}

int main(int argc, char *argv[])
{
	char model[128] = "unknown";
	char label[128];
	struct utsname uts;

	read_line("/proc/device-tree/model", model, sizeof(model));
	read_label(label, sizeof(label));
	if (uname(&uts))
		return 1;

	if (argc > 1 && !strcmp(argv[1], "--json")) {
#ifdef WITH_JSON
		struct json_object *root = json_object_new_object();

		json_object_object_add(root, "model", json_object_new_string(model));
		json_object_object_add(root, "machine", json_object_new_string(uts.machine));
		json_object_object_add(root, "kernel", json_object_new_string(uts.release));
		json_object_object_add(root, "label", json_object_new_string(label));
		puts(json_object_to_json_string_ext(root, JSON_C_TO_STRING_PLAIN));
		json_object_put(root);
		return 0;
#else
		fputs("boardinfo: built without JSON support\n", stderr);
		return 2;
#endif
	}
	printf("model:   %s\nmachine: %s\nkernel:  %s\nlabel:   %s\n",
	       model, uts.machine, uts.release, label);
	return 0;
}
