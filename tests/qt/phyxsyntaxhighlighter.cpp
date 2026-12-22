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

#include "phyxsyntaxhighlighter.h"
#include "editortheme.h"

PhyxSyntaxHighlighter::PhyxSyntaxHighlighter(QTextDocument *parent) :
    QSyntaxHighlighter(parent)
{
    commentStartExpression = QRegExp("/\\*");
    commentEndExpression = QRegExp("\\*/");
}

void PhyxSyntaxHighlighter::setVariableHighlightingRules(QStringList variableList)
{
    variableHighlightingRules.clear();
    foreach (QString variableName, variableList)
    {
        QString pattern = QString("%1").arg(variableName);
        HighlightingRule rule;
        rule.pattern = QRegExp(pattern);
        rule.format = variablesFormat;
        variableHighlightingRules.append(rule);
    }
    rehighlight();
}

void PhyxSyntaxHighlighter::setConstantHighlightingRules(QStringList variableList)
{
    constantHighlightingRules.clear();
    foreach (QString variableName, variableList)
    {
        QString pattern = QString("%1_").arg(variableName);
        HighlightingRule rule;
        rule.pattern = QRegExp(pattern);
        rule.format = constantsFormat;
        constantHighlightingRules.append(rule);
    }
    rehighlight();
}

void PhyxSyntaxHighlighter::setUnitHighlightingRules(QStringList unitList)
{
    unitHighlightingRules.clear();
    foreach (QString variableName, unitList)
    {
        variableName.replace("$","\\$");
        QString pattern = QString("%1").arg(variableName);
        HighlightingRule rule;
        rule.pattern = QRegExp(pattern);
        rule.format = unitFormat;
        unitHighlightingRules.append(rule);
    }
    rehighlight();
}

void PhyxSyntaxHighlighter::setFunctionHighlightinhRules(QStringList functionList)
{
    functionHighlightingRules.clear();
    foreach (QString variableName, functionList)
    {
        QString pattern = QString("%1").arg(variableName);
        HighlightingRule rule;
        rule.pattern = QRegExp(pattern);
        rule.format = functionFormat;
        functionHighlightingRules.append(rule);
    }
    rehighlight();
}

void PhyxSyntaxHighlighter::addError(int line, int pos, int length)
{
    Error error;
    error.line = line;
    error.pos = pos;
    error.length = length;

    errorList.append(error);
}

void PhyxSyntaxHighlighter::removeError(int line, int pos)
{
    for (int i = 0; i < errorList.size(); i++)
    {
        if ((errorList.at(i).line == line) && (errorList.at(i).pos == pos))
            errorList.removeAt(i);
    }
}

void PhyxSyntaxHighlighter::highlightRules(const QString &text, const QVector<HighlightingRule> &highlightingRules)
{
    foreach (const HighlightingRule &rule, highlightingRules) {
        QRegExp expression(rule.pattern);
        int index = expression.indexIn(text);
        while (index >= 0) {
            int length = expression.matchedLength();
            setFormat(index, length, rule.format);
            index = expression.indexIn(text, index + length);
        }
    }
}

void PhyxSyntaxHighlighter::highlightBlock(const QString &text)
{
    if (!m_appSettings)
        return;
    if (m_classicMode) {
        setCurrentBlockState(0);
        setFormat(0, text.size(), text.trimmed().startsWith('=') ? numberFormat : textFormat);
        if (currentBlock().blockFormat().boolProperty(EditorTheme::ErrorOutputProperty) || text.trimmed().startsWith("=>"))
            setFormat(0, text.size(), errorFormat);
        return;
    }
    if (!m_appSettings->textEditor.useSyntaxHighlighter) {
        setCurrentBlockState(0);
        if (currentBlock().blockFormat().boolProperty(EditorTheme::ErrorOutputProperty) || text.trimmed().startsWith("=>"))
            setFormat(0, text.size(), errorFormat);
        return;
    }
    //sort with priority
    highlightRules(text, highlightingRulesPriority1);
    highlightRules(text, unitHighlightingRules);
    highlightRules(text, constantHighlightingRules);
    highlightRules(text, variableHighlightingRules);
    highlightRules(text, functionHighlightingRules);
    highlightRules(text, highlightingRulesPriority2);

    setCurrentBlockState(0);

    int startIndex = 0;
    if (previousBlockState() != 1)
        startIndex = commentStartExpression.indexIn(text);

    while (startIndex >= 0) {
        int endIndex = commentEndExpression.indexIn(text, startIndex);
        int commentLength;
        if (endIndex == -1) {
            setCurrentBlockState(1);
            commentLength = text.length() - startIndex;
        } else {
            commentLength = endIndex - startIndex
                            + commentEndExpression.matchedLength();
        }
        setFormat(startIndex, commentLength, commentFormat);
        startIndex = commentStartExpression.indexIn(text, startIndex + commentLength);
    }

    //underline error
    foreach (Error error, errorList)
    {
        if (currentBlock().firstLineNumber() == error.line)
            setFormat(error.pos, error.length, errorFormat);
    }
    if (currentBlock().blockFormat().boolProperty(EditorTheme::ErrorOutputProperty) || text.trimmed().startsWith("=>"))
        setFormat(0, text.size(), errorFormat);
}

void PhyxSyntaxHighlighter::updateFormats()
{
    if (!m_appSettings)
        return;
    QTextCharFormat *formats[] = {&textFormat, &selectionFormat, &numberFormat,
        &stringFormat, &commentFormat, &keywordFormat, &functionFormat,
        &variablesFormat, &constantsFormat, &unitFormat, &errorFormat};
    for (int i = 0; i < 11; ++i) {
        const auto item = EditorTheme::resolve(
            m_classicMode ? EditorTheme::defaultItem(i)
                          : EditorTheme::storedItem(m_appSettings->textEditor.colorScheme, i), i, m_editorPalette);
        *formats[i] = QTextCharFormat();
        formats[i]->setForeground(item.foregroundColor);
        if (item.backgroundColor.isValid() && item.backgroundColor.alpha() > 0)
            formats[i]->setBackground(item.backgroundColor);
        formats[i]->setFontItalic(item.italic);
        formats[i]->setFontWeight(item.bold ? QFont::Bold : QFont::Normal);
    }

    HighlightingRule rule;
    highlightingRulesPriority1.clear();
    highlightingRulesPriority2.clear();

    //tooltips for help
    variablesFormat.setToolTip("variable");
    constantsFormat.setToolTip("constant");
    functionFormat.setToolTip("function");
    unitFormat.setToolTip("unit");
    commentFormat.setToolTip("comment");

    //text
    rule.pattern = QRegExp("[\\S]+");
    rule.format = textFormat;
    highlightingRulesPriority1.append(rule);

    //keywords
    QStringList keywordPatterns;
    keywordPatterns << "\\bif\\b" << "\\bthen\\b" << "\\belse\\b";
    foreach (const QString &pattern, keywordPatterns) {
        rule.pattern = QRegExp(pattern);
        rule.format = keywordFormat;
        highlightingRulesPriority2.append(rule);
    }

    //functions
    //rule.pattern = QRegExp("\\b[A-Za-z0-9_]+(?=\\()");
    //rule.format = functionFormat;
    //highlightingRulesPriority2.append(rule);

    //errorFormat.setUnderlineStyle(QTextCharFormat::SpellCheckUnderline);

    //numbers
    rule.format = numberFormat;
    rule.pattern = QRegExp("(\\b(([0-9]+([.,][0-9]+)?)|([.,][0-9]+))([eE][+-]?[0-9]+)?[ij]?)|(\\b[0][x][0-9A-Fa-f]+\\b)|(\\b[0][o][0-7]+\\b)|(\\b[0][b][0-1]+\\b)");
    //highlightingRulesPriority1.append(rule);
    //rule.pattern = QRegExp("\\b[0][x][0-9A-Fa-f]+\\b");
    //highlightingRulesPriority1.append(rule);
    //rule.pattern = QRegExp("\\b[0][b][0-1]+\\b");
    highlightingRulesPriority2.append(rule);

    //single line comments
    rule.pattern = QRegExp("//[^\n]*");
    rule.format = commentFormat;
    highlightingRulesPriority2.append(rule);

    //strings
    rule.pattern = QRegExp("\".*\"");
    rule.format = stringFormat;
    highlightingRulesPriority2.append(rule);

    for (auto &entry : variableHighlightingRules) entry.format = variablesFormat;
    for (auto &entry : constantHighlightingRules) entry.format = constantsFormat;
    for (auto &entry : unitHighlightingRules) entry.format = unitFormat;
    for (auto &entry : functionHighlightingRules) entry.format = functionFormat;
    rehighlight();
}
