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

#include "lineparser.h"
#include "editortheme.h"
#include <QApplication>
#include <QFontDatabase>

namespace {
class TableRefresh
{
public:
    explicit TableRefresh(QTableWidget *table) : m_table(table), m_sorted(table->isSortingEnabled())
    {
        m_table->setSortingEnabled(false);
    }
    ~TableRefresh() { m_table->setSortingEnabled(m_sorted); }
private:
    QTableWidget *m_table;
    bool m_sorted;
};
}

LineParser::LineParser(QObject *)
{
    m_loading = true;
    m_phyxCalculator = new PhyxCalculator(this);
    connect(m_phyxCalculator, SIGNAL(outputResult()),
            this, SLOT(outputResult()));
    connect(m_phyxCalculator, SIGNAL(outputError()),
            this, SLOT(outputError()));
    connect(m_phyxCalculator, SIGNAL(outputConverted(QString)),
            this, SLOT(outputConverted(QString)));
    connect(m_phyxCalculator, SIGNAL(outputText(QString)),
            this, SLOT(outputText(QString)));
    connect(m_phyxCalculator, SIGNAL(variablesChanged()),
            this, SLOT(showVariables()));
    connect(m_phyxCalculator, SIGNAL(constantsChanged()),
            this, SLOT(showConstants()));
    connect(m_phyxCalculator, SIGNAL(unitsChanged()),
            this, SLOT(updateUnits()));
    connect(m_phyxCalculator, SIGNAL(prefixesChanged()),
            this, SLOT(updatePrefixes()));
    connect(m_phyxCalculator, SIGNAL(functionsChanged()),
            this, SLOT(updateFunctions()));
    connect(m_phyxCalculator, SIGNAL(datasetsChanged()),
            this, SLOT(updateDatasets()));
    connect(m_phyxCalculator,SIGNAL(datasetsChanged()),
            this, SLOT(showPlotWindow()));
}

LineParser::~LineParser()
{
}

void LineParser::parseLine(bool linebreak)
{
    replaceSymbols();     //replace greek units
    int previousPosition = m_calculationEdit->textCursor().position();  //save cursor position

    const QString curLineText = getCurrentLine();
    bool commentOnly = false;
    const QString expression = currentLineExpression(&commentOnly);
    if (curLineText.isEmpty() || !(curLineText.at(0) == '='))
    {
        // Only a real empty input ends list mode. Comments, including blank
        // lines inside a block comment, must leave an active list untouched.
        if (!commentOnly)
        {
            m_phyxCalculator->setExpression(expression);
            if (!m_phyxCalculator->expression().isEmpty())
                m_phyxCalculator->evaluate();
        }
    }

    refreshNumberFormats();
    if (linebreak)
        insertNewLine();
    else //when Ctrl was pressed, restore cursor
    {
        QTextCursor textCursor = m_calculationEdit->textCursor();
        textCursor.setPosition(previousPosition);
        m_calculationEdit->setTextCursor(textCursor);
    }
}

void LineParser::parseAll()
{
    QTextCursor textCursor = m_calculationEdit->textCursor();
    textCursor.movePosition(QTextCursor::Start, QTextCursor::MoveAnchor);
    m_calculationEdit->setTextCursor(textCursor);

    parseFromCurrentPosition();
}

void LineParser::parseFromCurrentPosition()
{
    QTextCursor textCursor = m_calculationEdit->textCursor();
    textCursor.movePosition(QTextCursor::StartOfBlock, QTextCursor::MoveAnchor);
    m_calculationEdit->setTextCursor(textCursor);

    if (m_calculationEdit->document()->isEmpty())
        return;
    for (;;)
    {
        const QTextBlock block = m_calculationEdit->textCursor().block();
        const bool lastInputBlock = !block.next().isValid();
        const bool lastEmptyBlock = lastInputBlock && block.text().isEmpty();
        // An existing final empty line is significant: it completes a list.
        // Do not repeatedly append/re-evaluate an empty line created by us.
        parseLine(!lastEmptyBlock);
        if (lastInputBlock)
        {
            // List completion may have filled the final blank with its result.
            // Retain one blank terminator so recalculation remains idempotent.
            if (lastEmptyBlock && !m_calculationEdit->document()->lastBlock().text().isEmpty())
            {
                QTextCursor endCursor = m_calculationEdit->textCursor();
                endCursor.movePosition(QTextCursor::End);
                m_calculationEdit->setTextCursor(endCursor);
                insertNewLine();
            }
            break;
        }
    }
}

void LineParser::replaceSymbols()
{
    QString curLineText,
            oldLine;

    curLineText = getCurrentLine();
    oldLine = curLineText;

    for (int i = 0; i < m_unitLoader->symbols()->size(); i++)
    {
        curLineText.replace(m_unitLoader->symbols()->at(i).name, m_unitLoader->symbols()->at(i).symbol, Qt::CaseSensitive);
    }

    //if line not unchanged replace current line
    if (curLineText != oldLine)
    {
        replaceCurrentLine(curLineText);
    }
}

QString LineParser::getCurrentLine()
{
    return m_calculationEdit->textCursor().block().text().trimmed();
}

bool LineParser::resultLineSelected()
{
    QString curLineText = getCurrentLine();

    if (!curLineText.isEmpty() && (curLineText.at(0) == '='))
        return true;
    else
        return false;
}

QString LineParser::currentLineExpression(bool *commentOnly) const
{
    bool inComment = false;
    const QTextBlock current = m_calculationEdit->textCursor().block();
    for (QTextBlock block = m_calculationEdit->document()->firstBlock();
         block.isValid(); block = block.next())
    {
        QString expression = block.text();
        bool quoted = false;
        bool sawComment = inComment;
        // Generated result text is not source code and cannot open comments.
        const bool resultLine = !inComment && expression.trimmed().startsWith('=');
        if (!resultLine)
        {
            for (int i = 0; i < expression.size(); ++i)
            {
                if (inComment)
                {
                    if (expression.mid(i, 2) == "*/")
                    {
                        expression[i] = ' ';
                        expression[++i] = ' ';
                        inComment = false;
                    }
                    else
                        expression[i] = ' ';
                }
                else if (expression.at(i) == '"')
                    quoted = !quoted;
                else if (!quoted && expression.mid(i, 2) == "//")
                {
                    expression.replace(i, expression.size() - i,
                                       QString(expression.size() - i, ' '));
                    sawComment = true;
                    break;
                }
                else if (!quoted && expression.mid(i, 2) == "/*")
                {
                    expression[i] = ' ';
                    expression[++i] = ' ';
                    inComment = true;
                    sawComment = true;
                }
            }
        }
        if (block == current)
        {
            if (commentOnly != NULL)
                *commentOnly = sawComment && expression.trimmed().isEmpty();
            return expression.trimmed();
        }
    }
    if (commentOnly != NULL)
        *commentOnly = false;
    return QString();
}

bool LineParser::commentLineSelected()
{
    bool commentOnly = false;
    currentLineExpression(&commentOnly);
    return commentOnly;
}

QString LineParser::variableToolTip(QString name)
{
    QString output;
    PhyxVariable *variable = m_phyxCalculator->variable(name);
    PhyxCalculator::ResultVariable outputVariable;

    outputVariable = m_phyxCalculator->formatVariable(variable,
                                                (PhyxCalculator::OutputMode)m_appSettings->output.unitMode,
                                                (PhyxCalculator::PrefixMode)m_appSettings->output.prefixMode,
                                                m_appSettings->output.numbers.decimalPrecision,
                                                m_appSettings->output.numbers.format,
                                                m_appSettings->output.imaginaryUnit,
                                                m_appSettings->output.numbers.useFractions);

    output.append(tr("<b>Variable %1</b><br>").arg(name));
    output.append(tr("Value: %1%2").arg(outputVariable.value).arg(outputVariable.unit));
    if (!variable->unit()->isDimensionlessUnit())
        output.append(tr("<br>Dimension: %1").arg(variable->unit()->dimensionString()));

    return output;
}

QString LineParser::constantToolTip(QString name)
{
    QString output;
    name.chop(1);
    PhyxVariable *variable = m_phyxCalculator->constant(name);
    PhyxCalculator::ResultVariable outputVariable;

    outputVariable = m_phyxCalculator->formatVariable(variable,
                                                (PhyxCalculator::OutputMode)m_appSettings->output.unitMode,
                                                (PhyxCalculator::PrefixMode)m_appSettings->output.prefixMode,
                                                m_appSettings->output.numbers.decimalPrecision,
                                                m_appSettings->output.numbers.format,
                                                m_appSettings->output.imaginaryUnit,
                                                m_appSettings->output.numbers.useFractions);

    output.append(tr("<b>Constant %1</b><br>").arg(name));
    output.append(tr("Value: %1%2").arg(outputVariable.value).arg(outputVariable.unit));
    if (!variable->unit()->isDimensionlessUnit())
        output.append(tr("<br>Dimension: %1").arg(variable->unit()->dimensionString()));


    return output;
}

QString LineParser::functionToolTip(QString name)
{
    QString output;
    PhyxVariableManager::PhyxFunction * function = m_phyxCalculator->function(name);

    output.append(tr("<b>Function %1</b>").arg(name));
    if (function != NULL)
    {
        QString parameters;
        for (int i = function->parameterCount()-1; i >= 0; i--)
        {
            if (i < (function->parameterCount()-1))
                parameters.append("; ");
            parameters.append(function->parameters.at(i));
        }
        output.append(tr("<br>Parameters: %1<br>").arg(parameters));
        output.append(tr("Expression: %1").arg(function->expression));
    }

    return output;
}

void LineParser::replaceCurrentLine(QString text)
{
    QTextCursor textCursor = m_calculationEdit->textCursor();
    textCursor.clearSelection();
    textCursor.movePosition(QTextCursor::EndOfBlock, QTextCursor::MoveAnchor);
    textCursor.movePosition(QTextCursor::StartOfBlock, QTextCursor::KeepAnchor);
    textCursor.removeSelectedText();
    textCursor.insertText(text);
    textCursor.movePosition(QTextCursor::EndOfBlock, QTextCursor::MoveAnchor);
    m_calculationEdit->setTextCursor(textCursor);
}

void LineParser::insertOutput(QString text, bool error)
{
    QTextCursor cursor = m_calculationEdit->textCursor();
    cursor.clearSelection();
    QTextBlock block = cursor.block();
    QTextBlock outputBlock;

    // A blank line completes list mode. Reuse its previous result when the
    // document is recalculated instead of appending duplicate list totals.
    if (block.text().trimmed().isEmpty() && block.previous().isValid() &&
        block.previous().text().trimmed().startsWith('='))
        outputBlock = block.previous();
    else if (block.text().isEmpty())
        outputBlock = block;
    else if (block.next().isValid() &&
             (block.next().text().isEmpty() || block.next().text().trimmed().startsWith('=')))
        outputBlock = block.next();

    if (outputBlock.isValid())
    {
        cursor.setPosition(outputBlock.position());
        cursor.movePosition(QTextCursor::EndOfBlock, QTextCursor::KeepAnchor);
        cursor.removeSelectedText();
    }
    else
    {
        // Insert after the complete input block, preserving the next source
        // line. Inserting at StartOfBlock used to prepend output to the input.
        cursor.movePosition(QTextCursor::EndOfBlock);
        cursor.insertBlock();
    }
    QTextBlockFormat blockFormat = cursor.blockFormat();
    blockFormat.setProperty(EditorTheme::ErrorOutputProperty, error);
    cursor.setBlockFormat(blockFormat);
    cursor.insertHtml(text);
    m_calculationEdit->setTextCursor(cursor);
}

void LineParser::insertNewLine(bool force)
{
    QTextCursor textCursor = m_calculationEdit->textCursor();

    if (!force)
        textCursor.movePosition(QTextCursor::EndOfBlock, QTextCursor::MoveAnchor);

    if (textCursor.atEnd() || force) {
        textCursor.insertText("\n");
        QTextBlockFormat format = textCursor.blockFormat();
        format.clearProperty(EditorTheme::ErrorOutputProperty);
        textCursor.setBlockFormat(format);
    } else
        textCursor.movePosition(QTextCursor::NextBlock, QTextCursor::MoveAnchor);


    m_calculationEdit->setTextCursor(textCursor);
}

void LineParser::deleteLine()
{
    QTextCursor textCursor = m_calculationEdit->textCursor();
    textCursor.clearSelection();
    textCursor.movePosition(QTextCursor::EndOfBlock, QTextCursor::MoveAnchor);
    textCursor.movePosition(QTextCursor::StartOfBlock, QTextCursor::KeepAnchor);
    textCursor.removeSelectedText();
    textCursor.deletePreviousChar();    //delete newline character
    m_calculationEdit->setTextCursor(textCursor);
}

void LineParser::appendLine(const QString &line)
{
    QTextCursor textCursor = m_calculationEdit->textCursor();
    textCursor.movePosition(QTextCursor::End, QTextCursor::MoveAnchor); //move to the end
    if (!textCursor.block().text().isEmpty())
        textCursor.insertBlock();
    QTextBlockFormat format = textCursor.blockFormat();
    format.clearProperty(EditorTheme::ErrorOutputProperty);
    textCursor.setBlockFormat(format);
    const int inputStart = textCursor.position();
    // Appended input (e.g. a plot command) is source text, not a replacement
    // result. Preserve the previous result and any literal HTML characters.
    textCursor.insertText(line);
    textCursor.setPosition(inputStart);
    m_calculationEdit->setTextCursor(textCursor);

    parseFromCurrentPosition(); //parse the line
}

QString LineParser::replaceVariables(QString expression, bool insertValue, bool insertUnit)
{
    QMapIterator<QString, PhyxVariable*> i(*m_phyxCalculator->variables());

    //get the size of the biggest item
    int maxSize = 0;
    while (i.hasNext()) {
        i.next();
        if (i.key().size() > maxSize)
            maxSize = i.key().size();
    }
    i.toFront();

    //replace vars, beginning with the biggest
    for (int j = maxSize; j > 0; j--)
    {
        while (i.hasNext()) {
             i.next();
             if (i.key().size() == j) {
                 QString variableName = i.key();
                 int pos = expression.indexOf(variableName);
                 if (pos != -1)
                 {
                    QString variableValue;
                    if (insertValue)
                    {
                        variableValue.append(PhyxCalculator::complexToString(i.value()->value(),
                                                                             m_appSettings->output.numbers.decimalPrecision,
                                                                             m_appSettings->output.numbers.format,
                                                                             m_appSettings->output.imaginaryUnit, false, false,
                                                                             m_phyxCalculator->decimalSeparator()));
                    }
                    if (insertUnit)
                        variableValue.append(i.value()->unit()->symbol());
                    expression.replace(variableName, variableValue);
                 }
             }
         }
        i.toFront();
    }

    return expression;
}

void LineParser::updateSettings()
{
    m_phyxCalculator->setDecimalSeparator(m_appSettings->output.numbers.decimalSeparator);
    m_displayDecimalSeparator = m_phyxCalculator->decimalSeparator();
    // Keep the formatter attached for readable error output even when syntax
    // colours are disabled. It respects that preference in highlightBlock().
    m_syntaxHighlighter->setDocument(m_calculationEdit->document());
    updateTheme();
    showConstants();
    showVariables();
    updateUnits();
    updatePrefixes();
    updateFunctions();
    updateDatasets();
}

void LineParser::refreshNumberFormats()
{
    if (isLoading() || m_displayDecimalSeparator == m_phyxCalculator->decimalSeparator())
        return;
    m_displayDecimalSeparator = m_phyxCalculator->decimalSeparator();
    showVariables();
    showConstants();
    updateUnits();
    updatePrefixes();
}

void LineParser::updateTheme()
{
    QPalette palette = QApplication::palette("QTextEdit");
    palette = m_classicMode ? EditorTheme::classicPalette(palette)
                           : EditorTheme::editorPalette(m_appSettings->textEditor.colorScheme, palette);
    m_calculationEdit->setPalette(palette);
    // A styled parent can leave the scroll area's viewport with its inherited
    // palette. Give the surface that actually paints the same resolved colours.
    m_calculationEdit->viewport()->setPalette(palette);
    m_calculationEdit->viewport()->setAutoFillBackground(true);
    m_calculationEdit->setStyleSheet(QString("QTextEdit { background-color: %1; color: %2; "
                                            "selection-background-color: %3; selection-color: %4; border: 0; }")
            .arg(palette.color(QPalette::Base).name(), palette.color(QPalette::Text).name(),
                 palette.color(QPalette::Highlight).name(), palette.color(QPalette::HighlightedText).name()));
    QFont font = m_appSettings->textEditor.font;
    if (m_classicMode) {
        font = QFont("Arial");
        font.setPixelSize(15);
    } else if ((font.family() == "DejaVu Sans Mono" && font.pointSize() == 9)
               || font.family() == "Monospace") {
        font = QFontDatabase::systemFont(QFontDatabase::FixedFont);
        font.setPointSize(14);
    }
    m_calculationEdit->setFont(font);
    m_calculationEdit->setFrameStyle(QFrame::NoFrame);
    m_calculationEdit->document()->setDocumentMargin(m_classicMode ? 5 : 22);
    m_syntaxHighlighter->setAppSettings(m_appSettings);
    m_syntaxHighlighter->setEditorPalette(palette);
    m_syntaxHighlighter->setClassicMode(m_classicMode);
    m_syntaxHighlighter->updateFormats();
}

QString LineParser::removeWhitespace(QString string)
{
    string = string.simplified();
    string.replace(" ", "");
    return string;
}

QString LineParser::exportFormelEditor()
{
    QString text;
    QStringList textLines;
    int pos,
        depth;
    QRegExp regExp;

    enum ExportTarget {
        MathTarget,
        LatexTarget
    };

    QString subscriptStart,
            subscriptEnd,
            invisibleBraceStart,
            invisibleBraceEnd,
            fractionBrace1Start,
            fractionBrace1End,
            fractionBrace2Start,
            fractionBrace2End,
            fractionOver,
            curlyBraceStart,
            curlyBraceEnd,
            functionPattern;

    ExportTarget target = LatexTarget;

    if ((target == LatexTarget) || (target == MathTarget))
    {
        subscriptStart = "_{";
        subscriptEnd = "}";
        invisibleBraceStart = "{";
        invisibleBraceEnd = "}";
        fractionBrace1Start = "{";
        fractionBrace1End = "}";
        fractionBrace2Start = "{";
        fractionBrace2End = "}";
    }
    if (target == LatexTarget)
    {
        fractionOver = " \\over ";
        curlyBraceStart = " \\{ ";
        curlyBraceEnd = " \\} ";
        functionPattern = "\\operatorname{%1}";
    }
    else if (target == MathTarget)
    {
        fractionOver = " over ";
        curlyBraceStart = " lbrace ";
        curlyBraceEnd = " rbrace ";
        functionPattern = "%1";
    }

    text = m_calculationEdit->toPlainText().trimmed();

    //replace curly braces
    text.replace("{", curlyBraceStart);
    text.replace("}", curlyBraceEnd);

    //append results to the end of line
    textLines = text.split('\n');
    for (int i = 0; i < textLines.size(); i++)
    {
        pos = textLines.at(i).indexOf("->");          //"->" löschen
        if (pos != -1)
            textLines[i] = textLines.at(i).left(pos);
    }
    for (int i = textLines.size()-1; i > -1; i--)
    {
        if (!textLines.at(i).isEmpty() && textLines.at(i).at(0) == '=')
        {
            textLines[i-1].append(textLines.at(i));
            textLines.removeAt(i);
        }
    }
    text = textLines.join("\n");


    //replace functions
    QStringList functions = m_phyxCalculator->functions();
    functions.sort();
    int maxSize = 0;
    for (int i = 0; i < functions.size(); i++)
     {
        if (functions.at(i).size() > maxSize)
            maxSize = functions.at(i).size();
    }
    for (int size = maxSize; size > 0 ; size--)
    {
        for (int i = functions.size()-1; i >= 0; i--)
        {
            QString function = functions.at(i);
            if (function.size() == size)
            {
                if (!(function.contains("sqr",Qt::CaseInsensitive) || function.contains("root", Qt::CaseInsensitive)))
                    text.replace(function, functionPattern.arg(function));
            }
        }
    }

    //Add the _ to Units
    QMapIterator<QString, PhyxVariable*> mapIterator(*m_phyxCalculator->variables());

     //get the size of the biggest item
     maxSize = 0;
     while (mapIterator.hasNext()) {
         mapIterator.next();
         if (mapIterator.key().size() > maxSize)
             maxSize = mapIterator.key().size();
     }
     mapIterator.toFront();

     //replace vars, beginning with the biggest
     for (int j = maxSize; j > 1; j--)
     {
         while (mapIterator.hasNext()) {
              mapIterator.next();
              if (mapIterator.key().size() == j) {
                  QString variableName = mapIterator.key();

                  variableName.insert(1,subscriptStart);            //here the variable names get replaced
                  variableName.append(subscriptEnd);
                  text.replace(mapIterator.key(), variableName);
              }
          }
         mapIterator.toFront();
     }

     //Replace fractions
     textLines = text.split('\n');
     for (int n = 0; n < textLines.size(); n++)
     {
        QString line = textLines.at(n);
        //search for / and replace it with regexp
        regExp.setPattern("[)][^)]*[/][^(]*[(]");
        pos = line.indexOf(regExp);
        while (pos != -1)
        {
            depth = 0;
            for (int i = pos; i >= 0; i--)
            {
                if (line.at(i) == ')')
                {
                    if (depth == 0)
                    {
                        //line[i] = '}';
                        line.replace(i,1,fractionBrace1End);
                        pos+=fractionBrace1End.size()-1;
                    }

                    depth++;
                }
                else if (line.at(i) == '(')
                {
                    if (depth == 1)
                    {
                        line.replace(i,1,fractionBrace1Start);
                        pos+=fractionBrace1Start.size()-1;
                        break;
                    }
                    else
                        depth--;
                }
            }
            depth = 0;
            for (int i = pos+1; i < line.size(); i++)
            {
                if (line.at(i) == '(')
                {
                    if (depth == 0)
                        line.replace(i,1,fractionBrace2Start);

                    depth++;
                }
                else if (line.at(i) == ')')
                {
                    if (depth == 1)
                    {
                        line.replace(i,1,fractionBrace2End);
                        break;
                    }
                    else
                        depth--;
                }
            }

            /*if (target == LatexTarget)
            {
                int secondPos = line.indexOf("/",pos);
                line[secondPos] = ' ';
            }*/
            pos = line.indexOf(regExp, pos+1);
        }

        //complete it with replacing /
        line.replace(QRegExp("[ ]*[/][ ]*"), fractionOver);

        textLines[n] = line;
     }
    text = textLines.join("\n");

    //replace greek letters with the formel edit ones
    for (int k = 0; k < m_unitLoader->symbols()->size(); k++)
    {
        if (target == LatexTarget)
        {
            QString latexString = m_unitLoader->symbols()->at(k).name;
            QChar first = latexString.at(0);
            if (first.isUpper())
                latexString = latexString.toLower();
            latexString[0] = first;
            latexString.prepend("\\");
            latexString.append(" ");
            text.replace(m_unitLoader->symbols()->at(k).symbol, latexString, Qt::CaseSensitive);
        }
        else if (target == MathTarget)
        {
            text.replace(m_unitLoader->symbols()->at(k).symbol, "%" + m_unitLoader->symbols()->at(k).name + " ", Qt::CaseSensitive);
        }
    }

    //replace functions
    if (target == LatexTarget)
    {

        text.replace(QRegExp("[sS][qQ][rR][tT]?"), "\\sqrt");

        regExp = QRegExp("[rR][oO][oO][tT]([\\d\\.]+)");
        int pos = 0;
        while ((pos = regExp.indexIn(text, pos)) != -1) {
         QString replacement = QString("\\sqrt[%1]").arg(regExp.cap(1));
         text.replace(pos,regExp.matchedLength(),replacement);
         pos += replacement.size();

        }
    }

    //replace the #
    if (target == LatexTarget)
    {
        text.replace("#","\\#");
    }

    //Append the formel editor newline to every line
    textLines = text.split('\n');
    for (int i = 0; i < textLines.size(); i++)
    {
        if (target == LatexTarget)
        {
            textLines[i].prepend("$$ ");
            textLines[i].append(" $$");
        }
        else if (target == MathTarget)
        {
            if (i != textLines.size()-1)
            {

                textLines[i].append(" newline");
                textLines[i] = textLines.at(i).trimmed();
            }
        }
    }
    text = textLines.join("\n");

    return text;
}

void LineParser::showVariables()
{
    if (isLoading())
        return;

    const TableRefresh refresh(m_variableTable);

    int row = 0;
    QTableWidgetItem *newItem;
    QStringList     variableNames;

    m_variableTable->clearContents();
    m_variableTable->setRowCount(0);

    QMapIterator<QString, PhyxVariable*> i(*m_phyxCalculator->variables());
     while (i.hasNext()) {
         i.next();
         variableNames.append(i.key());

         if (i.key() == "#") //ignore special variable #
             continue;

         PhyxCalculator::ResultVariable variable;
         variable = m_phyxCalculator->formatVariable(i.value(),
                                                     (PhyxCalculator::OutputMode)m_appSettings->output.unitMode,
                                                     (PhyxCalculator::PrefixMode)m_appSettings->output.prefixMode,
                                                     m_appSettings->output.numbers.decimalPrecision,
                                                     m_appSettings->output.numbers.format,
                                                     m_appSettings->output.imaginaryUnit,
                                                     m_appSettings->output.numbers.useFractions);

         m_variableTable->setRowCount(row+1);
         newItem = new QTableWidgetItem(i.key());   // name
         m_variableTable->setItem(row, 0, newItem);
         newItem = new QTableWidgetItem(variable.value);
         m_variableTable->setItem(row, 1, newItem);
         newItem = new QTableWidgetItem(variable.unit);
         m_variableTable->setItem(row, 2, newItem);

         //QCheckBox *checkBox = new QCheckBox();
         //checkBox->setChecked(true);
         //m_variableTable->setCellWidget(0, 0, checkBox);
         row++;
     }

     if (m_syntaxHighlighter != NULL)
         m_syntaxHighlighter->setVariableHighlightingRules(variableNames);
}

void LineParser::showConstants()
{
    if (isLoading())
        return;

    const TableRefresh refresh(m_constantsTable);

    int row = 0;
    QTableWidgetItem *newItem;
    QStringList     constantNames;

    m_constantsTable->clearContents();
    m_constantsTable->setRowCount(0);


    QMapIterator<QString, PhyxVariable*> i(*m_phyxCalculator->constants());
     while (i.hasNext()) {
         i.next();
         PhyxCalculator::ResultVariable variable;
         variable = m_phyxCalculator->formatVariable(i.value(),
                                                     (PhyxCalculator::OutputMode)m_appSettings->output.unitMode,
                                                     (PhyxCalculator::PrefixMode)m_appSettings->output.prefixMode,
                                                     m_appSettings->output.numbers.decimalPrecision,
                                                     m_appSettings->output.numbers.format,
                                                     m_appSettings->output.imaginaryUnit,
                                                     m_appSettings->output.numbers.useFractions);

         m_constantsTable->setRowCount(row+1);
         newItem = new QTableWidgetItem(i.key());   // name
         m_constantsTable->setItem(row, 0, newItem);
         newItem = new QTableWidgetItem(variable.value);
         m_constantsTable->setItem(row, 1, newItem);
         newItem = new QTableWidgetItem(variable.unit);
         m_constantsTable->setItem(row, 2, newItem);

         row++;

         constantNames.append(i.key());
     }

     if (m_syntaxHighlighter != NULL)
         m_syntaxHighlighter->setConstantHighlightingRules(constantNames);
}

void LineParser::updateUnits()
{
    if (isLoading())
        return;

    const TableRefresh refresh(m_unitsTable);

    int row = 0;
    QTableWidgetItem *newItem;
    QStringList     unitNames;

    m_unitsTable->clearContents();
    m_unitsTable->setRowCount(0);

    QMapIterator<QString, PhyxUnit*> i(m_phyxCalculator->units());
     while (i.hasNext()) {
         i.next();
         unitNames.append(i.key());

        QString scaleFactor = PhyxCalculator::complexToString(PhyxValueDataType(i.value()->scaleFactor(), PHYX_FLOAT_NULL),
                                                              m_appSettings->output.numbers.decimalPrecision,
                                                              m_appSettings->output.numbers.format,
                                                              m_appSettings->output.imaginaryUnit,
                                                              false,
                                                              m_appSettings->output.numbers.useFractions,
                                                              m_phyxCalculator->decimalSeparator());
         QString offset = PhyxCalculator::complexToString(PhyxValueDataType(i.value()->offset(), PHYX_FLOAT_NULL),
                                                          m_appSettings->output.numbers.decimalPrecision,
                                                          m_appSettings->output.numbers.format,
                                                          m_appSettings->output.imaginaryUnit,
                                                          false,
                                                          m_appSettings->output.numbers.useFractions,
                                                          m_phyxCalculator->decimalSeparator());

         m_unitsTable->setRowCount(row+1);
         newItem = new QTableWidgetItem(i.value()->preferedPrefix() + i.key());   // name
         newItem->setToolTip(i.value()->name());
         m_unitsTable->setItem(row, 0, newItem);
         newItem = new QTableWidgetItem(i.value()->dimensionString()); //dimension
         m_unitsTable->setItem(row, 1, newItem);
         newItem = new QTableWidgetItem(scaleFactor); //scale factor
         m_unitsTable->setItem(row, 2, newItem);
         newItem = new QTableWidgetItem(offset); //offset
         m_unitsTable->setItem(row, 3, newItem);
         newItem = new QTableWidgetItem(i.value()->unitGroup()); //unit system
         m_unitsTable->setItem(row, 4, newItem);

         row++;
     }

     if (m_syntaxHighlighter != NULL)
         m_syntaxHighlighter->setUnitHighlightingRules(unitNames);
}

void LineParser::updatePrefixes()
{
    if (isLoading())
        return;

    const TableRefresh refresh(m_prefixesTable);

    int row = 0;
    QTableWidgetItem *newItem;
    //QStringList     unitNames;

    m_prefixesTable->clearContents();
    m_prefixesTable->setRowCount(0);

    QList<PhyxUnitSystem::PhyxPrefix> prefixList = m_phyxCalculator->prefixes();
    for (int i = 0; i < prefixList.size(); i++)
    {
         //unitNames.append(i.key());

        QString value = PhyxCalculator::complexToString(PhyxValueDataType(prefixList.at(i).value, PHYX_FLOAT_NULL),
                                                              m_appSettings->output.numbers.decimalPrecision,
                                                              m_appSettings->output.numbers.format,
                                                              m_appSettings->output.imaginaryUnit,
                                                              false, false,
                                                              m_phyxCalculator->decimalSeparator());

         m_prefixesTable->setRowCount(row+1);
         newItem = new QTableWidgetItem(prefixList.at(i).symbol);   // symbol
         m_prefixesTable->setItem(row, 0, newItem);
         newItem = new QTableWidgetItem(value); //value
         m_prefixesTable->setItem(row, 1, newItem);
         newItem = new QTableWidgetItem(prefixList.at(i).unitGroup); //unit system
         m_prefixesTable->setItem(row, 2, newItem);

         row++;
     }

     //if (m_syntaxHighlighter != NULL)
     //    m_syntaxHighlighter->setUnitHighlightingRules(unitNames);
}

void LineParser::updateFunctions()
{
    if (isLoading() || m_syntaxHighlighter == NULL)
        return;

    QStringList functionList = m_phyxCalculator->functions();
    m_syntaxHighlighter->setFunctionHighlightinhRules(functionList);

    //remove duplicates
    for (int i = 0; i < functionList.size(); i++)
    {
        if (functionList.at(i).at(0).isLower())
        {
        QString name = functionList.at(i);
        name[0] = name.at(0).toUpper();
        functionList.removeAll(name);
        name = name.toUpper();
        functionList.removeAll(name);
        }

        functionList[i] = tr("%1 function;%1;%1").arg(functionList.at(i));
    }
    functionList.sort();
    listWidgetUpdate(m_functionsList, functionList);
}

void LineParser::updateDatasets()
{
    m_plotWindow->setDatasets(m_phyxCalculator->datasets());
}

void LineParser::showPlotWindow()
{
    if (m_appSettings->plot.autoShowPlotWindow)
        m_plotWindow->show();
}

void LineParser::clearAllVariables()
{
    m_phyxCalculator->clearVariables();
}

void LineParser::outputResult()
{
    PhyxCalculator::ResultVariable result = m_phyxCalculator->formatVariable(m_phyxCalculator->result(),
                                                                             (PhyxCalculator::OutputMode)m_appSettings->output.unitMode,
                                                                             (PhyxCalculator::PrefixMode)m_appSettings->output.prefixMode,
                                                                             m_appSettings->output.numbers.decimalPrecision,
                                                                             m_appSettings->output.numbers.format,
                                                                             m_appSettings->output.imaginaryUnit,
                                                                             m_appSettings->output.numbers.useFractions);
    QString output;
    output.append("=");
    output.append(result.value);
    output.append(result.unit);
    insertOutput(output);
}

void LineParser::outputError()
{
    insertOutput("=> " + m_phyxCalculator->errorString().toHtmlEscaped(), true);
}

void LineParser::outputText(QString text)
{
    text.prepend("=");
    insertOutput(text);
}

void LineParser::outputConverted(QString text)
{
    PhyxCalculator::ResultVariable result = m_phyxCalculator->formatVariable(m_phyxCalculator->result(),
                                                                             (PhyxCalculator::OutputMode)m_appSettings->output.unitMode,
                                                                             (PhyxCalculator::PrefixMode)m_appSettings->output.prefixMode,
                                                                             m_appSettings->output.numbers.decimalPrecision,
                                                                             m_appSettings->output.numbers.format,
                                                                             m_appSettings->output.imaginaryUnit,
                                                                             m_appSettings->output.numbers.useFractions);
    QString output;
    output.append("=");
    output.append(result.value);
    output.append(text);
    insertOutput(output);
}
