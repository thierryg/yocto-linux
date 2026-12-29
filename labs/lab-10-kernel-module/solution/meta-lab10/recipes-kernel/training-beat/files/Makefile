# SPDX-License-Identifier: GPL-2.0-only
obj-m := training_beat.o

all:
	$(MAKE) -C $(KERNEL_SRC) M=$(CURDIR)

modules_install:
	$(MAKE) -C $(KERNEL_SRC) M=$(CURDIR) modules_install

clean:
	$(MAKE) -C $(KERNEL_SRC) M=$(CURDIR) clean

.PHONY: all modules_install clean
