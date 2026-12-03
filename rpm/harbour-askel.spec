Name:       harbour-askel

Summary:    Askel step counter
Version:    0.3.0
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
Steps are recorded by the separate harbour-askel-daemon package.

%package -n harbour-askel-daemon
Summary:    Background step counting service for Askel

%description -n harbour-askel-daemon
Keeps the Jolla Phone 2026 hardware step counter running and records steps
for the Askel app, also while the app is closed and the phone sleeps.
Enables the step counter in sensorfwd, which is disabled by default.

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

%post -n harbour-askel-daemon
# load the step counter config shipped with the package
systemctl try-restart sensorfwd.service || :
# (re)start the background service for the logged-in user
systemctl-user daemon-reload || :
systemctl-user restart harbour-askel-daemon.service || :

%preun -n harbour-askel-daemon
if [ $1 -eq 0 ]; then
  systemctl-user stop harbour-askel-daemon.service || :
fi

%postun -n harbour-askel-daemon
# back to the stock sensorfwd configuration on uninstall
systemctl try-restart sensorfwd.service || :
systemctl-user daemon-reload || :

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png

%files -n harbour-askel-daemon
%defattr(-,root,root,-)
%{_bindir}/harbour-askel-daemon
%{_userunitdir}/harbour-askel-daemon.service
%{_userunitdir}/post-user-session.target.wants/harbour-askel-daemon.service
%config %{_sysconfdir}/sensorfw/sensord.conf.d/90-askel-stepcounter.conf
