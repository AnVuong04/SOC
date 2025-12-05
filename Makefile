obj-m += i2c_lab6.o

KDIR ?= /lib/modules/$(shell uname -r)/build
PWD  := $(shell pwd)

all:
	$(MAKE) -C $(KDIR) M=$(PWD) modules

clean:
	$(MAKE) -C $(KDIR) M=$(PWD) clean

load: all
	sudo insmod i2c_lab6.ko || true
	dmesg | tail -n 30

unload:
	sudo rmmod i2c_lab6 || true
	dmesg | tail -n 30
