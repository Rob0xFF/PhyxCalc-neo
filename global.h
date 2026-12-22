/**************************************************************************
**
** This file is part of PhyxCalc.
**
** PhyxCalc is free software: you can redistribute it and/or modify
** it under the terms of the GNU General Public License as published by
** the Free Software Foundation, either version 3 of the License, or
** (at your option) any later version.
**
** PhyxCalc is distributed in the hope that it will be useful,
** but WITHOUT ANY WARRANTY; without even the implied warranty of
** MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
** GNU General Public License for more details.
**
** You should have received a copy of the GNU General Public License
** along with PhyxCalc.  If not, see <http://www.gnu.org/licenses/>.
**
***************************************************************************/

#ifndef GLOBAL_H
#define GLOBAL_H

#define LAST_CHANGE __DATE__ " " __TIME__
#define MATH_OPERATORS "[+\\-\\*/\\(\\)<>!\\^=]"

#if defined(Q_OS_SYMBIAN) || defined(Q_OS_ANDROID) || defined(Q_WS_SIMULATOR) || defined(Q_WS_MAEMO_5)
#define MOBILE_VERSION
#endif

#include <QFont>
#include <QColor>
#include <QList>
#include "phynumeric.h"

#ifdef Q_OS_ANDROID
#define _BIG_ENDIAN
#endif

#define PHYX_FLOAT_NULL PhyxFloatDataType(0)
#define PHYX_FLOAT_ONE PhyxFloatDataType(1)
#define PHYX_FLOAT_TWO PhyxFloatDataType(2)
#define PHYX_FLOAT_THREE PhyxFloatDataType(3)
#define PHYX_FLOAT_TEN PhyxFloatDataType(10)
#define PHYX_FLOAT_THOUSAND PhyxFloatDataType(1000)
#define FRACTION_MAX PhyxFloatDataType("1e19")
#define FRACTION_MIN PhyxFloatDataType("1e-19")
#define FRACTION_BIGGEST PhyxFloatDataType("999999999999999999")

//structure for colorScheme Items
typedef struct {
    QColor  foregroundColor;
    QColor  backgroundColor;
    bool    bold;
    bool    italic;
} colorSchemeItem;

typedef struct {
    QString interfaceLanguage = "de";
    struct {
        struct {
            int decimalPrecision;
            char format;
            bool useFractions;
            QChar decimalSeparator;
        } numbers;
        int unitMode;
        QString imaginaryUnit;
        int prefixMode;
    } output;
    struct {
        struct {
            bool outputWithNumbers;
            bool outputResult;
        } expression;
    } lineParser;
    struct {
        QFont font;
        bool useSyntaxHighlighter;
        QList<colorSchemeItem> colorScheme;
    } textEditor;
    struct {
        bool autoShowPlotWindow;
    } plot;
} AppSettings;

#endif // GLOBAL_H
