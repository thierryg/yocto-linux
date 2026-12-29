/* SPDX-License-Identifier: MIT */
/*
 * acme-telemetry: write a small status record at a fixed interval.
 *
 * acme-telemetry DIR          run as a service
 * acme-telemetry --check DIR  exit with 0 if the last record is recent
 */
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include <systemd/sd-daemon.h>

#define INTERVAL_SEC 5
#define MAX_AGE_SEC (3 * INTERVAL_SEC)

static volatile sig_atomic_t stop;

static void on_signal(int sig)
{
	(void)sig;
	stop = 1;
}

/* Write a temporary file, then rename it: a reader never sees half a record. */
static int write_record(const char *dir)
{
	char path[256], tmp[260];
	double load = 0.0, uptime = 0.0;
	FILE *f;

	f = fopen("/proc/loadavg", "r");
	if (f) {
		if (fscanf(f, "%lf", &load) != 1)
			load = -1.0;
		fclose(f);
	}
	f = fopen("/proc/uptime", "r");
	if (f) {
		if (fscanf(f, "%lf", &uptime) != 1)
			uptime = -1.0;
		fclose(f);
	}

	if (snprintf(path, sizeof(path), "%s/status.json", dir) >= (int)sizeof(path))
		return -1;
	snprintf(tmp, sizeof(tmp), "%s.new", path);

	f = fopen(tmp, "w");
	if (!f)
		return -1;
	fprintf(f, "{\"uptime\": %.0f, \"load\": %.2f}\n", uptime, load);
	if (fclose(f) != 0)
		return -1;
	return rename(tmp, path);
}

static int check(const char *dir)
{
	char path[256];
	struct stat st;

	snprintf(path, sizeof(path), "%s/status.json", dir);
	if (stat(path, &st) != 0) {
		perror(path);
		return 1;
	}
	return time(NULL) - st.st_mtime <= MAX_AGE_SEC ? 0 : 1;
}

int main(int argc, char *argv[])
{
	struct sigaction sa = { .sa_handler = on_signal };

	if (argc == 3 && strcmp(argv[1], "--check") == 0)
		return check(argv[2]);
	if (argc != 2) {
		fprintf(stderr, "usage: %s [--check] DIR\n", argv[0]);
		return 2;
	}

	sigaction(SIGTERM, &sa, NULL);
	sigaction(SIGINT, &sa, NULL);

	if (write_record(argv[1]) != 0) {
		perror("cannot write the first record");
		return 1;
	}
	sd_notify(0, "READY=1");

	while (!stop) {
		sleep(INTERVAL_SEC);
		/* No record, no watchdog ping: systemd restarts the service. */
		if (write_record(argv[1]) == 0)
			sd_notify(0, "WATCHDOG=1");
	}
	sd_notify(0, "STOPPING=1");
	return 0;
}
