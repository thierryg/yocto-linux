# SPDX-License-Identifier: MIT
PREFIX ?= /usr
BINDIR ?= $(PREFIX)/bin
LIBDIR ?= $(PREFIX)/lib
INCLUDEDIR ?= $(PREFIX)/include

all: training-hello

libgreeting.so.1: greeting.c greeting.h
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) -fPIC -shared -Wl,-soname,$@ -o $@ greeting.c

training-hello: hello.c libgreeting.so.1
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) -o $@ hello.c libgreeting.so.1

install: all
	install -d $(DESTDIR)$(BINDIR) $(DESTDIR)$(LIBDIR) $(DESTDIR)$(INCLUDEDIR)
	install -m 0755 training-hello $(DESTDIR)$(BINDIR)/
	install -m 0755 libgreeting.so.1 $(DESTDIR)$(LIBDIR)/
	ln -sf libgreeting.so.1 $(DESTDIR)$(LIBDIR)/libgreeting.so
	install -m 0644 greeting.h $(DESTDIR)$(INCLUDEDIR)/

clean:
	rm -f training-hello libgreeting.so.1

.PHONY: all install clean
