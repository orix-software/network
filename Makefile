AS=ca65
CC=cl65
LD=ld65
CFLAGS=-ttelestrat
LDFILES=
ROM=network


all : build
.PHONY : all

SOURCE=src/$(ROM).s

ifeq ($(CC65_HOME),)
        CC = cl65
        AS = ca65
        LD = ld65
        AR = ar65
else
        CC = $(CC65_HOME)/bin/cl65
        AS = $(CC65_HOME)/bin/ca65
        LD = $(CC65_HOME)/bin/ld65
        AR = $(CC65_HOME)/bin/ar65
endif


build: $(SOURCE)
	$(AS) -ttelestrat  -I dependencies/ch395-lib/src/include/ src/$(ROM).s -o $(ROM).ld65
	$(LD) -tnone $(ROM).ld65 -o $(ROM).rom
	./docs/builddocs.sh




