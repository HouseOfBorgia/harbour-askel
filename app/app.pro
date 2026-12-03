TARGET = harbour-askel

CONFIG += sailfishapp c++11
QT += sql

INCLUDEPATH += ../common
SOURCES += \
    src/main.cpp \
    src/steptracker.cpp \
    ../common/stepstore.cpp

HEADERS += \
    src/steptracker.h \
    ../common/stepstore.h

DISTFILES += \
    qml/harbour-askel.qml \
    qml/cover/CoverPage.qml \
    qml/pages/*.qml \
    qml/components/*.qml \
    qml/js/*.js \
    qml/images/*.png \
    translations/*.ts \
    harbour-askel.desktop

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

CONFIG += sailfishapp_i18n
TRANSLATIONS += translations/harbour-askel-fi.ts
