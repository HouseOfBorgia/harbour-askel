TEMPLATE = app
TARGET = harbour-askel-daemon

QT = core dbus sql network
CONFIG += c++11 link_pkgconfig
PKGCONFIG += sensord-qt5

isEmpty(VERSION): VERSION = 0.0.0
DEFINES += ASKEL_VERSION=\\\"$$VERSION\\\"

INCLUDEPATH += ../common
SOURCES += \
    main.cpp \
    stepcollector.cpp \
    ../common/stepstore.cpp
HEADERS += \
    stepcollector.h \
    ../common/stepstore.h

target.path = /usr/bin

service.files = harbour-askel-daemon.service
service.path = /usr/lib/systemd/user

# Enables sensorfwd's step counter, which is disabled by default.
sensorconf.files = config/90-askel-stepcounter.conf
sensorconf.path = /etc/sensorfw/sensord.conf.d

INSTALLS += target service sensorconf
