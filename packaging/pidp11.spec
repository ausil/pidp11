%global srcdate 20261127

Name:           pidp11
Version:        2026.11
Release:        1.%{srcdate}%{?dist}
Summary:        PiDP-11 front panel server and SIMH PDP-11 simulator

# FIXME: unreviewed. The tree mixes SIMH and BlinkenBone (MIT-style), st
# (MIT), and slirp, which has its own permissive notice. The origin and
# licence of the Teletype sound samples is not recorded in the repository.
License:        MIT
URL:            https://github.com/obsolescence/pidp11
%global srcname %{name}-%{version}-%{srcdate}
Source0:        %{srcname}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  file
BuildRequires:  pkgconfig
BuildRequires:  libgpiod-devel >= 2.0
BuildRequires:  libtirpc-devel
BuildRequires:  readline-devel
BuildRequires:  libpcap-devel
BuildRequires:  SDL2-devel
BuildRequires:  SDL2_image-devel
BuildRequires:  SDL2_ttf-devel
BuildRequires:  SDL2_mixer-devel
BuildRequires:  libX11-devel
BuildRequires:  libXft-devel
BuildRequires:  fontconfig-devel
BuildRequires:  freetype-devel
BuildRequires:  desktop-file-utils
BuildRequires:  systemd-rpm-macros

Requires:       rpcbind
Requires:       screen
Requires:       sudo
Requires:       tar
Requires:       gzip
Requires:       xz
Requires:       bzip2
Requires:       /usr/bin/curl
Recommends:     %{name}-sty = %{version}-%{release}
Recommends:     vt05
Recommends:     tek4010
%{?systemd_requires}

%description
A PDP-11 simulator (SIMH) together with the Blinkenlight server that drives
the PiDP-11 front panel. Two services are installed: the panel server
(pidp11-server, which works even without panel hardware) and the
simulator, whose console is a screen session.

Disk images live in /var/lib/pidp11/systems and are not part of this
package; fetch them with "pidp11-install-systems". Enable and start the
simulator, then attach to its console with "pdp11" (the user must be in
group pidp11).

The console works in any terminal. The recommended vt05 and tek4010
packages give it a period-correct one, and can be pointed at the serial
lines as extra terminals for other users.

%package sty
Summary:        Teletype terminal emulator for the PiDP-11
Requires:       %{name} = %{version}-%{release}

%description sty
sty is an X11 terminal emulator styled after a Teletype, with sampled
Teletype sound. The desktop entry opens it attached to the PiDP-11
console. For other period terminals on the console, or extra terminals
for more users of this multi-user machine, install the vt05 or tek4010
packages.

%prep
%autosetup -n %{srcname}

%build
%set_build_flags
%make_build PREFIX=%{_prefix}

%install
%make_install PREFIX=%{_prefix}

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/pidp11-tty.desktop \
    %{buildroot}%{_datadir}/applications/pidp11-vt52.desktop \
    %{buildroot}%{_datadir}/applications/pidp11-vt52-fullscreen.desktop \
    %{buildroot}%{_datadir}/applications/pidp11-tek4010.desktop

%post
systemd-tmpfiles --create %{_tmpfilesdir}/%{name}.conf || :
%systemd_post pidp11-server.service pidp11-simh.service

%preun
%systemd_preun pidp11-simh.service pidp11-server.service

%postun
%systemd_postun_with_restart pidp11-server.service pidp11-simh.service

%files
%doc README.md
%doc install/PL500setup.pdf
%{_bindir}/pdp11
%{_bindir}/pidp11-paneltest
%{_bindir}/pidp11-install-systems
%{_libexecdir}/pidp11/
%{_unitdir}/pidp11-server.service
%{_unitdir}/pidp11-simh.service
%{_sysusersdir}/%{name}.conf
%{_tmpfilesdir}/%{name}.conf
%{_udevrulesdir}/99-pidp11-gpio.rules
%ghost %dir %attr(0755,pidp11,pidp11) /run/pidp11
%ghost %dir %attr(0755,pidp11,pidp11) %{_sharedstatedir}/pidp11
%ghost %dir %attr(0755,pidp11,pidp11) %{_sharedstatedir}/pidp11/systems
%ghost %dir %attr(0755,pidp11,pidp11) %{_localstatedir}/log/pidp11
%dir %{_sysconfdir}/pidp11
%config(noreplace) %{_sysconfdir}/pidp11/pidp11.conf
%config(noreplace) %{_sysconfdir}/logrotate.d/pidp11
%attr(0440,root,root) %config(noreplace) %{_sysconfdir}/sudoers.d/pidp11
%dir %{_datadir}/pidp11
%{_datadir}/pidp11/systems/
%{_datadir}/pidp11/rsx11bq-boot.ini
%{_datadir}/pidp11/211bsd500-boot.ini
%{_datadir}/pidp11/PL500setup.pdf
%{_datadir}/pidp11/vt52.svg
%{_datadir}/pidp11/tek.svg
%{_datadir}/applications/pidp11-vt52.desktop
%{_datadir}/applications/pidp11-vt52-fullscreen.desktop
%{_datadir}/applications/pidp11-tek4010.desktop
%{_mandir}/man1/pdp11.1*
%{_mandir}/man1/pidp11-install-systems.1*
%{_mandir}/man1/pidp11-paneltest.1*

%files sty
%doc README.md
%{_bindir}/pidp11-sty
%dir %{_datadir}/pidp11
%{_datadir}/pidp11/sounds/
%{_datadir}/pidp11/tty.svg
%{_datadir}/applications/pidp11-tty.desktop
%{_mandir}/man1/pidp11-sty.1*

%changelog
* Fri Nov 27 2026 Dennis Gilmore <dennis@ausil.us> - 2026.11-1.20261127
- update the git snapshot
- add an entry for octal 500 to boot the 35th anniversary 2.11 BSD patch level 500
- fetch the tape for patch level 500
- add wrappers around the screen calls to make sure everything works 

* Thu Nov 05 2026 Dennis Gilmore <dennis@ausil.us> - 2026.11-0.1.20261105
- Snapshot of upstream 44a98d6.
- Recommend the period terminal packages (vt05, tek4010) and the sty
  subpackage, rather than leaving them to be discovered in the README
- CalVer Version (YYYY.MM) with a date in Release telling the snapshots of
  one month apart, and nothing in the spec derived from git, so the source
  RPM builds outside the checkout with no macros passed
