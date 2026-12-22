QT += core gui widgets printsupport svg
CONFIG += console c++17 release
CONFIG -= app_bundle debug
TEMPLATE = app
TARGET = document_oracle
ROOT = $$clean_path($$PWD/../..)
INCLUDEPATH += $$ROOT $$ROOT/tests/qt
macx {
    isEmpty(HOMEBREW_PREFIX): HOMEBREW_PREFIX = /opt/homebrew
    isEmpty(QWT_PREFIX): QWT_PREFIX = $$HOMEBREW_PREFIX/opt/qwt-qt5
    INCLUDEPATH += $$HOMEBREW_PREFIX/opt/boost/include $$QWT_PREFIX/lib/qwt.framework/Headers
    LIBS += -F$$QWT_PREFIX/lib -framework qwt
}
SOURCES += $$PWD/document_oracle.cpp $$ROOT/tests/qt/lineparser.cpp $$ROOT/tests/qt/unitloader.cpp \
    $$ROOT/tests/qt/plotwindow.cpp $$ROOT/tests/qt/plotdialog.cpp $$ROOT/tests/qt/phyxsyntaxhighlighter.cpp \
    $$ROOT/phyxcalculator.cpp $$ROOT/phyxunit.cpp $$ROOT/phyxcompoundunit.cpp \
    $$ROOT/phyxunitsystem.cpp $$ROOT/phyxvariable.cpp $$ROOT/phyxvariablemanager.cpp $$ROOT/qearleyparser.cpp
HEADERS += $$ROOT/tests/qt/lineparser.h $$ROOT/tests/qt/unitloader.h $$ROOT/tests/qt/plotwindow.h $$ROOT/tests/qt/plotdialog.h \
    $$ROOT/tests/qt/phyxsyntaxhighlighter.h $$ROOT/phyxcalculator.h $$ROOT/phyxunit.h \
    $$ROOT/phyxcompoundunit.h $$ROOT/phyxunitsystem.h $$ROOT/phyxvariable.h \
    $$ROOT/phyxvariablemanager.h $$ROOT/qearleyparser.h $$ROOT/phynumeric.h
FORMS += $$ROOT/tests/qt/plotwindow.ui $$ROOT/tests/qt/plotdialog.ui
RESOURCES += $$ROOT/settings.qrc
