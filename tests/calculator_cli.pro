QT += core gui
QT -= widgets
CONFIG += console c++17
CONFIG -= app_bundle debug
CONFIG += release
TEMPLATE = app
TARGET = calculator_cli
INCLUDEPATH += ..
macx: INCLUDEPATH += /opt/homebrew/opt/boost/include /usr/local/opt/boost/include
SOURCES += calculator_cli.cpp ../phyxcalculator.cpp ../phyxunit.cpp ../phyxcompoundunit.cpp ../phyxunitsystem.cpp ../phyxvariable.cpp ../phyxvariablemanager.cpp ../qearleyparser.cpp
HEADERS += ../phyxcalculator.h ../phyxunit.h ../phyxcompoundunit.h ../phyxunitsystem.h ../phyxvariable.h ../phyxvariablemanager.h ../qearleyparser.h
RESOURCES += ../settings.qrc

HEADERS += ../phynumeric.h
