Name:       harbour-askel

Summary:    Askel step counter
Version:    0.2.0
Release:    1
License:    MIT
URL:        https://example.org/harbour-askel
Source0:    %{name}-%{version}.tar.bz2
Requires:   sailfishsilica-qt5 >= 0.10.9
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5DBus)
BuildRequires:  pkgconfig(Qt5Sql)
BuildRequires:  pkgconfig(Qt5Network)
BuildRequires:  pkgconfig(sensord-qt5)
BuildRequires:  desktop-file-utils

%description
A colorful step counter for Sailfish OS using the sensorfwd hardware
step counter: daily goal ring, hourly activity, streaks and history.
A background service records steps even when the app is closed.

%prep
%setup -q -n %{name}-%{version}

%build
%qmake5 VERSION=%{version}
%make_build

%install
%qmake5_install
# start the background service with the user session
mkdir -p %{buildroot}%{_userunitdir}/post-user-session.target.wants
ln -s ../harbour-askel-daemon.service \
  %{buildroot}%{_userunitdir}/post-user-session.target.wants/harbour-askel-daemon.service

desktop-file-install --delete-original \
  --dir %{buildroot}%{_datadir}/applications \
   %{buildroot}%{_datadir}/applications/*.desktop

%post
# load the step counter config shipped with the package
systemctl try-restart sensorfwd.service || :
# (re)start the background service for the logged-in user
systemctl-user daemon-reload || :
systemctl-user restart harbour-askel-daemon.service || :

%preun
if [ $1 -eq 0 ]; then
  systemctl-user stop harbour-askel-daemon.service || :
fi

%postun
systemctl try-restart sensorfwd.service || :
systemctl-user daemon-reload || :

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_bindir}/%{name}-daemon
%{_userunitdir}/%{name}-daemon.service
%{_userunitdir}/post-user-session.target.wants/%{name}-daemon.service
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
%config %{_sysconfdir}/sensorfw/sensord.conf.d/90-askel-stepcounter.conf
