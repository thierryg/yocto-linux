# SPDX-License-Identifier: MIT
# Written for native builds, as many upstream makefiles are.
CC = gcc
CFLAGS = -O2 -Wall
LDFLAGS =
PREFIX = /usr/local
SYSCONFDIR = /etc
WITH_JSON = 0

ifeq ($(WITH_JSON),1)
JSON_CFLAGS := -DWITH_JSON $(shell pkg-config --cflags json-c)
JSON_LIBS := $(shell pkg-config --libs json-c)
endif

boardinfo: boardinfo.c
	$(CC) $(CPPFLAGS) $(CFLAGS) $(JSON_CFLAGS) -DSYSCONFDIR='"$(SYSCONFDIR)"' \
		$(LDFLAGS) -o $@ boardinfo.c $(JSON_LIBS)

install: boardinfo
	install -d $(DESTDIR)$(PREFIX)/bin $(DESTDIR)$(SYSCONFDIR)
	install -m 0755 boardinfo $(DESTDIR)$(PREFIX)/bin/
	install -m 0644 boardinfo.conf $(DESTDIR)$(SYSCONFDIR)/

clean:
	rm -f boardinfo

.PHONY: install clean
