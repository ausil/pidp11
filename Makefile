# Top-level build and install for the PiDP-11 software.
#
#   make                    build everything into ./build
#   make install DESTDIR=/tmp/root PREFIX=/usr
#   make dist               source tarball (git archive) into ./dist
#   make rpm                RPMs + source RPM into ./dist-rpm
#   make rpmlint            build the RPMs, then check them with rpmlint
#
# Builds are out of tree (into $(BUILDDIR)); the prebuilt binaries tracked
# in the repository are never touched. CFLAGS/LDFLAGS from the environment
# (e.g. rpmbuild's) are honoured.
#
# Needs: gcc, make, pkg-config, libgpiod-devel, libtirpc-devel,
# readline-devel, libpcap-devel, SDL2-devel; and for sty also
# SDL2_image/SDL2_ttf/SDL2_mixer-devel, libX11/libXft-devel, fontconfig and
# freetype devel.

PREFIX      ?= /usr
BINDIR      ?= $(PREFIX)/bin
LIBEXECDIR  ?= $(PREFIX)/libexec/pidp11
DATADIR     ?= $(PREFIX)/share/pidp11
MANDIR      ?= $(PREFIX)/share/man
APPSDIR     ?= $(PREFIX)/share/applications
SYSCONFDIR  ?= /etc
UNITDIR     ?= $(PREFIX)/lib/systemd/system
SYSUSERSDIR ?= $(PREFIX)/lib/sysusers.d
TMPFILESDIR ?= $(PREFIX)/lib/tmpfiles.d
UDEVDIR     ?= $(PREFIX)/lib/udev/rules.d
SUDOERSDIR  ?= $(SYSCONFDIR)/sudoers.d
STATEDIR    ?= /var/lib/pidp11
LOGDIR      ?= /var/log/pidp11

BUILDDIR    ?= build
# set WITH_STY=no to skip the Teletype terminal (needs several SDL2 libs)
WITH_STY    ?= yes

# RPM naming. The spec owns the versioning and the archive is named after
# it, so "make dist" asks rpm what the spec calls the tarball rather than
# deriving a name from the commit. A git-derived name could never match the
# spec: the commit that records a value is not the commit whose value it is.
NAME        ?= pidp11
DIST_DIR    ?= dist
RPM_DIR     ?= dist-rpm
SPEC        ?= packaging/pidp11.spec
# Source0 with the macros expanded: the one source of truth for both the
# archive basename and the git archive --prefix below.
SRCTARBALL  := $(shell rpmspec -P $(SPEC) 2>/dev/null \
                   | sed -n 's/^Source0:[[:space:]]*//p' | head -1)
SRCPREFIX   := $(SRCTARBALL:.tar.gz=)
# committed state plus uncommitted changes to tracked files; new files
# must be 'git add'ed before they show up in the tarball
TREE        := $(shell t=$$(git stash create); echo $${t:-HEAD})

CC          ?= gcc
CFLAGS      ?= -O2 -g
B           := $(abspath $(BUILDDIR))

SERVERDIR   := src/11_pidp_server
SIMHSRC     := src/02.3_simh/4.x+realcons/src

# Rewrite the install locations baked into packaging files and launchers.
SUBST = sed -e 's|/usr/libexec/pidp11|$(LIBEXECDIR)|g' \
            -e 's|/usr/share/pidp11|$(DATADIR)|g' \
            -e 's|/var/lib/pidp11|$(STATEDIR)|g' \
            -e 's|/var/log/pidp11|$(LOGDIR)|g' \
            -e 's|/etc/pidp11|$(SYSCONFDIR)/pidp11|g'

all: server scansw paneltest simh $(if $(filter yes,$(WITH_STY)),sty)

$(B):
	mkdir -p $(B)

# Blinkenlight RPC server for the front panel
server: | $(B)
	$(MAKE) -C $(SERVERDIR)/pidp11 MAKE_TARGET_ARCH=RPI OBJDIR=$(B) \
	    CC_DBG_FLAGS='$(CFLAGS)' EXTRA_LDFLAGS='$(LDFLAGS)' \
	    OS_CCDEFS='-DPIDP11_LIBEXECDIR=\"$(LIBEXECDIR)\"' \
	    pidp1170_blinkenlightd

# Front panel SR switch reader
scansw: | $(B)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $(B)/scansw \
	    $(SERVERDIR)/scanswitch/scansw.c $(SERVERDIR)/gpiohdr/gpiohdr.c \
	    $$(pkg-config --cflags --libs libgpiod)

# Front panel LED/switch tester
paneltest: | $(B)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $(B)/paneltest \
	    $(SERVERDIR)/paneltest/paneltest.c $(SERVERDIR)/gpiohdr/gpiohdr.c \
	    $$(pkg-config --cflags --libs libgpiod)

# SIMH with the Blinkenlight console ("realcons")
simh: | $(B)
	$(MAKE) -C '$(SIMHSRC)' -f quickmake BIN=$(B)/ \
	    CC_DBG_FLAGS='$(CFLAGS) -Wno-unused-result' EXTRA_LDFLAGS='$(LDFLAGS)'

# Teletype terminal emulator. Builds in the source tree (st's Makefile).
sty: | $(B)
	$(MAKE) -C src/sty CPPFLAGS='-DPIDP11_SOUNDDIR=\"$(DATADIR)/sounds\"'
	cp src/sty/sty $(B)/sty

# Install what "make" built; deliberately does not rebuild (an RPM build
# runs "make install" in a different environment from "make").
install:
	@test -x $(B)/pidp1170_blinkenlightd -a -x $(B)/pdp11_realcons -a -x $(B)/scansw \
	    -a -x $(B)/paneltest \
	    || { echo "Nothing built in $(B): run 'make' first"; exit 1; }
	install -d $(DESTDIR)$(LIBEXECDIR) $(DESTDIR)$(BINDIR) $(DESTDIR)$(DATADIR)/sounds \
	    $(DESTDIR)$(DATADIR)/systems/idled $(DESTDIR)$(SYSCONFDIR)/pidp11 \
	    $(DESTDIR)$(UNITDIR) $(DESTDIR)$(SYSUSERSDIR) $(DESTDIR)$(TMPFILESDIR) \
	    $(DESTDIR)$(UDEVDIR) $(DESTDIR)$(SUDOERSDIR) $(DESTDIR)$(APPSDIR)
	install -m 0755 $(B)/pidp1170_blinkenlightd $(B)/pdp11_realcons $(B)/scansw \
	    $(DESTDIR)$(LIBEXECDIR)/
	install -m 0755 $(B)/paneltest $(DESTDIR)$(BINDIR)/pidp11-paneltest
	install -m 0755 bin/rebootsimh.sh $(DESTDIR)$(LIBEXECDIR)/
	$(SUBST) packaging/pidp11-run > $(DESTDIR)$(LIBEXECDIR)/pidp11-run
	chmod 0755 $(DESTDIR)$(LIBEXECDIR)/pidp11-run
	install -m 0755 packaging/pidp11-stop $(DESTDIR)$(LIBEXECDIR)/pidp11-stop
	install -m 0755 packaging/pidp11-screen $(DESTDIR)$(LIBEXECDIR)/pidp11-screen
	install -m 0755 packaging/pidp11-attach $(DESTDIR)$(LIBEXECDIR)/pidp11-attach
	install -m 0755 packaging/down.sh $(DESTDIR)$(LIBEXECDIR)/down.sh
	$(SUBST) etc/pdp.sh > $(DESTDIR)$(BINDIR)/pdp11
	chmod 0755 $(DESTDIR)$(BINDIR)/pdp11
	$(SUBST) packaging/pidp11-install-systems > $(DESTDIR)$(BINDIR)/pidp11-install-systems
	chmod 0755 $(DESTDIR)$(BINDIR)/pidp11-install-systems
	install -m 0644 install/boot.ini.bilquist $(DESTDIR)$(DATADIR)/rsx11bq-boot.ini
	install -m 0644 install/boot.ini.211bsd500 $(DESTDIR)$(DATADIR)/211bsd500-boot.ini
	install -m 0644 install/PL500setup.pdf $(DESTDIR)$(DATADIR)/PL500setup.pdf
	install -m 0644 bin/sounds/*.wav $(DESTDIR)$(DATADIR)/sounds/
	install -m 0644 systems/selections $(DESTDIR)$(DATADIR)/systems/
	install -m 0644 systems/idled/boot.ini $(DESTDIR)$(DATADIR)/systems/idled/
	install -m 0644 packaging/pidp11.conf $(DESTDIR)$(SYSCONFDIR)/pidp11/pidp11.conf
	for u in pidp11-server pidp11-simh; do \
	    $(SUBST) packaging/$$u.service > $(DESTDIR)$(UNITDIR)/$$u.service; \
	    chmod 0644 $(DESTDIR)$(UNITDIR)/$$u.service; done
	# Menu entries for the period terminals the package only recommends;
	# their TryExec keys keep them out of the menu when those packages were
	# skipped. They name the /usr layout outright, so there is nothing to
	# rewrite here -- install.sh is what adapts them for the /opt tree.
	install -m 0644 install/vt52.desktop $(DESTDIR)$(APPSDIR)/pidp11-vt52.desktop
	install -m 0644 install/vt52fullscreen.desktop \
	    $(DESTDIR)$(APPSDIR)/pidp11-vt52-fullscreen.desktop
	install -m 0644 install/tek.desktop $(DESTDIR)$(APPSDIR)/pidp11-tek4010.desktop
	install -m 0644 install/vt52.svg install/tek.svg $(DESTDIR)$(DATADIR)/
	install -m 0644 packaging/pidp11.sysusers $(DESTDIR)$(SYSUSERSDIR)/pidp11.conf
	$(SUBST) packaging/pidp11.tmpfiles > $(DESTDIR)$(TMPFILESDIR)/pidp11.conf
	install -d $(DESTDIR)$(SYSCONFDIR)/logrotate.d
	$(SUBST) packaging/pidp11.logrotate > $(DESTDIR)$(SYSCONFDIR)/logrotate.d/pidp11
	chmod 0644 $(DESTDIR)$(SYSCONFDIR)/logrotate.d/pidp11
	chmod 0644 $(DESTDIR)$(TMPFILESDIR)/pidp11.conf
	install -m 0644 packaging/99-pidp11-gpio.rules $(DESTDIR)$(UDEVDIR)/
	$(SUBST) packaging/pidp11.sudoers > $(DESTDIR)$(SUDOERSDIR)/pidp11
	chmod 0440 $(DESTDIR)$(SUDOERSDIR)/pidp11
	install -Dm 0644 man/pdp11.1 $(DESTDIR)$(MANDIR)/man1/pdp11.1
	install -Dm 0644 man/pidp11-install-systems.1 \
	    $(DESTDIR)$(MANDIR)/man1/pidp11-install-systems.1
	install -Dm 0644 man/pidp11-paneltest.1 $(DESTDIR)$(MANDIR)/man1/pidp11-paneltest.1
ifeq ($(WITH_STY),yes)
	install -Dm 0644 man/pidp11-sty.1 $(DESTDIR)$(MANDIR)/man1/pidp11-sty.1
	install -m 0755 $(B)/sty $(DESTDIR)$(BINDIR)/pidp11-sty
	install -m 0644 install/tty.desktop $(DESTDIR)$(APPSDIR)/pidp11-tty.desktop
	install -m 0644 install/tty.svg $(DESTDIR)$(DATADIR)/
endif

# ---- RPM --------------------------------------------------------------------

dist:
	@test -n '$(SRCTARBALL)' \
	    || { echo "Could not read Source0 from $(SPEC) (is rpmspec installed?)"; exit 1; }
	mkdir -p $(DIST_DIR)
	git archive --format=tar --prefix=$(SRCPREFIX)/ $(TREE) | gzip > $(DIST_DIR)/$(SRCTARBALL)

rpm: dist
	mkdir -p $(RPM_DIR)
	rpmbuild -ba \
	  --define "_sourcedir $(CURDIR)/$(DIST_DIR)" \
	  --define "_rpmdir $(CURDIR)/$(RPM_DIR)" \
	  --define "_srcrpmdir $(CURDIR)/$(RPM_DIR)" \
	  --define "_rpmfilename %%{NAME}-%%{VERSION}-%%{RELEASE}.%%{ARCH}.rpm" \
	  $(SPEC)

rpmlint: rpm
	rpmlint -c packaging/rpmlint.toml packaging/pidp11.spec $(RPM_DIR)/*.rpm

clean:
	rm -rf $(B) $(DIST_DIR) $(RPM_DIR)
	-$(MAKE) -C src/sty clean

.PHONY: all server scansw paneltest simh sty install dist rpm rpmlint clean
