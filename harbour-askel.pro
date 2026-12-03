TARGET = harbour-askel

CONFIG += sailfishapp c++11
QT += dbus sql network

SOURCES += \
    src/main.cpp \
    src/stepsensor.cpp \
    src/steptracker.cpp

HEADERS += \
    src/stepsensor.h \
    src/steptracker.h

DISTFILES += \
    qml/harbour-askel.qml \
    qml/cover/CoverPage.qml \
    qml/pages/*.qml \
    qml/components/*.qml \
    qml/js/*.js \
    qml/images/*.png \
    rpm/harbour-askel.spec \
    translations/*.ts \
    harbour-askel.desktop \
    config/90-askel-stepcounter.conf

# Enables sensorfwd's step counter, which is disabled by default.
sensorconf.files = config/90-askel-stepcounter.conf
sensorconf.path = /etc/sensorfw/sensord.conf.d
INSTALLS += sensorconf

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

CONFIG += sailfishapp_i18n
TRANSLATIONS += translations/harbour-askel-fi.ts
