QT += core gui
QT -= widgets
CONFIG += console c++17 release
CONFIG -= app_bundle debug
TEMPLATE = app
TARGET = original_syntax_test
INCLUDEPATH += .. /opt/homebrew/opt/boost/include
SOURCES += original_syntax_test.cpp ../phyxcalculator.cpp ../phyxunit.cpp ../phyxcompoundunit.cpp ../phyxunitsystem.cpp ../phyxvariable.cpp ../phyxvariablemanager.cpp ../qearleyparser.cpp
HEADERS += ../phyxcalculator.h ../phyxunit.h ../phyxcompoundunit.h ../phyxunitsystem.h ../phyxvariable.h ../phyxvariablemanager.h ../qearleyparser.h
RESOURCES += ../settings.qrc

HEADERS += ../phynumeric.h
