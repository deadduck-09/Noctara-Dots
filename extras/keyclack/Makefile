CC ?= cc
PKG_CONFIG ?= pkg-config
CFLAGS ?= -O2
LDFLAGS ?= -s
WARN = -Wall -Wextra -Wpedantic

PULSE_CFLAGS := $(shell $(PKG_CONFIG) --cflags libpulse 2>/dev/null)
PULSE_LIBS := $(shell $(PKG_CONFIG) --libs libpulse 2>/dev/null || echo -lpulse)

all: keyclack

keyclack: keyclack.c
	$(CC) $(CPPFLAGS) $(CFLAGS) $(WARN) $(PULSE_CFLAGS) $(LDFLAGS) -o $@ $< $(PULSE_LIBS) -lm

install: keyclack
	install -Dm755 keyclack $(DESTDIR)/usr/local/bin/keyclack
	install -Dm755 keyclack-menu $(DESTDIR)/usr/local/bin/keyclack-menu
	install -Dm644 keyclack.service $(DESTDIR)/etc/systemd/user/keyclack.service

clean:
	rm -f keyclack

.PHONY: all install clean
