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

#include "phyxcalculator.h"
#include <limits>
#include <type_traits>
#include <locale>
#include <memory>
#include <QRandomGenerator>
#include <QRegularExpression>

PhyxCalculator::PhyxCalculator(QObject *parent) :
    QObject(parent)
{
    initialize();
}

void PhyxCalculator::initialize()
{
    //initialize variables
    m_expression = "";
    expressionIsParsable = false;
    valueBuffer = PHYX_FLOAT_ONE;
    prefixBuffer = "";
    unitBuffer = "";
    flagBuffer = 0;
    stackLevel = 0;
    listModeActive = false;
    noGuiUpdate = false;
    m_error = false;
    m_errorNumber = 0;
    m_errorStartPosition = 0;
    m_resultValue = 0;
    m_resultUnit = "";
    m_result = NULL;

    //append 3 empty pointers, currently max 3 variables can be loaded
    variableList.append(NULL);
    variableList.append(NULL);
    variableList.append(NULL);

    // create earley parser
    earleyParser = new QEarleyParser(this);

    //map functions
    functionMap.insert("valueCheckComplex",     &PhyxCalculator::valueCheckComplex);
    functionMap.insert("valueCheckComplex2",    &PhyxCalculator::valueCheckComplex2);
    functionMap.insert("valueCheckComplex3",    &PhyxCalculator::valueCheckComplex3);
    functionMap.insert("valueCheckComplex2th",  &PhyxCalculator::valueCheckComplex2th);
    functionMap.insert("valueCheckComplex3th",  &PhyxCalculator::valueCheckComplex3th);
    functionMap.insert("valueCheckPositive",    &PhyxCalculator::valueCheckPositive);
    functionMap.insert("valueCheckInteger",     &PhyxCalculator::valueCheckInteger);
    functionMap.insert("valueCheckInteger2",    &PhyxCalculator::valueCheckInteger2);
    functionMap.insert("valueCheckInteger2th",  &PhyxCalculator::valueCheckInteger2th);
    functionMap.insert("valueCheckInteger3th",  &PhyxCalculator::valueCheckInteger3th);
    functionMap.insert("valuePush1",    &PhyxCalculator::valuePush1);
    functionMap.insert("valuePush2",    &PhyxCalculator::valuePush2);
    functionMap.insert("valuePush3",    &PhyxCalculator::valuePush3);
    functionMap.insert("valueCopy",     &PhyxCalculator::valueCopy);
    functionMap.insert("valueAdd",      &PhyxCalculator::valueAdd);
    functionMap.insert("valueSub",      &PhyxCalculator::valueSub);
    functionMap.insert("valueMul",      &PhyxCalculator::valueMul);
    functionMap.insert("valueDiv",      &PhyxCalculator::valueDiv);
    functionMap.insert("valueMod",      &PhyxCalculator::valueMod);
    functionMap.insert("valueNeg",      &PhyxCalculator::valueNeg);
    functionMap.insert("valueNoPow",    &PhyxCalculator::valueNoPow);
    functionMap.insert("valueWholeExpression", &PhyxCalculator::valueWholeExpression);
    functionMap.insert("normalizeQuantity", &PhyxCalculator::normalizeQuantity);
    functionMap.insert("valuePow",      &PhyxCalculator::valuePow);
    functionMap.insert("valueSin",      &PhyxCalculator::valueSin);
    functionMap.insert("valueArcsin",   &PhyxCalculator::valueArcsin);
    functionMap.insert("valueCos",      &PhyxCalculator::valueCos);
    functionMap.insert("valueArccos",   &PhyxCalculator::valueArccos);
    functionMap.insert("valueTan",      &PhyxCalculator::valueTan);
    functionMap.insert("valueArctan",   &PhyxCalculator::valueArctan);
    functionMap.insert("valueCot",      &PhyxCalculator::valueCot);
    functionMap.insert("valueArccot",   &PhyxCalculator::valueArccot);
    functionMap.insert("valueSec",      &PhyxCalculator::valueSec);
    functionMap.insert("valueArcsec",   &PhyxCalculator::valueArcsec);
    functionMap.insert("valueCsc",      &PhyxCalculator::valueCsc);
    functionMap.insert("valueArccsc",   &PhyxCalculator::valueArccsc);
    functionMap.insert("valueSinh",     &PhyxCalculator::valueSinh);
    functionMap.insert("valueArcsinh",  &PhyxCalculator::valueArcsinh);
    functionMap.insert("valueCosh",     &PhyxCalculator::valueCosh);
    functionMap.insert("valueArccosh",  &PhyxCalculator::valueArccosh);
    functionMap.insert("valueTanh",     &PhyxCalculator::valueTanh);
    functionMap.insert("valueArctanh",  &PhyxCalculator::valueArctanh);
    functionMap.insert("valueCoth",      &PhyxCalculator::valueCoth);
    functionMap.insert("valueArccoth",   &PhyxCalculator::valueArccoth);
    functionMap.insert("valueSech",      &PhyxCalculator::valueSech);
    functionMap.insert("valueArcsech",   &PhyxCalculator::valueArcsech);
    functionMap.insert("valueCsch",      &PhyxCalculator::valueCsch);
    functionMap.insert("valueArccsch",   &PhyxCalculator::valueArccsch);
    functionMap.insert("valueExp",      &PhyxCalculator::valueExp);
    functionMap.insert("valueLn",       &PhyxCalculator::valueLn);
    functionMap.insert("valueLog10",    &PhyxCalculator::valueLog10);
    functionMap.insert("valueLog2",     &PhyxCalculator::valueLog2);
    functionMap.insert("valueLogn",     &PhyxCalculator::valueLogn);
    functionMap.insert("valueRoot",     &PhyxCalculator::valueRoot);
    functionMap.insert("valueSqrt",     &PhyxCalculator::valueSqrt);
    functionMap.insert("valueAbs",      &PhyxCalculator::valueAbs);
    functionMap.insert("valueMax",      &PhyxCalculator::valueMax);
    functionMap.insert("valueMin",      &PhyxCalculator::valueMin);
    functionMap.insert("valueAvg",      &PhyxCalculator::valueAvg);
    functionMap.insert("valuePi",       &PhyxCalculator::valuePi);
    functionMap.insert("valueE",        &PhyxCalculator::valueE);
    functionMap.insert("valueInt",      &PhyxCalculator::valueInt);
    functionMap.insert("valueTrunc",    &PhyxCalculator::valueTrunc);
    functionMap.insert("valueFloor",    &PhyxCalculator::valueFloor);
    functionMap.insert("valueRound",    &PhyxCalculator::valueRound);
    functionMap.insert("valueCeil",     &PhyxCalculator::valueCeil);
    functionMap.insert("valueSign",     &PhyxCalculator::valueSign);
    functionMap.insert("valueHeaviside",&PhyxCalculator::valueHeaviside);
    functionMap.insert("valueRand",     &PhyxCalculator::valueRand);
    functionMap.insert("valueRandint",  &PhyxCalculator::valueRandint);
    functionMap.insert("valueRandg",    &PhyxCalculator::valueRandg);
    functionMap.insert("valueFaculty",  &PhyxCalculator::valueFaculty);
    functionMap.insert("valueBcd",      &PhyxCalculator::valueBcd);
    functionMap.insert("valueToBcd",    &PhyxCalculator::valueToBcd);
    functionMap.insert("valueAns",      &PhyxCalculator::valueAns);
    functionMap.insert("valueGcd",      &PhyxCalculator::valueGcd);
    functionMap.insert("valueLcm",      &PhyxCalculator::valueLcm);

    functionMap.insert("complexReal",   &PhyxCalculator::complexReal);
    functionMap.insert("complexImag",   &PhyxCalculator::complexImag);
    functionMap.insert("complexArg",    &PhyxCalculator::complexArg);
    functionMap.insert("complexNorm",   &PhyxCalculator::complexNorm);
    functionMap.insert("complexConj",   &PhyxCalculator::complexConj);
    functionMap.insert("complexPolar",  &PhyxCalculator::complexPolar);

    functionMap.insert("logicAnd",      &PhyxCalculator::logicAnd);
    functionMap.insert("logicOr",       &PhyxCalculator::logicOr);
    functionMap.insert("logicNand",     &PhyxCalculator::logicNand);
    functionMap.insert("logicNor",      &PhyxCalculator::logicNor);
    functionMap.insert("logicXand",     &PhyxCalculator::logicXand);
    functionMap.insert("logicXor",      &PhyxCalculator::logicXor);
    functionMap.insert("logicNot",      &PhyxCalculator::logicNot);
    functionMap.insert("logicEqual",    &PhyxCalculator::logicEqual);
    functionMap.insert("logicNotEqual", &PhyxCalculator::logicNotEqual);
    functionMap.insert("logicGreater",  &PhyxCalculator::logicGreater);
    functionMap.insert("logicGreaterOrEqual",      &PhyxCalculator::logicGreaterOrEqual);
    functionMap.insert("logicSmaller",  &PhyxCalculator::logicSmaller);
    functionMap.insert("logicSmallerOrEqual",      &PhyxCalculator::logicSmallerOrEqual);

    functionMap.insert("bitAnd",        &PhyxCalculator::bitAnd);
    functionMap.insert("bitOr",         &PhyxCalculator::bitOr);
    functionMap.insert("bitXor",        &PhyxCalculator::bitXor);
    functionMap.insert("bitInv",        &PhyxCalculator::bitInv);
    functionMap.insert("bitShiftLeft",      &PhyxCalculator::bitShiftLeft);
    functionMap.insert("bitShiftRight",     &PhyxCalculator::bitShiftRight);

    functionMap.insert("conditionIfElse",   &PhyxCalculator::conditionIfElse);

    functionMap.insert("unitCheckDimensionless",    &PhyxCalculator::unitCheckDimensionless);
    functionMap.insert("unitCheckDimensionless2",   &PhyxCalculator::unitCheckDimensionless2);
    functionMap.insert("unitCheckDimensionless2th", &PhyxCalculator::unitCheckDimensionless2th);
    functionMap.insert("unitCheckDimensionless3th", &PhyxCalculator::unitCheckDimensionless3th);
    functionMap.insert("unitCheckConvertible",      &PhyxCalculator::unitCheckConvertible);
    functionMap.insert("unitConvert",   &PhyxCalculator::unitConvert);
    functionMap.insert("conversionExpressionTarget", &PhyxCalculator::conversionExpressionTarget);
    functionMap.insert("conversionUnitTarget", &PhyxCalculator::conversionUnitTarget);
    functionMap.insert("outputBaseUnits", &PhyxCalculator::outputBaseUnits);
    functionMap.insert("attachUnit", &PhyxCalculator::attachUnit);
    functionMap.insert("reciprocalUnit", &PhyxCalculator::reciprocalUnit);
    functionMap.insert("pushDummyPrefix", &PhyxCalculator::pushDummyPrefix);
    functionMap.insert("unitMul",       &PhyxCalculator::unitMul);
    functionMap.insert("unitDiv",       &PhyxCalculator::unitDiv);
    functionMap.insert("unitPow",       &PhyxCalculator::unitPow);
    functionMap.insert("unitSqrt",      &PhyxCalculator::unitSqrt);
    functionMap.insert("unitRoot",      &PhyxCalculator::unitRoot);
    functionMap.insert("unitClear",     &PhyxCalculator::unitClear);
    functionMap.insert("unitToBaseValue", &PhyxCalculator::unitToBaseValue);
    functionMap.insert("unitAdd",       &PhyxCalculator::unitAdd);
    // Symbol removal is shared by variables and units.

    functionMap.insert("listAddStart",  &PhyxCalculator::listAddStart);
    functionMap.insert("listSubStart",  &PhyxCalculator::listSubStart);
    functionMap.insert("listMulStart",  &PhyxCalculator::listMulStart);
    functionMap.insert("listDivStart",  &PhyxCalculator::listDivStart);
    functionMap.insert("listModStart",  &PhyxCalculator::listModStart);
    functionMap.insert("listPowStart",  &PhyxCalculator::listPowStart);
    functionMap.insert("listBAndStart", &PhyxCalculator::listBAndStart);
    functionMap.insert("listBOrStart",  &PhyxCalculator::listBOrStart);
    functionMap.insert("listBXorStart", &PhyxCalculator::listBXorStart);
    functionMap.insert("listXandStart", &PhyxCalculator::listXandStart);
    functionMap.insert("listAndStart",  &PhyxCalculator::listAndStart);
    functionMap.insert("listNandStart", &PhyxCalculator::listNandStart);
    functionMap.insert("listXorStart",  &PhyxCalculator::listXorStart);
    functionMap.insert("listOrStart",   &PhyxCalculator::listOrStart);
    functionMap.insert("listNorStart",  &PhyxCalculator::listNorStart);
    functionMap.insert("listValueSave", &PhyxCalculator::listValueSave);
    functionMap.insert("listValueLoad", &PhyxCalculator::listValueLoad);
    functionMap.insert("listValueSwap", &PhyxCalculator::listValueSwap);
    functionMap.insert("listEnd",       &PhyxCalculator::listEnd);

    functionMap.insert("variableAdd",   &PhyxCalculator::variableAdd);
    functionMap.insert("variableRemove",&PhyxCalculator::variableRemove);
    functionMap.insert("variableLoad",  &PhyxCalculator::variableLoad);
    functionMap.insert("variablePreDec",&PhyxCalculator::variablePreDec);
    functionMap.insert("variablePreInc",&PhyxCalculator::variablePreInc);
    functionMap.insert("variablePostDec",&PhyxCalculator::variablePostDec);
    functionMap.insert("variablePostInc",&PhyxCalculator::variablePostInc);
    functionMap.insert("constantAdd",   &PhyxCalculator::constantAdd);
    functionMap.insert("constantRemove",&PhyxCalculator::constantRemove);
    functionMap.insert("constantLoad",  &PhyxCalculator::constantLoad);

    functionMap.insert("functionAdd",   &PhyxCalculator::functionAdd);
    functionMap.insert("functionRemove",&PhyxCalculator::functionRemove);
    functionMap.insert("functionRun",   &PhyxCalculator::functionRun);

    functionMap.insert("bufferUnit",            &PhyxCalculator::bufferUnit);
    functionMap.insert("bufferValue",           &PhyxCalculator::bufferValue);
    functionMap.insert("bufferHex",             &PhyxCalculator::bufferHex);
    functionMap.insert("bufferOct",             &PhyxCalculator::bufferOct);
    functionMap.insert("bufferBin",             &PhyxCalculator::bufferBin);
    functionMap.insert("bufferRadix",           &PhyxCalculator::bufferRadix);
    functionMap.insert("outputRadix",           &PhyxCalculator::outputRadix);
    functionMap.insert("bufferHexString",       &PhyxCalculator::bufferHexString);
    functionMap.insert("bufferOctString",       &PhyxCalculator::bufferOctString);
    functionMap.insert("bufferBinString",       &PhyxCalculator::bufferBinString);
    functionMap.insert("bufferPrefix",          &PhyxCalculator::bufferPrefix);
    functionMap.insert("bufferDefinitionPrefix", &PhyxCalculator::bufferDefinitionPrefix);
    functionMap.insert("bufferString",          &PhyxCalculator::bufferString);
    functionMap.insert("bufferExpression",      &PhyxCalculator::bufferExpression);
    functionMap.insert("bufferUnitGroup",       &PhyxCalculator::bufferUnitGroup);
    functionMap.insert("pushVariable",          &PhyxCalculator::pushVariable);
    functionMap.insert("pushFunctionParameter", &PhyxCalculator::pushFunctionParameter);

    functionMap.insert("setInputOnlyFlag",      &PhyxCalculator::setInputOnlyFlag);

    functionMap.insert("outputVariable",        &PhyxCalculator::outputVariable);
    functionMap.insert("outputString",          &PhyxCalculator::outputString);
    functionMap.insert("outputConvertedUnit",   &PhyxCalculator::outputConvertedUnit);
    functionMap.insert("unitGroupAdd",          &PhyxCalculator::unitGroupAdd);
    functionMap.insert("unitGroupRemove",       &PhyxCalculator::unitGroupRemove);
    functionMap.insert("prefixAdd",             &PhyxCalculator::prefixAdd);
    functionMap.insert("prefixRemove",          &PhyxCalculator::prefixRemove);

    functionMap.insert("lowLevelAdd",                   &PhyxCalculator::lowLevelAdd);
    functionMap.insert("lowLevelRun",                   &PhyxCalculator::lowLevelRun);
    functionMap.insert("lowLevelAssignment",            &PhyxCalculator::lowLevelAssignment);
    functionMap.insert("lowLevelAssignmentRemove",      &PhyxCalculator::lowLevelAssignmentRemove);
    functionMap.insert("lowLevelCombinedAssignmentAdd", &PhyxCalculator::lowLevelCombinedAssignmentAdd);
    functionMap.insert("lowLevelCombinedAssignmentSub", &PhyxCalculator::lowLevelCombinedAssignmentSub);
    functionMap.insert("lowLevelCombinedAssignmentMul", &PhyxCalculator::lowLevelCombinedAssignmentMul);
    functionMap.insert("lowLevelCombinedAssignmentDiv", &PhyxCalculator::lowLevelCombinedAssignmentDiv);
    functionMap.insert("lowLevelCombinedAssignmentMod", &PhyxCalculator::lowLevelCombinedAssignmentMod);
    functionMap.insert("lowLevelCombinedAssignmentAnd", &PhyxCalculator::lowLevelCombinedAssignmentAnd);
    functionMap.insert("lowLevelCombinedAssignmentOr",  &PhyxCalculator::lowLevelCombinedAssignmentOr);
    functionMap.insert("lowLevelCombinedAssignmentXor", &PhyxCalculator::lowLevelCombinedAssignmentXor);
    functionMap.insert("lowLevelCombinedAssignmentShiftLeft",  &PhyxCalculator::lowLevelCombinedAssignmentShiftLeft);
    functionMap.insert("lowLevelCombinedAssignmentShiftRight", &PhyxCalculator::lowLevelCombinedAssignmentShiftRight);
    functionMap.insert("lowLevelOutput",                &PhyxCalculator::lowLevelOutput);

    functionMap.insert("datasetCreate",         &PhyxCalculator::datasetCreate);
    functionMap.insert("datasetCreateStep",     &PhyxCalculator::datasetCreateStep);
    functionMap.insert("datasetLogCreate",      &PhyxCalculator::datasetLogCreate);
    functionMap.insert("datasetLogCreateStep",  &PhyxCalculator::datasetLogCreateStep);

    loadGrammar(":/settings/grammar");
    earleyParser->setStartSymbol("S");

    standardFunctionList.append("sin");
    standardFunctionList.append("arcsin");
    standardFunctionList.append("asin");
    standardFunctionList.append("cos");
    standardFunctionList.append("arccos");
    standardFunctionList.append("acos");
    standardFunctionList.append("tan");
    standardFunctionList.append("arctan");
    standardFunctionList.append("atan");
    standardFunctionList.append("cot");
    standardFunctionList.append("arccot");
    standardFunctionList.append("acot");
    standardFunctionList.append("sec");
    standardFunctionList.append("arcsec");
    standardFunctionList.append("asec");
    standardFunctionList.append("csc");
    standardFunctionList.append("arccsc");
    standardFunctionList.append("acsc");
    standardFunctionList.append("sinh");
    standardFunctionList.append("arcsinh");
    standardFunctionList.append("asinh");
    standardFunctionList.append("cosh");
    standardFunctionList.append("arccosh");
    standardFunctionList.append("acosh");
    standardFunctionList.append("tanh");
    standardFunctionList.append("arctanh");
    standardFunctionList.append("atanh");
    standardFunctionList.append("coth");
    standardFunctionList.append("arccoth");
    standardFunctionList.append("acoth");
    standardFunctionList.append("sech");
    standardFunctionList.append("arcsech");
    standardFunctionList.append("asech");
    standardFunctionList.append("csch");
    standardFunctionList.append("arccsch");
    standardFunctionList.append("acsch");
    standardFunctionList.append("exp");
    standardFunctionList.append("ln");
    standardFunctionList.append("log");
    standardFunctionList.append("root");
    standardFunctionList.append("sqrt");
    standardFunctionList.append("sqr");
    standardFunctionList.append("abs");
    standardFunctionList.append("max");
    standardFunctionList.append("min");
    standardFunctionList.append("avg");
    standardFunctionList.append("int");
    standardFunctionList.append("trunc");
    standardFunctionList.append("floor");
    standardFunctionList.append("round");
    standardFunctionList.append("ceil");
    standardFunctionList.append("sign");
    standardFunctionList.append("heaviside");
    standardFunctionList.append("rand");
    standardFunctionList.append("rnd");
    standardFunctionList.append("randi");
    standardFunctionList.append("rndi");
    standardFunctionList.append("randg");
    standardFunctionList.append("rndg");
    standardFunctionList.append("re");
    standardFunctionList.append("im");
    standardFunctionList.append("arg");
    standardFunctionList.append("norm");
    standardFunctionList.append("conj");
    standardFunctionList.append("polar");
    standardFunctionList.append("bcd");
    standardFunctionList.append("tobcd");
    standardFunctionList.append("ans");
    standardFunctionList.append("gcd");
    standardFunctionList.append("lcm");

    standardFunctionList.append("data");
    standardFunctionList.append("datalog");

    for (int i = standardFunctionList.size()-1; i >= 0 ; i--)
    {
        QString name = standardFunctionList.at(i);
        name[0] = name.at(0).toUpper();
        standardFunctionList.append(name);
        name = name.toUpper();
        standardFunctionList.append(name);
    }

    //initialize unit system
    unitSystem = new PhyxUnitSystem(this);
    connect(unitSystem, SIGNAL(unitAdded(QString)),
            this, SLOT(addUnitRule(QString)));
    connect(unitSystem, SIGNAL(unitRemoved(QString)),
            this, SLOT(removeUnitRule(QString)));
    connect(unitSystem, SIGNAL(prefixAdded(QString)),
            this, SLOT(addPrefixRule(QString)));
    connect(unitSystem, SIGNAL(prefixRemoved(QString)),
            this, SLOT(removePrefixRule(QString)));
    connect(unitSystem, SIGNAL(unitGroupAdded(QString)),
            this, SLOT(addUnitGroupRule(QString)));
    connect(unitSystem, SIGNAL(unitGroupRemoved(QString)),
            this, SLOT(removeUnitGroupRule(QString)));

    //initialize variable manager
    variableManager = new PhyxVariableManager(this);
    connect(variableManager, SIGNAL(variableAdded(QString)),
            this, SLOT(addVariableRule(QString)));
    connect(variableManager, SIGNAL(variableRemoved(QString)),
            this, SLOT(removeVariableRule(QString)));
    connect(variableManager, SIGNAL(constantAdded(QString)),
            this, SLOT(addConstantRule(QString)));
    connect(variableManager, SIGNAL(constantRemoved(QString)),
            this, SLOT(removeConstantRule(QString)));
    connect(variableManager, SIGNAL(functionAdded(QString,int)),
            this, SLOT(addFunctionRule(QString,int)));
    connect(variableManager, SIGNAL(functionRemoved(QString,int)),
            this, SLOT(removeFunctionRule(QString,int)));

    //initialize special variable #
    PhyxVariable *variable = new PhyxVariable(this);
    variable->setValue(PhyxValueDataType(PHYX_FLOAT_NULL,PHYX_FLOAT_NULL));
    variableManager->addVariable("#", variable);
}

void PhyxCalculator::loadGrammar(QString fileName)
{
    QFile file(fileName);

    if (file.open(QIODevice::ReadOnly | QIODevice::Text))
    {
        QStringList lines = QString::fromUtf8(file.readAll()).split('\n');
        foreach (QString line, lines)
        {
            if (line.trimmed().isEmpty() || (line.trimmed().at(0) == '#'))
                continue;

            if (line.contains("//"))
                line.truncate(line.indexOf("//"));

            QStringList ruleData = line.split(';');
            QString rule;
            QString functions;

            for (int i = ruleData.size()-2; i >= 0; i--)    // handle termination of ;
            {
                if (ruleData.at(i).at(ruleData.at(i).size()-1) == '\\')
                {
                    if (ruleData.size() > (i+1))
                    {
                        ruleData[i].chop(1);
                        ruleData[i].append(';');
                        ruleData[i].append(ruleData.at(i+1));
                        ruleData.removeAt(i+1);
                    }
                }
            }

            rule = ruleData.at(0).trimmed();
            if (ruleData.size() > 1)
                functions = ruleData.at(1).trimmed();

            addRule(rule, functions);
        }
    }
    else
        qFatal("Can't open file");
}

QString PhyxCalculator::stripComments(QString text)
{
    // Replace comments with spaces so expression suffixes and error positions
    // survive. Comment markers inside quoted names are ordinary characters.
    bool quoted = false;
    for (int i = 0; i < text.size(); ++i)
    {
        if (text.at(i) == '"')
            quoted = !quoted;
        if (quoted || i + 1 >= text.size() || text.at(i) != '/')
            continue;

        int end = -1;
        if (text.at(i + 1) == '/')
        {
            end = text.indexOf('\n', i + 2);
            if (end < 0)
                end = text.size();
        }
        else if (text.at(i + 1) == '*')
        {
            end = text.indexOf("*/", i + 2);
            end = end < 0 ? text.size() : end + 2;
        }
        if (end >= 0)
        {
            const int count = end - i;
            text.replace(i, count, QString(count, ' '));
            i = end - 1;
        }
    }
    return text;
}

QString PhyxCalculator::removeWhitespace(QString text, QList<int> *whiteSpaceList)
{
    int whitespaceCount = 0;
    QString output;

    whiteSpaceList->clear();
    for (int i = text.size() - 1; i >= 0; i--)
    {
        if (text.at(i).isSpace())
            whitespaceCount++;
        else
        {
            output.prepend(text.at(i));
            whiteSpaceList->prepend(whitespaceCount);
        }
    }

    for (int i = 0; i < whiteSpaceList->size(); i++)
        (*whiteSpaceList)[i] = whitespaceCount - whiteSpaceList->at(i);

    return output;
}

void PhyxCalculator::setUnitSyntaxContext(const QList<int> &whiteSpaceList)
{
    QSet<int> boundaries;
    for (int i = 1; i < whiteSpaceList.size(); ++i)
        if (whiteSpaceList.at(i) > whiteSpaceList.at(i - 1))
            boundaries.insert(i);
    QSet<QString> unitVariables;
    QSet<QString> validUnitAtoms;
    const auto allUnits = unitSystem->units();
    const auto allPrefixes = unitSystem->prefixes();
    for (auto i = allUnits.constBegin(); i != allUnits.constEnd(); ++i)
    {
        // Delphi treats affine symbols as OZ, never as product factors.
        if (i.value()->offset() != PHYX_FLOAT_NULL)
            continue;
        validUnitAtoms.insert(i.key());
        if (variableManager->containsVariable(i.key()))
            unitVariables.insert(i.key());
        for (const auto &prefix : allPrefixes)
            if (prefix.unitGroup == i.value()->unitGroup())
            {
                validUnitAtoms.insert(prefix.symbol + i.key());
                if (variableManager->containsVariable(prefix.symbol + i.key()))
                    unitVariables.insert(prefix.symbol + i.key());
            }
    }
    for (const auto &prefix : allPrefixes)
        if (!prefix.symbol.isEmpty() && prefix.unitGroup == "si")
            validUnitAtoms.insert(prefix.symbol + '.');
    earleyParser->setUnitSyntaxContext(boundaries, unitVariables, validUnitAtoms, functions());
}

int PhyxCalculator::restoreErrorPosition(int pos, QList<int> whiteSpaceList)
{
    return sequenceErrorOffset + pos + whiteSpaceList.value(pos);
}

void PhyxCalculator::raiseException(int errorNumber)
{
    definitionPrefixBuffer.clear();
    shortDefinitionPrefix = false;
    unitGroupBuffer.clear();
    prefixBuffer.clear();
    unitBuffer.clear();
    stringBuffer.clear();
    valueBuffer = PHYX_FLOAT_ONE;
    m_error = true;
    m_errorNumber = errorNumber;
    clearStack();
    if (!noGuiUpdate)
        emit outputError();
#ifdef QT_DEBUG
    qDebug() << "error occured:" << m_errorNumber << errorString();
#endif
}

QString PhyxCalculator::errorString() const
{
    QString output;

    switch (m_errorNumber)
    {
    case SyntaxError:       output.append(tr("Syntax Error!"));
                            break;
    case ValueComplexError: output.append(tr("Value is complex"));
                            break;
    case ValueNotPositiveError: output.append(tr("Value is negative"));
                            break;
    case ValueNotIntegerError: output.append(tr("Only integer values"));
                            break;
    case UnitNotDimensionlessError: output.append(tr("Unit is not dimensionless"));
                            break;
    case UnitsNotConvertibleError: output.append(tr("Units not convertible"));
                            break;
    case PrefixError:       output.append(tr("Prefix does not fit unit"));
                            break;
    case UnknownVariableError:  output.append(tr("Unknown variable"));
                            break;
    case ProgramError:      output.append(tr("Calculation error"));
                            break;
    case DivisionByZeroError: output.append(tr("Division by zero"));
                            break;
    case ValueOutOfRangeError: output.append(tr("Value out of range"));
                            break;
    case AmbiguousExpressionError: output.append(tr("Ambiguous expression"));
                            break;
    case InvalidRadixError: output.append(tr("Base must be between 2 and 36"));
        break;
    case InvalidRadixDigitError: output.append(tr("Invalid digit for this base"));
        break;
    }

    return tr("error at position %1-%2: %3").arg(m_errorStartPosition).arg(m_errorEndPosition).arg(output);
}

void PhyxCalculator::addRule(QString rule, QString functions)
{
    PhyxRule phyxRule;
    if (!functions.isEmpty())
        phyxRule.functions = functions.split(',');
    phyxRules.insert(rule, phyxRule);

    QStringList ruleFunctions;
    foreach (QString function, phyxRule.functions)
        ruleFunctions.append(function.trimmed());
    if (!rule.startsWith("variable="))
        expressionCacheMap.clear();
    earleyParser->loadRule(rule, ruleFunctions);
}

void PhyxCalculator::addUnitRule(QString symbol)
{
    addRule(QString("unit=%1").arg(symbol), QString("bufferParameter, bufferUnit"));
    if (!noGuiUpdate)
        emit unitsChanged();
}

void PhyxCalculator::removeUnitRule(QString symbol)
{
    expressionCacheMap.clear();
    earleyParser->removeRule(QString("unit=%1").arg(symbol));
    if (!noGuiUpdate)
        emit unitsChanged();
}

void PhyxCalculator::addVariableRule(QString name)
{
    addRule(QString("variable=%1").arg(name), QString("bufferParameter, variableLoad"));
    if (!noGuiUpdate)
        emit variablesChanged();
}

void PhyxCalculator::removeVariableRule(QString name)
{
    earleyParser->removeRule(QString("variable=%1").arg(name));
    if (!noGuiUpdate)
        emit variablesChanged();
}

void PhyxCalculator::addConstantRule(QString name)
{
    addRule(QString("constant=%1").arg(name), QString("bufferParameter, constantLoad"));
    if (!noGuiUpdate)
        emit constantsChanged();
}

void PhyxCalculator::removeConstantRule(QString name)
{
    expressionCacheMap.clear();
    earleyParser->removeRule(QString("constant=%1").arg(name));
    if (!noGuiUpdate)
        emit constantsChanged();
}

void PhyxCalculator::addPrefixRule(QString symbol)
{
    addRule(QString("prefix=%1").arg(symbol), QString("bufferParameter, bufferPrefix"));
    if (!noGuiUpdate)
        emit prefixesChanged();
}

void PhyxCalculator::removePrefixRule(QString symbol)
{
    expressionCacheMap.clear();
    earleyParser->removeRule(QString("prefix=%1").arg(symbol));
    if (!noGuiUpdate)
        emit prefixesChanged();
}

void PhyxCalculator::addUnitGroupRule(QString name)
{
    addRule(QString("unitGroup=%1").arg(name), QString("bufferParameter, bufferUnitGroup"));
}

void PhyxCalculator::removeUnitGroupRule(QString name)
{
    expressionCacheMap.clear();
    earleyParser->removeRule(QString("unitGroup=%1").arg(name));
}

void PhyxCalculator::addFunctionRule(QString name, int parameterCount)
{
    QString ruleString;
    ruleString.append(QString("custom_function=%1").arg(name));
    if (parameterCount == 1)
    {
        ruleString.append("|funcParam|");
    }
    else if (parameterCount > 1)
    {
        ruleString.append("(");
        for (int i = 0; i < parameterCount; i++)
        {
            if (i > 0)
                ruleString.append("|argumentSeparator|");
            ruleString.append("|p3|");
        }
        ruleString.append(")");
    }
    addRule(ruleString, QString("bufferParameter, functionRun"));
    if (!noGuiUpdate)
        emit functionsChanged();
}

void PhyxCalculator::removeFunctionRule(QString name, int parameterCount)
{
    QString ruleString;
    ruleString.append(QString("custom_function=%1").arg(name));
    if (parameterCount == 1)
    {
        ruleString.append("|funcParam|");
    }
    else if (parameterCount > 1)
    {
        ruleString.append("(");
        for (int i = 0; i < parameterCount; i++)
        {
            if (i > 0)
                ruleString.append("|argumentSeparator|");
            ruleString.append("|p3|");
        }
        ruleString.append(")");
    }
    expressionCacheMap.clear();
    earleyParser->removeRule(ruleString);
    if (!noGuiUpdate)
        emit functionsChanged();
}

void PhyxCalculator::clearStack()
{
    foreach (PhyxVariable *variable, variableStack)
    {
        if (variable)
        {
            variable->deleteLater();
            variable = NULL;
        }
    }
    variableStack.clear();
    lowLevelStack.clear();
    functionParameterStack.clear();
}

void PhyxCalculator::clearResult()
{
    m_baseUnitOutput = false;
    m_conversionOutput = false;
    m_resultValue = PhyxValueDataType(PHYX_FLOAT_NULL,PHYX_FLOAT_NULL);
    m_resultUnit = "";
}

void PhyxCalculator::clearFlags()
{
    flagBuffer = 0;
}

bool PhyxCalculator::setExpression(QString expression)
{
    // A statement can introduce a variable that the following statement uses,
    // so top-level semicolon sequences must be parsed one statement at a time.
    if (!sequenceExpressions.isEmpty())
    {
        sequenceExpressions.clear();
        m_expression.clear();
        earleyParser->clearWord();
    }
    expression = stripComments(expression);
    int depth = 0;
    int start = 0;
    bool quoted = false;
    for (int i = 0; i < expression.size(); ++i)
    {
        const QChar character = expression.at(i);
        if (character == '"')
            quoted = !quoted;
        if (quoted)
            continue;
        if (character == '(' || character == '[' || character == '{')
            ++depth;
        else if (character == ')' || character == ']' || character == '}')
            --depth;
        else if (character == ';' && depth == 0)
        {
            sequenceExpressions.append(expression.mid(start, i - start));
            start = i + 1;
        }
    }
    if (!sequenceExpressions.isEmpty())
    {
        sequenceExpressions.append(expression.mid(start));
        m_expression = expression;
        expressionIsParsable = true;
        earleyParser->clearWord();
        return true;
    }
    expression = removeWhitespace(expression, &expressionWhitespaceList);

    if (expression.isEmpty())
    {
        earleyParser->clearWord();
        expressionIsParsable = false;
        if (listModeActive)
        {
            listValueLoad();
            listEnd();
            stackLevel = 1; //enable output
            outputVariable();
            stackLevel = 0;
        }
    }
    else
    {
        setUnitSyntaxContext(expressionWhitespaceList);
        expressionIsParsable = earleyParser->parseWord(expression);
    }

    m_expression = expression;
    return expressionIsParsable;
}

bool PhyxCalculator::hasAmbiguousArgumentCommas(const QString &expression)
{
    if (!expression.contains(',') || !expression.contains('('))
        return false;

    // A numeric comma can also separate function arguments. The Earley chart
    // retains one derivation, so test whether forcing any of its numeric commas
    // to be an argument boundary permits another complete parse. A semicolon
    // has exactly that meaning inside calls and cannot be a decimal separator.
    // Outside parentheses a semicolon is a statement boundary, not an ambiguity.
    QSet<int> candidates;
    const auto tree = earleyParser->getTree();
    for (const auto &item : tree)
    {
        if (!item.rule->functions.contains("bufferValue") &&
            !item.rule->functions.contains("bufferRadix"))
            continue;
        for (int position = item.startPos; position <= item.endPos; ++position)
            if (expression.at(position) == ',')
                candidates.insert(position);
    }
    int depth = 0;
    bool quoted = false;
    for (int position = 0; position < expression.size(); ++position)
    {
        const QChar character = expression.at(position);
        if (character == '"') quoted = !quoted;
        if (!quoted && character == '(') ++depth;
        if (!quoted && character == ')') --depth;
        if (depth == 0 || quoted) candidates.remove(position);
    }
    if (candidates.isEmpty())
        return false;
    // A competing parse with extra implicit products loses in Delphi.
    // For example, 1,3 ,2 splits into 1.3 and 2, not 1 and (3 * .2).
    const auto selectedRank = earleyParser->parseRank();
    bool ambiguous = false;
    for (const int position : candidates)
    {
        QString alternative = expression;
        alternative[position] = ';';
        if (earleyParser->parseWord(alternative) && earleyParser->parseRank() == selectedRank)
        {
            ambiguous = true;
            break;
        }
    }
    earleyParser->parseWord(expression);
    return ambiguous;
}

bool PhyxCalculator::evaluate()
{
    if (!sequenceExpressions.isEmpty())
    {
        const QStringList statements = sequenceExpressions;
        const QString source = m_expression;
        sequenceExpressions.clear();
        m_expression.clear();
        earleyParser->clearWord();
        // As in Delphi's TInterpreter.get, apply definitions as we read
        // them, but evaluate the one permitted result only after the line
        // has been parsed. Never emit a partial result for "1;2".
        bool success = true;
        int offset = 0;
        QString pending;
        int pendingOffset = 0;
        for (int i = 0; i < statements.size(); ++i)
        {
            const QString statement = statements.at(i);
            sequenceErrorOffset = offset;
            offset += statement.size() + 1;
            if (statement.trimmed().isEmpty())
            {
                if (i == statements.size() - 1)
                    break;
                m_errorStartPosition = sequenceErrorOffset;
                m_errorEndPosition = offset;
                raiseException(SyntaxError);
                success = false;
                break;
            }
            setExpression(statement);
            bool producesResult = false;
            if (expressionIsParsable)
            {
                for (const auto &item : earleyParser->getTree())
                {
                    const auto &actions = item.rule->functions;
                    if (actions.contains("lowLevelOutput") || actions.contains("outputConvertedUnit")
                        || actions.contains("outputBaseUnits") || actions.contains("outputRadix")
                        || actions.contains("outputString") || actions.contains("listValueSave"))
                    {
                        producesResult = true;
                        break;
                    }
                }
            }
            if (producesResult)
            {
                if (!pending.isEmpty())
                {
                    m_errorStartPosition = sequenceErrorOffset;
                    m_errorEndPosition = offset - 1;
                    raiseException(AmbiguousExpressionError);
                    success = false;
                    break;
                }
                pending = statement;
                pendingOffset = sequenceErrorOffset;
            }
            else if (!evaluate())
            {
                success = false;
                break;
            }
        }
        if (success && !pending.isEmpty())
        {
            sequenceErrorOffset = pendingOffset;
            setExpression(pending);
            success = evaluate();
        }
        sequenceErrorOffset = 0;
        sequenceExpressions = statements;
        m_expression = source;
        earleyParser->clearWord();
        expressionIsParsable = true;
        return success;
    }
    if (expressionIsParsable)
    {
        if (earleyParser->hasAmbiguousUnits() || hasAmbiguousArgumentCommas(m_expression))
        {
            m_errorStartPosition = sequenceErrorOffset;
            m_errorEndPosition = sequenceErrorOffset + m_expression.size();
            raiseException(AmbiguousExpressionError);
            return false;
        }
        clearResult();
        m_error = false;
        return evaluate(earleyParser->getTree(), m_expression, expressionWhitespaceList);
    }
    else
    {
        m_errorStartPosition = sequenceErrorOffset;
        m_errorEndPosition = sequenceErrorOffset + m_expression.size();
        raiseException(SyntaxError);
        return false;
    }
}

bool PhyxCalculator::evaluate(QList<EarleyTreeItem> earleyTree, const QString expression, const QList<int> whiteSpaceList)
{
    stackLevel++;
#ifdef QT_DEBUG
        qDebug() << "evaluating expression:" << expression;
        qDebug() << "stack level:" << stackLevel;
#endif
    for (int i = (earleyTree.size()-1); i >= 0; i--)
    {
        EarleyTreeItem *earleyTreeItem = &earleyTree[i];
        //PhyxRule phyxRule = phyxRules.value(earleyTreeItem->rule);

        m_errorStartPosition = restoreErrorPosition(earleyTreeItem->startPos, whiteSpaceList);     //just in case
        m_errorEndPosition   = restoreErrorPosition(earleyTreeItem->endPos, whiteSpaceList)+1;
        //if (!phyxRule.functions.isEmpty())
        //if (!earleyTreeItem->rule->functions.isEmpty())
        //{
            foreach (QString function, earleyTreeItem->rule->functions)
            {
                if (this->hasError())
                {
                    stackLevel--;
#ifdef QT_DEBUG
                    qDebug() << "returned to stack level:" << stackLevel;
#endif
                    return false;
                }

                if (function == "bufferParameter")
                {
                    const int first = earleyTreeItem->startPos;
                    parameterBuffer = expression.mid(first, earleyTreeItem->endPos - first + 1);
                    // Function bodies and dataset formulas get parsed a second
                    // time. Preserve token boundaries like "1 2" and "a b".
                    if (earleyTreeItem->rule->functions.contains("bufferExpression"))
                        for (int j = earleyTreeItem->endPos; j > first; --j)
                            if (whiteSpaceList.value(j) > whiteSpaceList.value(j - 1))
                                parameterBuffer.replace(j - first, 0, " ");
                }
                else
                {
#ifdef QT_DEBUG
                    qDebug() << function;
                    if (functionMap.value(function, NULL) != NULL)
#endif
                        (this->*functionMap.value(function))();
#ifdef QT_DEBUG
                    else
                        qFatal("Function %s not found!", function.toLatin1().constData());
#endif
                }
            }
        //}
    }
    stackLevel--;
#ifdef QT_DEBUG
    qDebug() << "returned to stack level:" << stackLevel;
#endif
    return !m_error;
}

bool PhyxCalculator::evaluate(PhyxCalculator::ExpressionCacheItem cacheItem, const QList<int> whiteSpaceList)
{
    stackLevel++;
#ifdef QT_DEBUG
        qDebug() << "evaluating expression:" << cacheItem.expression;
        qDebug() << "stack level:" << stackLevel;
#endif
    for (int i = 0; i < cacheItem.size(); i++)
    {
        m_errorStartPosition = restoreErrorPosition(cacheItem.startPosList.at(i), whiteSpaceList);     //just in case
        m_errorEndPosition   = restoreErrorPosition(cacheItem.endPosList.at(i), whiteSpaceList)+1;

        if (this->hasError())
        {
            stackLevel--;
#ifdef QT_DEBUG
            qDebug() << "returned to stack level:" << stackLevel;
#endif
            return false;
        }

        QString function = cacheItem.function(i);

        if (function == "bufferParameter")
            parameterBuffer = cacheItem.parameter(i);
        else
        {
#ifdef QT_DEBUG
            qDebug() << function;

        if (functionMap.value(function, NULL) != NULL)
#endif
            (this->*functionMap.value(function))();
#ifdef QT_DEBUG
        else
             qFatal("Function %s not found!", function.toLatin1().constData());
#endif
        }
    }
    stackLevel--;
#ifdef QT_DEBUG
    qDebug() << "returned to stack level:" << stackLevel;
#endif
    return !m_error;
}

void PhyxCalculator::loadFile(QString fileName)
{
    QFile file(fileName);

    if (file.open(QIODevice::ReadOnly | QIODevice::Text))
    {
        QStringList lines = QString::fromUtf8(file.readAll()).split('\n');
        foreach (QString line, lines)
        {
            if (line.contains("//"))
                line.truncate(line.indexOf("//"));

            if (line.trimmed().isEmpty() || (line.trimmed().at(0) == '#'))
                continue;

            this->setExpression(line.trimmed());
            if (!this->evaluate())
                qDebug() << line;
        }
    }
}

PhyxVariable *PhyxCalculator::variable(QString name) const
{
    return variableManager->getVariable(name);
}

PhyxVariable *PhyxCalculator::constant(QString name) const
{
    return variableManager->getConstant(name);
}

PhyxUnit *PhyxCalculator::unit(QString symbol) const
{
    return unitSystem->unit(symbol);
}

bool PhyxCalculator::installCustomUnit(const PhyxUnit *source)
{
    // Install a validated value object, never execute a definition in a live
    // document. In particular, keep its expression, result, # and list state.
    static const QRegularExpression symbolPattern(QStringLiteral("^[\\p{L}][\\p{L}\\p{N}]{0,31}$"));
    if (!source || !symbolPattern.match(source->symbol()).hasMatch()
        || unitSystem->units().contains(source->symbol())
        || !PhyxNumeric::isfinite(source->scaleFactor()) || source->scaleFactor() <= 0
        || !PhyxNumeric::isfinite(source->offset()))
        return false;
    for (const auto &power : *source->powers())
        if (!PhyxNumeric::isfinite(power)) return false;
    auto *copy = new PhyxUnit;
    copy->setSymbol(source->symbol());
    copy->setName(source->name());
    copy->setPowers(source->powers());
    copy->setScaleFactor(source->scaleFactor());
    copy->setOffset(source->offset());
    copy->setFlags(source->flags());
    copy->setUnitGroup(source->unitGroup());
    copy->setPreferedPrefix(source->preferedPrefix());
    const bool previousNoGuiUpdate = noGuiUpdate;
    noGuiUpdate = true;
    unitSystem->addDerivedUnit(copy);
    // Adding a grammar rule invalidates the Earley chart. Rebuild it without
    // evaluation so evaluate() also remains valid for the current expression.
    if (!m_expression.isEmpty() && sequenceExpressions.isEmpty()) {
        setUnitSyntaxContext(expressionWhitespaceList);
        expressionIsParsable = earleyParser->parseWord(m_expression);
    }
    noGuiUpdate = previousNoGuiUpdate;
    if (!noGuiUpdate) emit unitsChanged();
    return true;
}

PhyxUnitSystem::PhyxPrefix PhyxCalculator::prefix(QString symbol, QString unitGroup) const
{
    return unitSystem->prefix(symbol, unitGroup);
}

PhyxVariableManager::PhyxFunction *PhyxCalculator::function(QString name) const
{
    return variableManager->getFunction(name);
}

PhyxVariableManager::PhyxDataset *PhyxCalculator::dataset(int index) const
{
    return variableManager->getDataset(index);
}

void PhyxCalculator::clearVariables()
{
    variableManager->clearVariables();
}

PhyxVariableManager::PhyxVariableMap *PhyxCalculator::variables() const
{
    return variableManager->variables();
}

PhyxVariableManager::PhyxVariableMap *PhyxCalculator::constants() const
{
    return variableManager->constants();
}

PhyxUnitSystem::PhyxUnitMap PhyxCalculator::units() const
{
    return unitSystem->units();
}

QList<PhyxUnitSystem::PhyxPrefix> PhyxCalculator::prefixes() const
{
    return unitSystem->prefixes();
}

QStringList PhyxCalculator::functions() const
{
    QStringList functionList;
    functionList.append(standardFunctionList);
    PhyxVariableManager::PhyxFunctionMap *functionMap = variableManager->functions();
    QMapIterator<QString, PhyxVariableManager::PhyxFunction*> mapIterator(*functionMap);
    while (mapIterator.hasNext())
    {
        mapIterator.next();
        functionList.append(mapIterator.key());
    }

    return functionList;
}

PhyxVariableManager::PhyxDatasetList *PhyxCalculator::datasets() const
{
    return variableManager->datasets();
}

void PhyxCalculator::setDecimalSeparator(QChar separator)
{
    m_decimalSeparator = separator.isNull() ? QChar() : separator == ',' ? QChar(',') : QChar('.');
}

QString PhyxCalculator::complexToString(const PhyxValueDataType number,
                                        int precision,
                                        char numberFormat,
                                        QString imaginaryUnit,
                                        bool useBraces,
                                        bool useFractions,
                                        QChar decimalSeparator)
{
    QString string;
    // Keep numeric conversion independent of the system locale and grouping.
    boost::format format(QString("%.%1%2").arg(precision).arg(numberFormat).toStdString(), std::locale::classic());
    const auto formattedNumber = [decimalSeparator](const std::string &text) {
        QString result = QString::fromStdString(text);
        if (decimalSeparator == ',')
            result.replace('.', ',');
        return result;
    };
    int components = 0;
    //bool useInteger = false;

    //check wheter number is integer or not
    /*if (number.imag() == PHYX_FLOAT_NULL)
    {
        if (static_cast<PhyxFloatDataType>(static_cast<PhyxIntegerDataType>(number.real())) == number.real())
            useInteger = true;
    }*/

    if (number.real() != PHYX_FLOAT_NULL)
    {
        std::ostringstream ss;
        if (!useFractions)
        {
            //if (!useInteger)
            ss << format % number.real();
    //      else
    //            ss << format % static_cast<PhyxIntegerDataType>(number.real());
            string.append(formattedNumber(ss.str()));
        }
        else
        {
            PhyxFraction fraction = decimalToFraction(number.real(),precision);
            ss << format % fraction.numerator;
            string.append(formattedNumber(ss.str()));
            if (fraction.denominator != PHYX_FLOAT_ONE)
            {
                string.append("/");
                ss.str("");
                ss << format % fraction.denominator;
                string.append(formattedNumber(ss.str()));
            }
        }
        components++;
    }

    if (number.imag() != PHYX_FLOAT_NULL)
    {
        if (!string.isEmpty())
            string.append("+");
        if ((number.imag() != 1) && (number.imag() != -1))
        {
            std::ostringstream ss;
            if (!useFractions)
            {
                ss << format % number.imag();
                string.append(formattedNumber(ss.str()));
            }
            else
            {
                PhyxFraction fraction = decimalToFraction(number.imag(),precision);
                ss << format % fraction.numerator;
                string.append(formattedNumber(ss.str()));
                if (fraction.denominator != PHYX_FLOAT_ONE)
                {
                    string.append("/");
                    ss.str("");
                    ss << format % fraction.denominator;
                    string.append(formattedNumber(ss.str()));
                }
            }
        }
        else if (number.imag() == -1)
        {
            string.append("-");
        }
        string.append(imaginaryUnit);
        components++;
    }

    string.replace("+-","-");

    if (string.isEmpty())
        string.append("0");
    else if (useBraces && (components == 2 || (useFractions && string.contains('/'))))
    {
        string.prepend("(");
        string.append(")");
    }

    return string;
}

PhyxValueDataType PhyxCalculator::stringToComplex(QString string)
{
    // This receives a single numeric token from the grammar, never an entire
    // expression or a quoted identifier. Both decimal marks mean a fraction.
    const bool imaginary = string.contains(QRegularExpression("[ij]"));
    string.remove(QRegularExpression("[ij]"));
    if (string.isEmpty())
        string = "1";
    string.replace(',', '.');

    PhyxFloatDataType value = PHYX_FLOAT_NULL;
    std::istringstream inStream(string.toStdString());
    inStream.imbue(std::locale::classic());
    try {
        inStream >> value;
    } catch (const std::exception &) {
        value = std::numeric_limits<PhyxFloatDataType>::quiet_NaN();
    }
    if (inStream.fail() || !inStream.eof())
        value = std::numeric_limits<PhyxFloatDataType>::quiet_NaN();
    return imaginary ? PhyxValueDataType(PHYX_FLOAT_NULL, value)
                     : PhyxValueDataType(value, PHYX_FLOAT_NULL);
}

namespace {
PhyxIntegerDataType checkedRadixInteger(const QString &digits, int radix, bool *ok)
{
    bool valid = false;
    const qlonglong value = digits.toLongLong(&valid, radix);
    valid = valid && value >= 0 && value <= std::numeric_limits<PhyxIntegerDataType>::max();
    if (ok)
        *ok = valid;
    return valid ? static_cast<PhyxIntegerDataType>(value) : 0;
}
}

PhyxIntegerDataType PhyxCalculator::hexToLongInt(QString string, bool *ok)
{
    return checkedRadixInteger(string.mid(2), 16, ok);
}

PhyxIntegerDataType PhyxCalculator::octToLongInt(QString string, bool *ok)
{
    return checkedRadixInteger(string.mid(2), 8, ok);
}

PhyxIntegerDataType PhyxCalculator::binToLongInt(QString string, bool *ok)
{
    return checkedRadixInteger(string.mid(2), 2, ok);
}

PhyxIntegerDataType PhyxCalculator::bcdToLongInt(PhyxIntegerDataType number)
{
    PhyxIntegerDataType output = 0;
    PhyxIntegerDataType place = 1;

    while (number != 0)
    {
        PhyxIntegerDataType digit = number & 0x0F;
        output += place * digit;

        number = number >> 4;
        if (number != 0) place *= 10;
    }
    return output;
}

QString PhyxCalculator::longIntToHex(PhyxIntegerDataType number)
{
    if (number == 0)
        return "0x00";
    QString output;
    int i = 0;

    while (number != 0)
    {
        int rest = number % 16;
        if (rest < 10)
            output.prepend(QChar::fromLatin1(rest+48));
        else
            output.prepend(QChar::fromLatin1(rest+55));
        number /= 16;
        i++;
    }

    if ((i % 2) != 0)
        output.prepend("0");

    output.prepend("0x");
    return output;
}

QString PhyxCalculator::longIntToOct(PhyxIntegerDataType number)
{
    if (number == 0)
        return "0o0";
    QString output;

    while (number != 0)
    {
        int rest = number % 8;
        output.prepend(QChar::fromLatin1(rest+48));
        number /= 8;
    }

    output.prepend("0o");
    return output;
}

QString PhyxCalculator::longIntToBin(PhyxIntegerDataType number)
{
    if (number == 0)
        return "0b00000000";
    QString output;
    int i = 0;

    while (number != 0)
    {
        int rest = number % 2;
        output.prepend(QChar::fromLatin1(rest+48));
        number /= 2;
        i++;
    }

    while ((i % 8) != 0)
    {
        output.prepend("0");
        i++;
    }

    output.prepend("0b");
    return output;
}

PhyxIntegerDataType PhyxCalculator::longIntToBcd(PhyxIntegerDataType number)
{
    PhyxIntegerDataType output = 0;
    int i = 0;

    while (number != 0)
    {
        PhyxIntegerDataType digit = number % 10;
        output |= digit << (i*4);

        number /= 10;
        i++;
    }
    return output;
}

PhyxIntegerDataType PhyxCalculator::gcd(PhyxIntegerDataType x, PhyxIntegerDataType y)
{
    // Euclid's remainder algorithm also terminates when either argument is zero.
    while (y != 0)
    {
        PhyxIntegerDataType remainder = x % y;
        x = y;
        y = remainder;
    }
    return x;
}

PhyxIntegerDataType PhyxCalculator::lcm(PhyxIntegerDataType x, PhyxIntegerDataType y)
{
    if (x == 0 || y == 0)
        return 0;
    return (abs(x)/gcd(x,y))*abs(y);
}

PhyxFloatDataType PhyxCalculator::toInt(PhyxFloatDataType x)
{
    return PhyxNumeric::trunc(x);
}

// PhyxCalc neo, 2026-12-22. Continued fractions for the display only.
// Generate convergent denominators q[n] = a[n] q[n-1] + q[n-2].
// Recompute the nearest numerator at the calculator's full precision. A
// recurrence for p[n] would change results at half-way rounding boundaries.
PhyxCalculator::PhyxFraction PhyxCalculator::decimalToFraction(PhyxFloatDataType decimal,
                                                               PhyxFloatDataType accuracyFactor)
{
    using Real = PhyxFloatDataType;
    const Real magnitude = PhyxNumeric::abs(decimal);
    const PhyxFraction unchanged{decimal == 0 ? Real(0) : decimal, Real(1)};
    if (!PhyxNumeric::isfinite(magnitude) || magnitude < FRACTION_MIN || magnitude > FRACTION_MAX)
        return unchanged;

    Real remainder = magnitude - PhyxNumeric::floor(magnitude);
    if (remainder == 0)
        return unchanged;

    const Real tolerance = PhyxNumeric::pow(Real(10), -accuracyFactor);
    Real denominators[2] = {0, 1};
    constexpr unsigned maxTerms = 128;
    for (unsigned term = 0; term < maxTerms; ++term)
    {
        const Real reciprocal = Real(1) / remainder;
        const Real coefficient = PhyxNumeric::floor(reciprocal);
        remainder = reciprocal - coefficient;

        Real &q = denominators[term % 2];
        q += denominators[(term + 1) % 2] * coefficient;
        if (!PhyxNumeric::isfinite(q))
            return unchanged;
        const Real p = PhyxNumeric::floor(magnitude * q + Real(0.5));
        if (!PhyxNumeric::isfinite(p))
            return unchanged;
        if (remainder == 0 || term + 1 == maxTerms || PhyxNumeric::abs(magnitude - p / q) < tolerance)
            return {decimal < 0 ? -p : p, q};
    }
    return unchanged;
}

PhyxUnitSystem::PhyxPrefix PhyxCalculator::getBestPrefix(PhyxFloatDataType value, PhyxFloatDataType power, QString unitGroup, QString preferedPrefix) const
{
    PhyxFloatDataType preferedPrefixValue = PHYX_FLOAT_ONE;
    if (!preferedPrefix.isEmpty())
        preferedPrefixValue = pow(unitSystem->prefix(preferedPrefix, unitGroup).value, power);

    if (!unitGroup.isEmpty())
    {
        QList<PhyxUnitSystem::PhyxPrefix> prefixes = unitSystem->prefixes(unitGroup);
        for (int i = prefixes.size()-1; i >= 0; i--)
        {
            if (prefixes.at(i).inputOnly)
                continue;

            prefixes[i].value = pow(prefixes[i].value, power);
            prefixes[i].value /= preferedPrefixValue;
            PhyxFloatDataType tmpValue = value / prefixes.at(i).value;

            if (fabs(tmpValue) >= PHYX_FLOAT_ONE)
                return prefixes.at(i);
        }
    }

    PhyxUnitSystem::PhyxPrefix prefix;
    prefix.value = PHYX_FLOAT_ONE;
    prefix.symbol = "";
    return prefix;
}

static QString unitFactorsToString(const QList<QPair<QString, PhyxFloatDataType>> &factors,
                                   QChar decimalSeparator)
{
    QStringList numerator, denominator;
    for (const auto &factor : factors)
    {
        if (factor.second == 0) continue;
        QString text = factor.first;
        const PhyxFloatDataType exponent = PhyxNumeric::fabs(factor.second);
        if (exponent == 2) text += QChar(0x00B2);
        else if (exponent == 3) text += QChar(0x00B3);
        else if (exponent != 1)
            text += "^" + PhyxCalculator::complexToString(exponent, 20, 'g', "i", false, false, decimalSeparator);
        (factor.second > 0 ? numerator : denominator).append(text);
    }
    QString text = numerator.join('*');
    // This suffix follows a coefficient: 2 + /mol is 2/mol, never 21/mol.
    if (!denominator.isEmpty()) text += "/" + denominator.join('*');
    return text;
}

static QString compoundUnitToString(PhyxCompoundUnit *unit, QChar decimalSeparator)
{
    QList<QPair<QString, PhyxFloatDataType>> factors;
    for (const auto &part : unit->compounds())
        factors.append(qMakePair(part.unit->preferedPrefix() + part.unit->symbol(), part.power));
    return unitFactorsToString(factors, decimalSeparator);
}

PhyxCalculator::ResultVariable PhyxCalculator::formatVariable(PhyxVariable *variable,
                                                              OutputMode outputMode,
                                                              PrefixMode prefixMode,
                                                              int precision,
                                                              char numberFormat,
                                                              QString imaginaryUnit,
                                                              bool useFractions) const
{
    ResultVariable result;
    PhyxValueDataType value = variable->value();
    PhyxCompoundUnit *unit = variable->unit();
    PhyxVariable baseVariable;

    if (variable == m_result && m_baseUnitOutput)
    {
        outputMode = OnlyBaseUnitsOutputMode;
        prefixMode = UseNoPrefix;
    }

    switch (outputMode)
    {
    case OnlyBaseUnitsOutputMode:
        // Convert a copy: changing the displayed unit must also change its value,
        // without modifying a stored variable merely by showing it.
        PhyxVariable::copyVariable(variable, &baseVariable);
        baseVariable.unit()->simplify();
        value = baseVariable.value();
        {
            QList<QPair<QString, PhyxFloatDataType>> factors;
            const auto powers = baseVariable.unit()->powers();
            for (auto i = powers->constBegin(); i != powers->constEnd(); ++i)
                factors.append(qMakePair(i.key(), i.value()));
            result.unit = unitFactorsToString(factors, decimalSeparator());
        }
        break;

    case MinimizeUnitOutputMode:
        result.unit = compoundUnitToString(unit, decimalSeparator());
        if (prefixMode == UsePrefix)
        {
            if (unit->isSimpleUnit())
            {
                PhyxFloatDataType power = PHYX_FLOAT_ONE;
                foreach (PhyxCompoundUnit::PhyxCompound compound, unit->compounds())
                {
                    if (compound.power != PHYX_FLOAT_NULL)
                    {
                        power = compound.power;
                        break;
                    }
                }
                if (value.imag() == PHYX_FLOAT_NULL)
                {
                    PhyxUnitSystem::PhyxPrefix realPrefix = getBestPrefix(value.real(), power, unit->unitGroup(), unit->preferedPrefix());
                    value = PhyxValueDataType(value.real() / realPrefix.value, PHYX_FLOAT_NULL);

                    if (!unit->preferedPrefix().isEmpty())      // preferd prefix handling
                        result.unit.remove(0, unit->preferedPrefix().size());

                    result.unit.prepend(realPrefix.symbol);
                } else if (value.real() == PHYX_FLOAT_NULL)
                {
                    PhyxUnitSystem::PhyxPrefix imagPrefix = getBestPrefix(value.imag(), power, unit->unitGroup(), unit->preferedPrefix());
                    value = PhyxValueDataType(PHYX_FLOAT_NULL, value.imag() / imagPrefix.value);

                    if (!unit->preferedPrefix().isEmpty())      // preferd prefix handling
                        result.unit.remove(0, unit->preferedPrefix().size());

                    result.unit.prepend(imagPrefix.symbol);
                }
            }
        }
        else if (prefixMode == UseNoPrefix)
        {

        }
        break;

    case ForceInputUnitsOutputMode:
        result.unit = compoundUnitToString(unit, decimalSeparator());
        if (prefixMode == UsePrefix)
        {

        }
        else if (prefixMode == UseNoPrefix)
        {

        }
        break;
    }

    result.value = complexToString(value, precision, numberFormat, imaginaryUnit,
        !unit->isOne() || (variable == m_result && m_conversionOutput), useFractions, decimalSeparator());

    return result;
}

const PhyxCalculator::ExpressionCacheItem PhyxCalculator::earleyTreeToCacheItem(const QList<EarleyTreeItem> earleyTree, QString const expression)
{
    ExpressionCacheItem cacheItem;
    for (int i = (earleyTree.size()-1); i >= 0; i--)
    {
        for (int ii = 0; ii < earleyTree.at(i).rule->functions.size(); ii++)
        {
            cacheItem.appendItem(earleyTree.at(i).rule->functions.at(ii), earleyTree.at(i).startPos, earleyTree.at(i).endPos);
        }
    }
    cacheItem.expression = expression;

    return cacheItem;
}

bool PhyxCalculator::popVariables(int count)
{
    if (hasError())
        return false;
    if (variableStack.size() < count)
    {
        raiseException(ProgramError);
        return false;
    }
    for (int i = count-1; i >= 0; i--)
    {
        variableList[i] = variableStack.pop();
    }
    for (int i = 0; i < count; ++i)
    {
        const PhyxValueDataType value = variableList[i]->value();
        if (!PhyxNumeric::isfinite(value.real()) || !PhyxNumeric::isfinite(value.imag()))
        {
            pushVariables(0, count);
            raiseException(ValueOutOfRangeError);
            return false;
        }
    }
    return true;
}

void PhyxCalculator::pushVariables(int count, int deleteCount)
{
    bool finite = true;
    for (int i = 0; i < count; ++i)
    {
        const PhyxValueDataType value = variableList[i]->value();
        finite &= PhyxNumeric::isfinite(value.real()) && PhyxNumeric::isfinite(value.imag());
    }
    if (hasError() || !finite)
    {
        for (int i = 0; i < count + deleteCount; ++i)
        {
            if (variableList[i])
                variableList[i]->deleteLater();
            variableList[i] = nullptr;
        }
        if (!hasError())
            raiseException(ValueOutOfRangeError);
        return;
    }
    for (int i = 0; i < count; i++)
    {
        variableStack.push(variableList[i]);
    }
    for (int i = count; i < (count + deleteCount); i++)
    {
        if (variableList[i] != NULL)
        {
            variableList[i]->deleteLater();
            variableList[i] = NULL;
        }
    }
}

void PhyxCalculator::valueCheckComplex()
{
    if (!popVariables(1))
        return;

    if (variableList[0]->isComplex())
        raiseException(ValueComplexError);

    pushVariables(1,0);
}

void PhyxCalculator::valueCheckComplex2()
{
    if (!popVariables(2))
        return;

    if (variableList[0]->isComplex() || variableList[1]->isComplex())
        raiseException(ValueComplexError);

    pushVariables(2,0);
}

void PhyxCalculator::valueCheckComplex3()
{
    if (!popVariables(3))
        return;

    if (variableList[0]->isComplex() || variableList[1]->isComplex() || variableList[2]->isComplex())
        raiseException(ValueComplexError);

    pushVariables(3,0);
}

void PhyxCalculator::valueCheckComplex2th()
{
    if (!popVariables(2))
        return;

    if (variableList[1]->isComplex())
        raiseException(ValueComplexError);

    pushVariables(2,0);
}

void PhyxCalculator::valueCheckComplex3th()
{
    if (!popVariables(3))
        return;

    if (variableList[0]->isComplex())
        raiseException(ValueComplexError);

    pushVariables(3,0);
}

void PhyxCalculator::valueCheckPositive()
{
    if (!popVariables(1))
        return;

    if (!variableList[0]->isPositive())
        raiseException(ValueNotPositiveError);

    pushVariables(1,0);
}

void PhyxCalculator::valueCheckInteger()
{
    if (!popVariables(1))
        return;

    if (!variableList[0]->isInteger())
        raiseException(ValueNotIntegerError);

    pushVariables(1,0);
}

void PhyxCalculator::valueCheckInteger2()
{
    if (!popVariables(2))
        return;

    if (!variableList[0]->isInteger())
        raiseException(ValueNotIntegerError);
    else if (!variableList[1]->isInteger())
        raiseException(ValueNotIntegerError);

    pushVariables(2,0);
}

void PhyxCalculator::valueCheckInteger2th()
{
    if (!popVariables(2))
        return;

    if (!variableList[0]->isInteger())
        raiseException(ValueNotIntegerError);

    pushVariables(2,0);
}

void PhyxCalculator::valueCheckInteger3th()
{
    if (!popVariables(3))
        return;

    if (!variableList[0]->isInteger())
        raiseException(ValueNotIntegerError);

    pushVariables(3,0);
}

void PhyxCalculator::valuePush1()
{
    valueBuffer = PhyxValueDataType(PHYX_FLOAT_ONE,PHYX_FLOAT_NULL);
    pushVariable();
}

void PhyxCalculator::valuePush2()
{
    valueBuffer = PhyxValueDataType(PHYX_FLOAT_TWO,PHYX_FLOAT_NULL);
    pushVariable();
}

void PhyxCalculator::valuePush3()
{
    valueBuffer = PhyxValueDataType(PHYX_FLOAT_THREE,PHYX_FLOAT_NULL);
    pushVariable();
}

void PhyxCalculator::valueCopy()
{
    if (!popVariables(1))
        return;

    variableList[1] = new PhyxVariable(this);
    PhyxVariable::copyVariable(variableList[0], variableList[1]);

    pushVariables(2,0);
}

void PhyxCalculator::valueAdd()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(variableList[0]->value() + variableList[1]->value());

    pushVariables(1,1);
}

void PhyxCalculator::valueSub()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(variableList[0]->value() - variableList[1]->value());

    pushVariables(1,1);
}

void PhyxCalculator::valueMul()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(variableList[0]->value() * variableList[1]->value());

    pushVariables(1,1);
}

void PhyxCalculator::valueDiv()
{
    if (!popVariables(2))
        return;

    if (variableList[1]->value() == PhyxValueDataType(PHYX_FLOAT_NULL, PHYX_FLOAT_NULL))
    {
        pushVariables(0,2);
        raiseException(DivisionByZeroError);
        return;
    }

    variableList[0]->setValue(variableList[0]->value() / variableList[1]->value());

    pushVariables(1,1);
}

void PhyxCalculator::valueMod()
{
    if (!popVariables(2))
        return;

    const PhyxIntegerDataType dividend = variableList[0]->toInt();
    const PhyxIntegerDataType divisor = variableList[1]->toInt();
    if (divisor == 0)
    {
        pushVariables(0,2);
        raiseException(DivisionByZeroError);
        return;
    }
    // The remainder is zero here, but signed MIN % -1 is undefined in C++.
    const PhyxIntegerDataType remainder = divisor == -1 ? 0 : dividend % divisor;
    variableList[0]->setValue(PhyxValueDataType(static_cast<PhyxFloatDataType>(remainder), PHYX_FLOAT_NULL));

    pushVariables(1,1);
}

void PhyxCalculator::valueNeg()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(-variableList[0]->value());

    pushVariables(1,0);
}

void PhyxCalculator::valueNoPow()
{
    if (!popVariables(2))
        return;

    if (!variableList[0]->literalUnit)
    {
        pushVariables(2,0);
        valuePow();
    }
    else
    {
        const PhyxFloatDataType exponent = variableList[1]->value().real();
        const PhyxFloatDataType oldScale = variableList[0]->literalPrefixScale;
        const PhyxFloatDataType newScale = PhyxNumeric::pow(oldScale, exponent);
        variableList[0]->setValue(variableList[0]->value() * (newScale / oldScale));
        variableList[0]->literalPrefixScale = newScale;
        pushVariables(1,1);
    }
}

void PhyxCalculator::valueWholeExpression()
{
    if (!popVariables(1))
        return;
    variableList[0]->literalUnit = false;
    pushVariables(1,0);
}

void PhyxCalculator::valuePow()
{
    if (!popVariables(2))
        return;

    if (variableList[1]->value().imag() == PHYX_FLOAT_NULL)
    {
        const PhyxFloatDataType exponent = variableList[1]->value().real();
        const PhyxValueDataType base = variableList[0]->value();
        if (base.imag() == PHYX_FLOAT_NULL && (base.real() >= PHYX_FLOAT_NULL || exponent == PhyxNumeric::trunc(exponent)))
            variableList[0]->setValue(PhyxNumeric::pow(base.real(), exponent));
        else
            variableList[0]->setValue(pow(base, exponent));
    }
    else
        variableList[0]->setValue(pow(variableList[0]->value(),variableList[1]->value()));

    variableList[0]->literalUnit = false;
    pushVariables(1,1);
}

namespace {
// CalcUnit.pas applies eps2zero to the three circular functions only.
// Keep complex results intact and use Extended, never binary64, for the cutoff.
PhyxValueDataType circularResult(const PhyxValueDataType &input, const PhyxValueDataType &result)
{
    static const PhyxFloatDataType epsilon("1e-16");
    if (input.imag() == 0 && result.imag() == 0 && PhyxNumeric::abs(result.real()) <= epsilon)
        return PhyxValueDataType(0);
    return result;
}

// The complex logarithm formulation can leave an imaginary rounding
// residue for real inputs. Select the real overload only on its domain.
// Outside [-1, 1] and for non-real arguments keep the complex branch.
PhyxValueDataType inverseCircular(const PhyxValueDataType &input, bool cosine)
{
    const PhyxFloatDataType real = input.real();
    if (input.imag() == 0 && PhyxNumeric::abs(real) <= 1)
    {
        const auto result = cosine ? PhyxNumeric::acos(input) : PhyxNumeric::asin(input);
        // Keep already-real results byte-for-byte, including signed zero.
        if (result.imag() == 0)
            return result;
        return PhyxValueDataType(cosine ? PhyxNumeric::acos(real) : PhyxNumeric::asin(real), PHYX_FLOAT_NULL);
    }
    // For z = sin(u + iv), A = (|z+1| + |z-1|)/2 = cosh(v).
    // Evaluate A ± x as sums of positive terms even very close to ±1.
    // The usual logarithm loses the imaginary part for small nonzero y.
    const PhyxFloatDataType y = input.imag();
    if (PhyxNumeric::abs(real) <= 1 && PhyxNumeric::abs(y) < PhyxFloatDataType("0.125"))
    {
        const PhyxFloatDataType r = PhyxNumeric::abs(input + 1);
        const PhyxFloatDataType s = PhyxNumeric::abs(input - 1);
        const PhyxFloatDataType a = (r + s) / 2;
        const PhyxFloatDataType plus = 1 + real, minus = 1 - real;
        if (r + plus > 0 && s + minus > 0)
        {
            const PhyxFloatDataType delta = (y * (y / (r + plus)) + y * (y / (s + minus))) / 2;
            const PhyxFloatDataType c = PhyxNumeric::sqrt(plus + delta) * PhyxNumeric::sqrt(minus + delta);
            if (c > 0)
            {
                const PhyxFloatDataType v = PhyxNumeric::asinh(y * a / c);
                using boost::multiprecision::atan2;
                return PhyxValueDataType(cosine ? atan2(c, real) : atan2(real, c), cosine ? -v : v);
            }
        }
    }
    return cosine ? PhyxNumeric::acos(input) : PhyxNumeric::asin(input);
}

PhyxValueDataType inverseSinh(const PhyxValueDataType &input)
{
    // Close to zero log(1+x) loses precision through cancellation.
    // Preserve the established complex overload outside that interval.
    if (input.imag() == 0 && PhyxNumeric::abs(input.real()) < PhyxFloatDataType("0.125"))
        return PhyxValueDataType(PhyxNumeric::asinh(input.real()), PHYX_FLOAT_NULL);
    return PhyxNumeric::asinh(input);
}

PhyxValueDataType inverseTanh(const PhyxValueDataType &input)
{
    if (input.imag() == 0 && PhyxNumeric::abs(input.real()) < PhyxFloatDataType("0.125"))
        return PhyxValueDataType(PhyxNumeric::atanh(input.real()), PHYX_FLOAT_NULL);
    return PhyxNumeric::atanh(input);
}
}

void PhyxCalculator::valueSin()
{
    if (!popVariables(1))
        return;

    const auto input = variableList[0]->value();
    variableList[0]->setValue(circularResult(input, sin(input)));

    pushVariables(1,0);
}

void PhyxCalculator::valueArcsin()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(inverseCircular(variableList[0]->value(), false));

    pushVariables(1,0);
}

void PhyxCalculator::valueCos()
{
    if (!popVariables(1))
        return;

    const auto input = variableList[0]->value();
    variableList[0]->setValue(circularResult(input, cos(input)));

    pushVariables(1,0);
}

void PhyxCalculator::valueArccos()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(inverseCircular(variableList[0]->value(), true));

    pushVariables(1,0);
}

void PhyxCalculator::valueTan()
{
    if (!popVariables(1))
        return;

    const auto input = variableList[0]->value();
    variableList[0]->setValue(circularResult(input, tan(input)));

    pushVariables(1,0);
}

void PhyxCalculator::valueArctan()
{
    if (!popVariables(1))
        return;

    const auto input = variableList[0]->value();
    auto result = PhyxNumeric::atan(input);
    // Im(atan(x+iy)) = atanh(2y/(1+x²+y²))/2. Avoid the poles at ±i
    // and keep the original branch for large complex arguments.
    if (input.imag() != 0 && PhyxNumeric::abs(input.imag()) < PhyxFloatDataType("0.125"))
    {
        const PhyxFloatDataType norm = 1 + input.real() * input.real() + input.imag() * input.imag();
        if (PhyxNumeric::isfinite(norm))
            result = PhyxValueDataType(result.real(), PhyxNumeric::atanh(2 * input.imag() / norm) / 2);
    }
    variableList[0]->setValue(result);

    pushVariables(1,0);
}

void PhyxCalculator::valueCot()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL)/tan(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArccot()
{
    if (!popVariables(1))
        return;

    const PhyxValueDataType value = variableList[0]->value();
    variableList[0]->setValue(value == PhyxValueDataType(PHYX_FLOAT_NULL, PHYX_FLOAT_NULL)
        ? PhyxValueDataType(boost::math::constants::pi<PhyxFloatDataType>() / PHYX_FLOAT_TWO, PHYX_FLOAT_NULL)
        : PhyxNumeric::atan(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL) / value));

    pushVariables(1,0);
}

void PhyxCalculator::valueSec()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL)/cos(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArcsec()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(inverseCircular(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL) / variableList[0]->value(), true));

    pushVariables(1,0);
}

void PhyxCalculator::valueCsc()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL)/sin(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArccsc()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(inverseCircular(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL) / variableList[0]->value(), false));

    pushVariables(1,0);
}

void PhyxCalculator::valueSinh()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(sinh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArcsinh()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(inverseSinh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueCosh()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(cosh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArccosh()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxNumeric::acosh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueTanh()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(tanh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArctanh()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(inverseTanh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueCoth()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL)/tanh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArccoth()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(inverseTanh(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL) / variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueSech()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL)/cosh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArcsech()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxNumeric::acosh(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL) / variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueCsch()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL)/sinh(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueArccsch()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(inverseSinh(PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL) / variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueExp()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(exp(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueLn()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(log(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueLog10()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(log10(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueLog2()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(log(variableList[0]->value()) / PhyxNumeric::log(PHYX_FLOAT_TWO));

    pushVariables(1,0);
}

void PhyxCalculator::valueLogn()
{
    if (!popVariables(2))
        return;

    const PhyxValueDataType base = variableList[0]->value();
    if (base == PhyxValueDataType(PHYX_FLOAT_NULL, PHYX_FLOAT_NULL) ||
        base == PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL))
    {
        pushVariables(0,2);
        raiseException(ValueOutOfRangeError);
        return;
    }
    variableList[0]->setValue(log(variableList[1]->value()) / log(variableList[0]->value()));

    pushVariables(1,1);
}

void PhyxCalculator::valueRoot()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(exp(log(variableList[1]->value()) / variableList[0]->value()));

    pushVariables(1,1);
}

void PhyxCalculator::valueSqrt()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(sqrt(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueAbs()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(abs(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::valueMax()
{
    if (!popVariables(2))
        return;

    if (variableList[0]->value().real() >= variableList[1]->value().real())
    {
        variableStack.push(variableList[0]);
        variableList[1]->deleteLater();
    }
    else
    {
        variableStack.push(variableList[1]);
        variableList[0]->deleteLater();
    }
}

void PhyxCalculator::valueMin()
{
    if (!popVariables(2))
        return;

    if (variableList[0]->value().real()<= variableList[1]->value().real())
    {
        variableStack.push(variableList[0]);
        variableList[1]->deleteLater();
    }
    else
    {
        variableStack.push(variableList[1]);
        variableList[0]->deleteLater();
    }
}

void PhyxCalculator::valueAvg()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue((variableList[0]->value() + variableList[1]->value())
                        / PhyxValueDataType(PHYX_FLOAT_TWO,PHYX_FLOAT_NULL));

    pushVariables(1,1);
}

void PhyxCalculator::valuePi()
{
#ifndef Q_WS_S60
    valueBuffer = PhyxValueDataType(boost::math::constants::pi<PhyxFloatDataType>(), PHYX_FLOAT_NULL);
#else
    valueBuffer = PhyxValueDataType(static_cast<PhyxFloatDataType>(M_PI), PHYX_FLOAT_NULL);
#endif
    unitBuffer = "";
    pushVariable();
}

void PhyxCalculator::valueE()
{
#ifndef Q_WS_S60
    valueBuffer = PhyxValueDataType(boost::math::constants::e<PhyxFloatDataType>(), PHYX_FLOAT_NULL);
#else
    valueBuffer = PhyxValueDataType(static_cast<PhyxFloatDataType>(M_E), PHYX_FLOAT_NULL);
#endif
    unitBuffer = "";
    pushVariable();
}

void PhyxCalculator::valueInt()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(PhyxNumeric::trunc(variableList[0]->value().real()),PHYX_FLOAT_NULL));

    pushVariables(1,0);
}

void PhyxCalculator::valueTrunc()
{
    if (!popVariables(1))
        return;

#ifndef Q_WS_S60
    PhyxValueDataType value(boost::math::trunc<PhyxFloatDataType>(variableList[0]->value().real()),PHYX_FLOAT_NULL);
#else
    PhyxValueDataType value(static_cast<PhyxFloatDataType>(variableList[0]->toInt()),PHYX_FLOAT_NULL);
#endif
    variableList[0]->setValue(value);

    pushVariables(1,0);
}

void PhyxCalculator::valueFloor()
{
    if (!popVariables(1))
        return;


    variableList[0]->setValue(PhyxValueDataType(floor(variableList[0]->value().real()),PHYX_FLOAT_NULL));

    pushVariables(1,0);
}

void PhyxCalculator::valueRound()
{
    if (!popVariables(1))
        return;

    // The original Delphi Round uses nearest-even rounding at exact halves.
    // Do this explicitly so the result does not depend on the process FPU mode.
    const PhyxFloatDataType input = variableList[0]->value().real();
    const PhyxFloatDataType lower = PhyxNumeric::floor(input);
    const PhyxFloatDataType fraction = input - lower;
    const bool roundUp = fraction > PHYX_FLOAT_ONE / PHYX_FLOAT_TWO ||
        (fraction == PHYX_FLOAT_ONE / PHYX_FLOAT_TWO && PhyxNumeric::fmod(lower, PHYX_FLOAT_TWO) != PHYX_FLOAT_NULL);
    const PhyxValueDataType value(roundUp ? lower + PHYX_FLOAT_ONE : lower, PHYX_FLOAT_NULL);
    variableList[0]->setValue(value);

    pushVariables(1,0);
}

void PhyxCalculator::valueCeil()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(ceil(variableList[0]->value().real()),PHYX_FLOAT_NULL));

    pushVariables(1,0);
}

void PhyxCalculator::valueSign()
{
    if (!popVariables(1))
        return;

    if (variableList[0]->value().real() > PHYX_FLOAT_NULL)
    {
        variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_ONE,PHYX_FLOAT_NULL));
    }
    else if (variableList[0]->value().real() == PHYX_FLOAT_NULL)
    {
        variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_NULL,PHYX_FLOAT_NULL));
    }
    else
    {
        variableList[0]->setValue(PhyxValueDataType(-PHYX_FLOAT_ONE,PHYX_FLOAT_NULL));
    }

    variableList[0]->setUnit(new PhyxCompoundUnit(this));
    pushVariables(1,0);
}

void PhyxCalculator::valueHeaviside()
{
    if (!popVariables(1))
        return;

    if (variableList[0]->value().real() >= PHYX_FLOAT_NULL)
        variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_ONE,PHYX_FLOAT_NULL));
    else
        variableList[0]->setValue(PhyxValueDataType(PHYX_FLOAT_NULL,PHYX_FLOAT_NULL));

    variableList[0]->setUnit(new PhyxCompoundUnit(this));
    pushVariables(1,0);
}

namespace {
PhyxFloatDataType uniformExtended()
{
    return boost::multiprecision::ldexp(
        PhyxFloatDataType(QRandomGenerator::global()->generate64()), -64);
}
}

void PhyxCalculator::valueRand()
{
    valueBuffer = PhyxValueDataType(uniformExtended(), PHYX_FLOAT_NULL);
    unitBuffer = "";
    pushVariable();
}

void PhyxCalculator::valueRandint()
{
    if (!popVariables(1))
        return;

    PhyxIntegerDataType max = variableList[0]->toInt();
    valueBuffer = PhyxNumeric::floor(PhyxFloatDataType(max) * uniformExtended());
    if (max > 0 && valueBuffer.real() >= static_cast<PhyxFloatDataType>(max))
        valueBuffer = PhyxFloatDataType(max - 1);
    unitBuffer = "";
    pushVariable();

    pushVariables(0,1);
}

void PhyxCalculator::valueRandg()
{
    if (!popVariables(2))
        return;

    PhyxFloatDataType mean, standard;
    mean = variableList[0]->value().real();
    standard = variableList[1]->value().real();

    if (standard < PHYX_FLOAT_NULL || !PhyxNumeric::isfinite(mean) || !PhyxNumeric::isfinite(standard))
    {
        pushVariables(0,2);
        raiseException(ValueOutOfRangeError);
        return;
    }
    PhyxFloatDataType uniform;
    do { uniform = uniformExtended(); } while (uniform == PHYX_FLOAT_NULL);
    const PhyxFloatDataType angle = PHYX_FLOAT_TWO
        * boost::math::constants::pi<PhyxFloatDataType>() * uniformExtended();
    const PhyxFloatDataType normal = sqrt(-PHYX_FLOAT_TWO * log(uniform)) * cos(angle);
    variableList[0]->setValue(PhyxValueDataType(mean + standard * normal, PHYX_FLOAT_NULL));

    pushVariables(1,1);
}

void PhyxCalculator::valueFaculty()
{
    if (!popVariables(1))
        return;

    PhyxFloatDataType value = PHYX_FLOAT_ONE;
    PhyxIntegerDataType n = variableList[0]->toInt();

    for (PhyxIntegerDataType i = 2; i <= n; i++)
    {
        value *= static_cast<PhyxFloatDataType>(i);
        if (!PhyxNumeric::isfinite(value))
        {
            pushVariables(0,1);
            raiseException(ValueOutOfRangeError);
            return;
        }
    }

    variableList[0]->setValue(PhyxValueDataType(value,PHYX_FLOAT_NULL));

    pushVariables(1,0);
}

void PhyxCalculator::valueBcd()
{
    if (!popVariables(1))
        return;

    PhyxIntegerDataType digits = variableList[0]->toInt();
    while (digits != 0)
    {
        if ((digits & 0xf) > 9)
        {
            pushVariables(0,1);
            raiseException(ValueOutOfRangeError);
            return;
        }
        digits >>= 4;
    }
    variableList[0]->setValue(PhyxValueDataType(static_cast<PhyxFloatDataType>(bcdToLongInt(variableList[0]->toInt())),PHYX_FLOAT_NULL));

    pushVariables(1,0);
}

void PhyxCalculator::valueToBcd()
{
    if (!popVariables(1))
        return;

    // Preflight the decimal digits before the legacy helper shifts them into
    // nibbles. Too many digits must not shift past the integer width or sign bit.
    PhyxIntegerDataType remaining = variableList[0]->toInt();
    PhyxIntegerDataType place = 1;
    PhyxIntegerDataType packed = 0;
    const PhyxIntegerDataType maximum = std::numeric_limits<PhyxIntegerDataType>::max();
    while (remaining != 0)
    {
        const PhyxIntegerDataType digit = remaining % 10;
        if (digit > (maximum - packed) / place)
        {
            pushVariables(0,1);
            raiseException(ValueOutOfRangeError);
            return;
        }
        packed += digit * place;
        remaining /= 10;
        if (remaining != 0)
        {
            if (place > maximum / 16)
            {
                pushVariables(0,1);
                raiseException(ValueOutOfRangeError);
                return;
            }
            place *= 16;
        }
    }
    variableList[0]->setValue(PhyxValueDataType(static_cast<PhyxFloatDataType>(longIntToBcd(variableList[0]->toInt())),PHYX_FLOAT_NULL));

    pushVariables(1,0);
}

void PhyxCalculator::valueAns()
{
    parameterBuffer = "#";
    variableLoad();
}

void PhyxCalculator::valueGcd()
{
    if (!popVariables(2))
        return;

    if (variableList[0]->toInt() == std::numeric_limits<PhyxIntegerDataType>::min()
            || variableList[1]->toInt() == std::numeric_limits<PhyxIntegerDataType>::min())
    {
        pushVariables(0,2);
        raiseException(ValueOutOfRangeError);
        return;
    }
    PhyxIntegerDataType x = abs(variableList[0]->toInt());
    PhyxIntegerDataType y = abs(variableList[1]->toInt());

    variableList[0]->setValue(PhyxValueDataType(static_cast<PhyxFloatDataType>(gcd(x,y)), PHYX_FLOAT_NULL));

    pushVariables(1,1);
}

void PhyxCalculator::valueLcm()
{
    if (!popVariables(2))
        return;

    if (variableList[0]->toInt() == std::numeric_limits<PhyxIntegerDataType>::min()
            || variableList[1]->toInt() == std::numeric_limits<PhyxIntegerDataType>::min())
    {
        pushVariables(0,2);
        raiseException(ValueOutOfRangeError);
        return;
    }
    PhyxIntegerDataType x = abs(variableList[0]->toInt());
    PhyxIntegerDataType y = abs(variableList[1]->toInt());

    if (x != 0 && y != 0 && x / gcd(x,y) > std::numeric_limits<PhyxIntegerDataType>::max() / y)
    {
        pushVariables(0,2);
        raiseException(ValueOutOfRangeError);
        return;
    }
    variableList[0]->setValue(PhyxValueDataType(static_cast<PhyxFloatDataType>(lcm(x,y)), PHYX_FLOAT_NULL));

    pushVariables(1,1);
}

void PhyxCalculator::complexReal()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(real(variableList[0]->value()),PHYX_FLOAT_NULL));

    pushVariables(1,0);
}

void PhyxCalculator::complexImag()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(imag(variableList[0]->value()),PHYX_FLOAT_NULL));

    pushVariables(1,0);
}

void PhyxCalculator::complexArg()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(arg(variableList[0]->value()),PHYX_FLOAT_NULL));
    variableList[0]->setUnit(new PhyxCompoundUnit(this));

    pushVariables(1,0);
}

void PhyxCalculator::complexNorm()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(PhyxValueDataType(norm(variableList[0]->value()),PHYX_FLOAT_NULL));
    variableList[0]->unit()->raise(PHYX_FLOAT_TWO);

    pushVariables(1,0);
}

void PhyxCalculator::complexConj()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(conj(variableList[0]->value()));

    pushVariables(1,0);
}

void PhyxCalculator::complexPolar()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(PhyxNumeric::polar(variableList[0]->value().real(), variableList[1]->value().real()));

    pushVariables(1,1);
}

void PhyxCalculator::logicAnd()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(variableList[0]->value().real() && variableList[1]->value().real());

    pushVariables(1,1);
}

void PhyxCalculator::logicOr()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(variableList[0]->value().real() || variableList[1]->value().real());

    pushVariables(1,1);
}

void PhyxCalculator::logicNand()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(!(variableList[0]->value().real() && variableList[1]->value().real()));

    pushVariables(1,1);
}

void PhyxCalculator::logicNor()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(!(variableList[0]->value().real() || variableList[1]->value().real()));

    pushVariables(1,1);
}

void PhyxCalculator::logicXand()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue((variableList[0]->value().real() && variableList[1]->value().real())
                        || (!variableList[0]->value().real() && !variableList[1]->value().real()));

    pushVariables(1,1);
}

void PhyxCalculator::logicXor()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue((variableList[0]->value().real() && !variableList[1]->value().real())
                        || (!variableList[0]->value().real() && variableList[1]->value().real()));

    pushVariables(1,1);
}

void PhyxCalculator::logicNot()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(!variableList[0]->value().real());

    pushVariables(1,0);
}

void PhyxCalculator::logicEqual()
{
    if (!popVariables(2))
        return;

    const bool convertible = variableList[0]->unit()->isConvertible(variableList[1]->unit());
    if (convertible)
        variableList[0]->unit()->compoundsEqualize(variableList[1]->unit());
    variableList[2] = new PhyxVariable(this);
    variableList[2]->setValue(convertible && variableList[0]->value() == variableList[1]->value());
    variableStack.push(variableList[2]);

    pushVariables(0,2);
}

void PhyxCalculator::logicNotEqual()
{
    if (!popVariables(2))
        return;

    const bool convertible = variableList[0]->unit()->isConvertible(variableList[1]->unit());
    if (convertible)
        variableList[0]->unit()->compoundsEqualize(variableList[1]->unit());
    variableList[2] = new PhyxVariable(this);
    variableList[2]->setValue(!convertible || variableList[0]->value() != variableList[1]->value());
    variableStack.push(variableList[2]);

    pushVariables(0,2);
}

void PhyxCalculator::logicGreater()
{
    if (!popVariables(2))
        return;

    variableList[2] = new PhyxVariable(this);
    variableList[2]->setValue(variableList[0]->value().real() > variableList[1]->value().real());
    variableStack.push(variableList[2]);

    pushVariables(0,2);
}

void PhyxCalculator::logicGreaterOrEqual()
{
    if (!popVariables(2))
        return;

    variableList[2] = new PhyxVariable(this);
    variableList[2]->setValue(variableList[0]->value().real() >= variableList[1]->value().real());
    variableStack.push(variableList[2]);

    pushVariables(0,2);
}

void PhyxCalculator::logicSmaller()
{
    if (!popVariables(2))
        return;

    variableList[2] = new PhyxVariable(this);
    variableList[2]->setValue(variableList[0]->value().real() < variableList[1]->value().real());
    variableStack.push(variableList[2]);

    pushVariables(0,2);
}

void PhyxCalculator::logicSmallerOrEqual()
{
    if (!popVariables(2))
        return;

    variableList[2] = new PhyxVariable(this);
    variableList[2]->setValue(variableList[0]->value().real() <= variableList[1]->value().real());
    variableStack.push(variableList[2]);

    pushVariables(0,2);
}

void PhyxCalculator::bitAnd()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(variableList[0]->toInt() & variableList[1]->toInt());

    pushVariables(1,1);
}

void PhyxCalculator::bitOr()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(variableList[0]->toInt() | variableList[1]->toInt());

    pushVariables(1,1);
}

void PhyxCalculator::bitXor()
{
    if (!popVariables(2))
        return;

    variableList[0]->setValue(variableList[0]->toInt() ^ variableList[1]->toInt());

    pushVariables(1,1);
}

void PhyxCalculator::bitInv()
{
    if (!popVariables(1))
        return;

    variableList[0]->setValue(~variableList[0]->toInt());

    pushVariables(1,0);
}

void PhyxCalculator::bitShiftLeft()
{
    if (!popVariables(2))
        return;

    const PhyxIntegerDataType shift = variableList[1]->toInt();
    typedef std::make_unsigned<PhyxIntegerDataType>::type UnsignedInteger;
    if (shift < 0 || shift >= std::numeric_limits<UnsignedInteger>::digits)
    {
        pushVariables(0,2);
        raiseException(ValueOutOfRangeError);
        return;
    }
    variableList[0]->setValue(static_cast<PhyxIntegerDataType>(static_cast<UnsignedInteger>(variableList[0]->toInt()) << shift));

    pushVariables(1,1);
}

void PhyxCalculator::bitShiftRight()
{
    if (!popVariables(2))
        return;

    const PhyxIntegerDataType shift = variableList[1]->toInt();
    if (shift < 0 || shift >= std::numeric_limits<PhyxIntegerDataType>::digits + 1)
    {
        pushVariables(0,2);
        raiseException(ValueOutOfRangeError);
        return;
    }
    variableList[0]->setValue(variableList[0]->toInt() >> shift);

    pushVariables(1,1);
}

void PhyxCalculator::conditionIfElse()
{
    if (!popVariables(3))
        return;

    if (variableList[0]->toInt())
    {
        variableStack.push(variableList[1]);
        variableList[2]->deleteLater();
    }
    else
    {
        variableStack.push(variableList[2]);
        variableList[1]->deleteLater();
    }

    variableList[0]->deleteLater();
}

void PhyxCalculator::unitCheckDimensionless()
{
    if (!popVariables(1))
        return;

    if (!variableList[0]->unit()->isDimensionlessUnit())
        raiseException(UnitNotDimensionlessError);
    else
        variableList[0]->unit()->simplify();

    pushVariables(1,0);
}

void PhyxCalculator::unitCheckDimensionless2()
{
    if (!popVariables(2))
        return;

    if (!variableList[0]->unit()->isDimensionlessUnit() || !variableList[1]->unit()->isDimensionlessUnit())
        raiseException(UnitNotDimensionlessError);
    else
    {
        variableList[0]->unit()->simplify();
        variableList[1]->unit()->simplify();
    }

    pushVariables(2,0);
}

void PhyxCalculator::unitCheckDimensionless2th()
{
    if (!popVariables(2))
        return;

    if (!variableList[0]->unit()->isDimensionlessUnit())
        raiseException(UnitNotDimensionlessError);
    else
        variableList[0]->unit()->simplify();

    pushVariables(2,0);
}

void PhyxCalculator::unitCheckDimensionless3th()
{
    if (!popVariables(3))
        return;

    if (!variableList[0]->unit()->isDimensionlessUnit())
        raiseException(UnitNotDimensionlessError);
    else
        variableList[0]->unit()->simplify();

    pushVariables(3,0);
}

void PhyxCalculator::unitCheckConvertible()
{
    if (!popVariables(2))
        return;

    if (!variableList[0]->unit()->isConvertible(variableList[1]->unit()))
        raiseException(UnitsNotConvertibleError);
    else
        variableList[0]->unit()->compoundsEqualize(variableList[1]->unit());

    pushVariables(2,0);
}

void PhyxCalculator::conversionExpressionTarget()
{
    m_conversionUnitTarget = false;
}

void PhyxCalculator::conversionUnitTarget()
{
    m_conversionUnitTarget = true;
}

void PhyxCalculator::outputBaseUnits()
{
    m_baseUnitOutput = true;
    outputVariable();
}

void PhyxCalculator::attachUnit()
{
    if (!popVariables(2))
        return;
    if (!variableList[0]->unit()->isDimensionlessUnit())
    {
        pushVariables(0, 2);
        raiseException(UnitNotDimensionlessError);
        return;
    }
    variableList[0]->unit()->simplify();
    const PhyxValueDataType scale = variableList[1]->value();
    // Attach the complete suffix to the coefficient. Multiplying a 1 degree C
    // quantity here would incorrectly apply its affine offset before attachment.
    PhyxCompoundUnit::copyCompoundUnit(variableList[1]->unit(), variableList[0]->unit());
    variableList[0]->setValue(variableList[0]->value() * scale);
    variableList[0]->literalUnit = true;
    variableList[0]->literalPrefixScale = scale.real();
    pushVariables(1, 1);
}

void PhyxCalculator::normalizeQuantity()
{
    if (!popVariables(1))
        return;
    variableList[0]->unit()->simplify();
    variableList[0]->literalUnit = false;
    pushVariables(1,0);
}

void PhyxCalculator::reciprocalUnit()
{
    if (!popVariables(1))
        return;
    variableList[0]->unit()->raise(-PHYX_FLOAT_ONE);
    if (variableList[0]->value() == PhyxValueDataType())
    {
        pushVariables(0, 1);
        raiseException(DivisionByZeroError);
        return;
    }
    variableList[0]->setValue(PHYX_FLOAT_ONE / variableList[0]->value());
    pushVariables(1, 0);
}

void PhyxCalculator::pushDummyPrefix()
{
    const auto prefix = unitSystem->prefix(prefixBuffer, "si");
    if (prefixBuffer.isEmpty() || prefix.unitGroup.isEmpty())
    {
        raiseException(PrefixError);
        return;
    }
    valueBuffer = prefix.value;
    prefixBuffer.clear();
    unitBuffer.clear();
    pushVariable();
}

void PhyxCalculator::unitConvert()
{
    if (!popVariables(2))
        return;

    const bool matchingDimensions = variableList[0]->unit()->isConvertible(variableList[1]->unit());
    // Original konv_ou requires the target's affine dimension to match.
    // Ordinary targets use konv_u/konv_f: divide both values and dimensions.
    if (!matchingDimensions)
        for (const auto &component : variableList[1]->unit()->compounds())
            if (component.power != PHYX_FLOAT_NULL && component.unit->offset() != PHYX_FLOAT_NULL)
            {
                pushVariables(0,2);
                raiseException(UnitsNotConvertibleError);
                return;
            }
    if (variableList[1]->value() == PhyxValueDataType(PHYX_FLOAT_NULL, PHYX_FLOAT_NULL))
    {
        pushVariables(0,2);
        raiseException(DivisionByZeroError);
        return;
    }

    if (!m_conversionUnitTarget)
    {
        static const QRegularExpression atom("^(?:[A-Za-z_][A-Za-z_0-9]*|(?:[0-9]+(?:[.,][0-9]+)?|[.,][0-9]+)(?:[eE][+-]?[0-9]+)?)$");
        bool grouped = parameterBuffer.startsWith('(') && parameterBuffer.endsWith(')');
        int depth = 0;
        for (int i = 0; grouped && i < parameterBuffer.size() - 1; ++i)
        {
            if (parameterBuffer.at(i) == '(') ++depth;
            if (parameterBuffer.at(i) == ')' && --depth == 0) grouped = false;
        }
        parameterBuffer = (grouped || atom.match(parameterBuffer).hasMatch())
            ? "*" + parameterBuffer : "*(" + parameterBuffer + ")";
    }
    m_conversionOutput = true;

    PhyxVariable *physicalResult = new PhyxVariable(this);
    PhyxVariable::copyVariable(variableList[0], physicalResult);
    if (matchingDimensions)
        variableList[0]->convertUnit(variableList[1]->unit());
    else
    {
        variableList[0]->unit()->simplify();
        variableList[1]->unit()->simplify();
        variableList[0]->unit()->divide(variableList[1]->unit());
        const QString correction = compoundUnitToString(variableList[0]->unit(), decimalSeparator());
        if (m_conversionUnitTarget)
            // CalcUnit.pas 875-879: target*1<correction>. The literal 1 also
            // prevents the unit denominator from absorbing the next product.
            parameterBuffer += "*1" + correction;
        else
            parameterBuffer = "*(1" + correction + ")" + parameterBuffer;
    }
    variableList[0]->setValue(variableList[0]->value() / variableList[1]->value());

    pushVariables(1,1);
    if (!m_error)
        variableManager->addVariable("#", physicalResult);
    else
        physicalResult->deleteLater();
}

void PhyxCalculator::unitMul()
{
    if (!popVariables(2))
        return;

    variableList[0]->unit()->multiply(variableList[1]->unit());

    pushVariables(2,0);
}

void PhyxCalculator::unitDiv()
{
    if (!popVariables(2))
        return;

    variableList[0]->unit()->divide(variableList[1]->unit());

    pushVariables(2,0);
}

void PhyxCalculator::unitPow()
{
    if (!popVariables(2))
        return;

    if (variableList[1]->isComplex() && !variableList[0]->unit()->isDimensionlessUnit())
    {
        pushVariables(0,2);
        raiseException(ValueComplexError);
        return;
    }
    foreach (PhyxCompoundUnit::PhyxCompound compound, variableList[0]->unit()->compounds())
    {
        if (compound.power != PHYX_FLOAT_NULL && compound.unit->offset() != PHYX_FLOAT_NULL)
        {
            variableList[0]->literalUnit = false;
            break;
        }
    }
    variableList[0]->unit()->raise(variableList[1]->value().real());

    pushVariables(2,0);
}

void PhyxCalculator::unitRoot()
{
    if (!popVariables(2))
        return;

    if (!variableList[0]->unit()->isDimensionlessUnit())
    {
        pushVariables(0,2);
        raiseException(UnitNotDimensionlessError);
        return;
    }
    variableList[0]->unit()->simplify();
    if (variableList[0]->isComplex())
    {
        pushVariables(0,2);
        raiseException(ValueComplexError);
        return;
    }
    const PhyxFloatDataType degree = variableList[0]->value().real();
    if (degree == PHYX_FLOAT_NULL || !PhyxNumeric::isfinite(degree))
    {
        pushVariables(0,2);
        raiseException(degree == PHYX_FLOAT_NULL ? DivisionByZeroError : ValueOutOfRangeError);
        return;
    }
    variableList[1]->unit()->root(degree);
    PhyxCompoundUnit::copyCompoundUnit(variableList[1]->unit(), variableList[0]->unit());

    pushVariables(2,0);
}

void PhyxCalculator::unitSqrt()
{
    if (!popVariables(1))
        return;

    variableList[0]->unit()->root(PHYX_FLOAT_TWO);

    pushVariables(1,0);
}

void PhyxCalculator::unitClear()
{
    if (!popVariables(1))
        return;

    variableList[0]->setUnit(new PhyxCompoundUnit(this));

    pushVariables(1,0);
}

void PhyxCalculator::unitToBaseValue()
{
    if (!popVariables(1))
        return;

    variableList[0]->unit()->simplify();
    pushVariables(1,0);
    unitClear();
}

void PhyxCalculator::unitAdd()
{
    if (variableStack.isEmpty())        // <- base unit
    {
        unitSystem->addBaseUnit(stringBuffer, PhyxUnit::UnitFlags(), unitGroupBuffer, definitionPrefixBuffer);
    }
    else
    {
        if (variableStack.size() == 2)
        {
            if (!popVariables(2))
                return;
        }
        else if (variableStack.size() == 1)
        {
            variableList[1] = NULL;
            if (!popVariables(1))
                return;
        }
        else
        {
            raiseException(ProgramError);
            return;
        }

        variableList[0]->unit()->simplify();

        PhyxUnit *unit = new PhyxUnit();
        unit->setPowers(variableList[0]->unit()->powers());
        unit->setUnitGroup(unitGroupBuffer);
        unit->setPreferedPrefix(definitionPrefixBuffer);
        unit->setSymbol(stringBuffer);
        unit->setFlags(PhyxUnit::UnitFlags());
        // A preferred prefix changes the display unit. Its physical size
        // stays the one specified for the unprefixed derived symbol.
        // In the older @group@prefix form the RHS already includes the prefix.
        const auto scale = shortDefinitionPrefix
            ? unitSystem->prefix(definitionPrefixBuffer, unitGroupBuffer).value : PHYX_FLOAT_ONE;
        unit->setScaleFactor(variableList[0]->value().real() * scale);
        if (variableList[1] != NULL)
            unit->setOffset(variableList[1]->value().real());

        unitSystem->addDerivedUnit(unit);

        if (variableList[1] != NULL)
            pushVariables(0,2);
        else
            pushVariables(0,1);
    }

    stringBuffer.clear();
    unitGroupBuffer.clear();
    prefixBuffer.clear();
    definitionPrefixBuffer.clear();
    shortDefinitionPrefix = false;
    clearFlags();
}

void PhyxCalculator::variableAdd()
{
    if (!popVariables(1))
        return;

    variableManager->addVariable(stringBuffer, variableList[0]);
    stringBuffer.clear();
}

void PhyxCalculator::variableRemove()
{
    // TInterpreter.get looks up variables before units with the same name.
    const QString symbol = stringBuffer;
    stringBuffer.clear();
    if (variableManager->containsVariable(symbol))
        variableManager->removeVariable(symbol);
    else if (unitSystem->units().contains(symbol))
        unitSystem->removeUnit(symbol);
    else
        raiseException(SyntaxError);
}

void PhyxCalculator::variableLoad()
{
    PhyxVariable *value = variableManager->getVariable(parameterBuffer);
    if (!value)
    {
        raiseException(SyntaxError);
        return;
    }
    variableStack.push(value);
    nameBuffer = parameterBuffer;
}

void PhyxCalculator::variablePreInc()
{
    valuePush1();
    valueAdd();
    valueCopy();

    stringBuffer = nameBuffer;
    variableAdd();
}

void PhyxCalculator::variablePreDec()
{
    valuePush1();
    valueSub();
    valueCopy();

    stringBuffer = nameBuffer;
    variableAdd();
}

void PhyxCalculator::variablePostInc()
{
    valueCopy();
    valuePush1();
    valueAdd();

    stringBuffer = nameBuffer;
    variableAdd();
}

void PhyxCalculator::variablePostDec()
{
    valueCopy();
    valuePush1();
    valueSub();

    stringBuffer = nameBuffer;
    variableAdd();
}

void PhyxCalculator::constantAdd()
{
    if (!popVariables(1))
        return;

    variableManager->addConstant(stringBuffer, variableList[0]);
    stringBuffer.clear();
}

void PhyxCalculator::constantRemove()
{
    variableManager->removeConstant(parameterBuffer);
}

void PhyxCalculator::constantLoad()
{
    variableStack.push(variableManager->getConstant(parameterBuffer));
    nameBuffer = parameterBuffer;
}

void PhyxCalculator::listAddStart()
{
    listModeActive = true;
    listModeType = ListAddType;
}

void PhyxCalculator::listSubStart()
{
    listModeActive = true;
    listModeType = ListSubType;
}

void PhyxCalculator::listMulStart()
{
    listModeActive = true;
    listModeType = ListMulType;
}

void PhyxCalculator::listDivStart()
{
    listModeActive = true;
    listModeType = ListDivType;
}

void PhyxCalculator::listModStart()
{
    listModeActive = true;
    listModeType = ListModType;
}

void PhyxCalculator::listPowStart()
{
    listModeActive = true;
    listModeType = ListPowType;
}

void PhyxCalculator::listBOrStart()
{
    listModeActive = true;
    listModeType = ListBOrType;
}

void PhyxCalculator::listBAndStart()
{
    listModeActive = true;
    listModeType = ListBAndType;
}

void PhyxCalculator::listBXorStart()
{
    listModeActive = true;
    listModeType = ListBXorType;
}

void PhyxCalculator::listXandStart()
{
    listModeActive = true;
    listModeType = ListXandType;
}

void PhyxCalculator::listAndStart()
{
    listModeActive = true;
    listModeType = ListAndType;
}

void PhyxCalculator::listNandStart()
{
    listModeActive = true;
    listModeType = ListNandType;
}

void PhyxCalculator::listXorStart()
{
    listModeActive = true;
    listModeType = ListXorType;
}

void PhyxCalculator::listOrStart()
{
    listModeActive = true;
    listModeType = ListOrType;
}

void PhyxCalculator::listNorStart()
{
    listModeActive = true;
    listModeType = ListNorType;
}

void PhyxCalculator::listValueSave()
{
    stringBuffer = tr("current result");
    variableAdd();
}

void PhyxCalculator::listValueLoad()
{
    parameterBuffer = tr("current result");
    variableLoad();
}

void PhyxCalculator::listValueSwap()
{
    if (!popVariables(2))
        return;

    variableList[2]=variableList[0];
    variableList[0]=variableList[1];
    variableList[1]=variableList[2];

    pushVariables(2,0);
}

void PhyxCalculator::listEnd()
{
    listModeActive = false;
    variableManager->removeVariable(tr("current result"));
}

bool PhyxCalculator::executeFunction(QString expression, QStringList parameters, bool verifyOnly = false)
{
    const QString callerExpression = m_expression;
    const QList<int> callerWhitespace = expressionWhitespaceList;
    QStringList newVariables;   //lists where all temporary variables are stores
    QList<PhyxVariable*> oldVariables;
    bool success;

    //prevent gui from updating while function is running
    noGuiUpdate = true;

    //push function parameters to stack
    for (int i = 0; i < parameters.size(); i++)
    {
        QString parameterName = parameters.at(i);

        //if variable with same name is defined, temporarily change value
        if (variableManager->containsVariable(parameterName))
        {
            newVariables.append(parameterName);
            oldVariables.append(variableManager->getVariable(parameterName));
        }
        variableManager->addVariable(parameterName, variableStack.pop());
    }

    noGuiUpdate = false;

    //execute function
    QList<int> whiteSpaceList;
    m_expression = removeWhitespace(expression, &whiteSpaceList);
    setUnitSyntaxContext(whiteSpaceList);

    // Temporary parameters enter and leave the grammar on every sample.
    // Reuse a parsed body only with exactly the same active symbol names.
    const QStringList activeNames = variableManager->variables()->keys();
    const QString cacheKey = expression + QChar(0) + activeNames.join(QChar(0));
    if (expressionCacheMap.contains(cacheKey))
    {
        if (!verifyOnly)
            success = this->evaluate(expressionCacheMap.value(cacheKey), whiteSpaceList);
        else
            success = true;
    }
    else
    {
        success = earleyParser->parseWord(m_expression) && !earleyParser->hasAmbiguousUnits();
        if (success && hasAmbiguousArgumentCommas(m_expression))
        {
            success = false;
            raiseException(AmbiguousExpressionError);
        }
        if (success)
        {
            if (!verifyOnly)
            {
                QList<EarleyTreeItem> earleyTree = earleyParser->getTree();                     //get a earley tree for the function
                if (expressionCacheMap.size() >= 256)
                    expressionCacheMap.clear();
                expressionCacheMap.insert(cacheKey, earleyTreeToCacheItem(earleyTree, m_expression));
                success = this->evaluate(earleyTree, m_expression, whiteSpaceList);
            }
        }
    }

    if (!success && !m_error)
    {
        raiseException(SyntaxError);
    }

    noGuiUpdate = true;

    //clear temporary variables
    for (int i = 0; i < parameters.size(); i++)
    {
        if (!newVariables.contains(parameters.at(i)))
            variableManager->removeVariable(parameters.at(i));
    }

    //rename temporary renamed variables back
    for (int i = 0; i < newVariables.count(); i++)
        variableManager->addVariable(newVariables.at(i), oldVariables[i]);

    //gui should update again
    noGuiUpdate = false;

    // Cached function evaluation does not parse the function body, while its
    // first call does. Restore both halves of the incremental parser state.
    m_expression = callerExpression;
    setUnitSyntaxContext(callerWhitespace);
    expressionIsParsable = earleyParser->parseWord(callerExpression);

    return success;
}

void PhyxCalculator::functionAdd()
{
    int clipIndex = parameterBuffer.indexOf("(");
    //int equalIndex = parameterBuffer.indexOf("=");
    QString functionName = parameterBuffer.left(clipIndex);
    QString functionExpression = expressionBuffer;//parameterBuffer.mid(equalIndex+1);
    QStringList functionParameters;
    while (!functionParameterStack.isEmpty())
    {
        functionParameters.append(functionParameterStack.pop());
        valueBuffer = PhyxValueDataType(PHYX_FLOAT_ONE, PHYX_FLOAT_NULL);
        pushVariable();     //for each parameter push 1 to stack for verifying the syntax of the expression
    }

    if (executeFunction(functionExpression, functionParameters, true))
        variableManager->addFunction(functionName, functionExpression, functionParameters);
}

void PhyxCalculator::functionRemove()
{
    int clipIndex = parameterBuffer.indexOf("(");
    QString functionName = parameterBuffer.left(clipIndex);
    variableManager->removeFunction(functionName);
}

void PhyxCalculator::functionRun()
{
    //int clipIndex = parameterBuffer.indexOf("(");
    QString functionName;//= parameterBuffer.left(clipIndex);
    QStringList functionList = functions();
    functionList.sort();

    for (int i = functionList.size()-1; i >= 0; i--)
    {
        if (parameterBuffer.indexOf(functionList.at(i)) == 0)
        {
            functionName = functionList.at(i);
            break;
        }
    }

    PhyxVariableManager::PhyxFunction *function = variableManager->getFunction(functionName);
    if (!function || stackLevel > 64 || variableStack.size() < function->parameterCount())
    {
        raiseException(SyntaxError);
        return;
    }
    executeFunction(function->expression, function->parameters);
}

void PhyxCalculator::bufferUnit()
{
    //get the unit
    unitBuffer = parameterBuffer;
}

void PhyxCalculator::bufferValue()
{
    // Only a parsed numeric token changes the automatic output separator.
    // Function argument commas, quoted names and comments never reach here.
    if (parameterBuffer.contains(','))
        m_lastDecimalSeparator = ',';
    else if (parameterBuffer.contains('.'))
        m_lastDecimalSeparator = '.';
    valueBuffer = stringToComplex(parameterBuffer);
    if (!PhyxNumeric::isfinite(valueBuffer.real()) || !PhyxNumeric::isfinite(valueBuffer.imag()))
        raiseException(ValueOutOfRangeError);
}

void PhyxCalculator::bufferHex()
{
    bool ok = false;
    valueBuffer = PhyxValueDataType(static_cast<PhyxFloatDataType>(hexToLongInt(parameterBuffer, &ok)),PHYX_FLOAT_NULL);
    if (!ok)
        raiseException(ValueOutOfRangeError);
}

void PhyxCalculator::bufferOct()
{
    bool ok = false;
    valueBuffer = PhyxValueDataType(static_cast<PhyxFloatDataType>(octToLongInt(parameterBuffer, &ok)),PHYX_FLOAT_NULL);
    if (!ok)
        raiseException(ValueOutOfRangeError);
}

void PhyxCalculator::bufferBin()
{
    bool ok = false;
    valueBuffer = PhyxValueDataType(static_cast<PhyxFloatDataType>(binToLongInt(parameterBuffer, &ok)),PHYX_FLOAT_NULL);
    if (!ok)
        raiseException(ValueOutOfRangeError);
}

namespace {
int originalRadix(const QString &suffix)
{
    const QString lower = suffix.toLower();
    if (lower == "b") return 2;
    if (lower == "o") return 8;
    if (lower == "h") return 16;
    bool ok = false;
    const int base = suffix.toInt(&ok);
    return ok && base >= 2 && base <= 36 ? base : 0;
}

QString originalRadixString(PhyxFloatDataType value, int base, QChar separator, bool uppercase)
{
    const QString alphabet = uppercase ? "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
                                       : "0123456789abcdefghijklmnopqrstuvwxyz";
    const bool negative = value < 0;
    value = PhyxNumeric::fabs(value);
    PhyxFloatDataType integer = PhyxNumeric::floor(value);
    PhyxFloatDataType fraction = value - integer;
    QString result;
    do {
        const int digit = static_cast<int>(PhyxNumeric::fmod(integer, base));
        result.prepend(alphabet.at(digit));
        integer = PhyxNumeric::floor(integer / base);
    } while (integer > 0);

    if (fraction > 0) {
        result += separator;
        // Retain small values instead of truncating everything below 1e-17.
        // Enough leading places for the native type, then its significant digits.
        const int significant = static_cast<int>(PhyxNumeric::ceil(
            std::numeric_limits<PhyxFloatDataType>::digits * PhyxNumeric::log(2.0) / PhyxNumeric::log(base))) + 1;
        int emittedSignificant = 0;
        const int maximum = std::numeric_limits<PhyxFloatDataType>::digits
                          - std::numeric_limits<PhyxFloatDataType>::min_exponent + significant;
        for (int i = 0; fraction > 0 && i < maximum && emittedSignificant < significant; ++i) {
            fraction *= base;
            int digit = static_cast<int>(PhyxNumeric::floor(fraction));
            digit = std::min(digit, base - 1);
            result += alphabet.at(digit);
            fraction -= digit;
            if (digit || emittedSignificant) ++emittedSignificant;
        }
    }
    return (negative ? "-" : "") + result;
}
}

void PhyxCalculator::bufferRadix()
{
    const int underscore = parameterBuffer.lastIndexOf('_');
    const int base = originalRadix(parameterBuffer.mid(underscore + 1));
    if (!base) {
        raiseException(InvalidRadixError);
        return;
    }
    PhyxFloatDataType value = 0;
    PhyxFloatDataType place = 1;
    bool fractional = false;
    for (const QChar character : parameterBuffer.left(underscore)) {
        if (character == '.' || character == ',') {
            m_lastDecimalSeparator = character;
            fractional = true;
            continue;
        }
        const int digit = character.isDigit() ? character.unicode() - '0'
                                             : character.toLower().unicode() - 'a' + 10;
        if (digit < 0 || digit >= base) {
            raiseException(InvalidRadixDigitError);
            return;
        }
        if (character.isLetter()) m_radixUppercase = character.isUpper();
        if (fractional) {
            place /= base;
            value += digit * place;
        } else {
            value = value * base + digit;
        }
        if (!PhyxNumeric::isfinite(value)) {
            raiseException(ValueOutOfRangeError);
            return;
        }
    }
    valueBuffer = PhyxValueDataType(value, PHYX_FLOAT_NULL);
}

void PhyxCalculator::outputRadix()
{
    const QString suffix = parameterBuffer;
    const int base = originalRadix(suffix);
    if (!base) {
        raiseException(InvalidRadixError);
        return;
    }
    if (!popVariables(1)) return;
    PhyxVariable *value = variableList[0];
    stringBuffer = originalRadixString(value->value().real(), base, decimalSeparator(),
                                       m_radixUppercase) + "_" + suffix + value->unit()->symbol();
    variableManager->addVariable("#", value);
    m_result = value;
    m_resultValue = value->value();
    m_resultUnit = value->unit()->symbol();
    outputString();
}

void PhyxCalculator::bufferHexString()
{
    if (!popVariables(1))
        return;

    stringBuffer = longIntToHex(static_cast<PhyxIntegerDataType>(variableList[0]->value().real()));

    pushVariables(0,1);
}

void PhyxCalculator::bufferOctString()
{
    if (!popVariables(1))
        return;

    stringBuffer = longIntToOct(static_cast<PhyxIntegerDataType>(variableList[0]->value().real()));

    pushVariables(0,1);
}

void PhyxCalculator::bufferBinString()
{
    if (!popVariables(1))
        return;

    stringBuffer = longIntToBin(static_cast<PhyxIntegerDataType>(variableList[0]->value().real()));

    pushVariables(0,1);
}

void PhyxCalculator::bufferPrefix()
{
    prefixBuffer = parameterBuffer;
}

void PhyxCalculator::bufferDefinitionPrefix()
{
    shortDefinitionPrefix = unitGroupBuffer.isEmpty();
    if (shortDefinitionPrefix)
        unitGroupBuffer = "si";
    definitionPrefixBuffer = prefixBuffer;
    prefixBuffer.clear();
    if (definitionPrefixBuffer.isEmpty() ||
        unitSystem->prefix(definitionPrefixBuffer, unitGroupBuffer).unitGroup.isEmpty())
        raiseException(PrefixError);
}

void PhyxCalculator::bufferString()
{
    stringBuffer = parameterBuffer;
    stringBuffer.remove('"');

    if (stringBuffer.isEmpty() || stringBuffer.at(0).isNumber())
        raiseException(StringNotValidError);
}

void PhyxCalculator::bufferExpression()
{
    expressionBuffer = parameterBuffer;
}

void PhyxCalculator::bufferUnitGroup()
{
    unitGroupBuffer = parameterBuffer;
}

void PhyxCalculator::pushVariable()
{
    //create new variable
    PhyxVariable *variable = new PhyxVariable(this);
    variable->unit()->setUnitSystem(unitSystem);
    variable->literalUnit = !unitBuffer.isEmpty();
    if (!unitBuffer.isEmpty())
        variable->setUnit(unitSystem->unit(unitBuffer));

    //handle units with prefered prefix (like kg)
    QString preferedPrefix;
    QString unitGroup;
    PhyxFloatDataType preferedPrefixValue = PHYX_FLOAT_ONE;
    if (!variable->unit()->isDimensionlessUnit())
    {
        preferedPrefix  = variable->unit()->compounds().first().unit->preferedPrefix();
        unitGroup       = variable->unit()->compounds().first().unit->unitGroup();
        if (!preferedPrefix.isEmpty())
            preferedPrefixValue = unitSystem->prefix(preferedPrefix, unitGroup).value;
    }

    if (!prefixBuffer.isEmpty())
    {
        PhyxUnitSystem::PhyxPrefix prefix = unitSystem->prefix(prefixBuffer, variable->unit()->unitGroup());
        if (!prefix.unitGroup.isEmpty())
        {
            PhyxValueDataType value = PhyxValueDataType(prefix.value, PHYX_FLOAT_NULL);

            value /= preferedPrefixValue;
            variable->literalPrefixScale = value.real();
            valueBuffer *= value;

            variable->setValue(valueBuffer);
        }
        else
        {
            raiseException(PrefixError);
        }
    }
    else
    {
        variable->literalPrefixScale = PHYX_FLOAT_ONE / preferedPrefixValue;
        variable->setValue(valueBuffer / PhyxValueDataType(preferedPrefixValue,PHYX_FLOAT_NULL));
    }

    //push it to the stack
    variableStack.push(variable);

    //cleanup
    valueBuffer = PHYX_FLOAT_ONE;
    unitBuffer.clear();
    prefixBuffer.clear();
}

void PhyxCalculator::pushFunctionParameter()
{
    functionParameterStack.push(stringBuffer);
}

void PhyxCalculator::setInputOnlyFlag()
{
    flagBuffer |= InputOnlyFlag;
}

void PhyxCalculator::outputVariable()
{
    if (stackLevel == 1)    //this function has only effect on lowest stack level
    {
        if (!variableStack.isEmpty())
        {
            if (!listModeActive)
            {
                if (!popVariables(1))
                    return;

                //set the special variable #
                variableManager->addVariable("#", variableList[0]);
                //if (m_result != NULL)   // delete old result
                //    delete m_result;
                m_resultValue = variableList[0]->value();
                m_resultUnit = variableList[0]->unit()->symbol();
                m_result = variableList[0];

                if (!noGuiUpdate)
                    emit outputResult();
            }
            else
            {
                listValueLoad();
                listValueSwap();
                if (listModeType == ListAddType)
                {
                    unitCheckConvertible();
                    if (m_error)
                        return;
                    valueAdd();
                }
                else if (listModeType == ListSubType)
                {
                    unitCheckConvertible();
                    if (m_error)
                        return;
                    valueSub();
                }
                else if (listModeType == ListMulType)
                {
                    unitMul();
                    valueMul();
                }
                else if (listModeType == ListDivType)
                {
                    unitDiv();
                    valueDiv();
                }
                else if (listModeType == ListModType)
                {
                    unitCheckDimensionless2();
                    if (m_error)
                        return;
                    valueCheckInteger2();
                    if (m_error)
                        return;
                    valueMod();
                }
                else if (listModeType == ListPowType)
                {
                    unitCheckDimensionless();
                    if (m_error)
                        return;
                    unitPow();
                    valuePow();
                }
                else
                {
                    unitCheckDimensionless2();
                    if (m_error)
                        return;
                    valueCheckInteger2();
                    if (m_error)
                        return;
                    if (listModeType == ListBAndType)
                        bitAnd();
                    else if (listModeType == ListBOrType)
                        bitOr();
                    else if (listModeType == ListBXorType)
                        bitXor();
                    else if (listModeType == ListXandType)
                        logicXand();
                    else if (listModeType == ListAndType)
                        logicAnd();
                    else if (listModeType == ListNandType)
                        logicNand();
                    else if (listModeType == ListXorType)
                        logicXor();
                    else if (listModeType == ListOrType)
                        logicOr();
                    else if (listModeType == ListNorType)
                        logicNor();
                }

                listValueSave();
            }
        }
    }
}

void PhyxCalculator::outputString()
{
    if (!noGuiUpdate)
        emit outputText(stringBuffer);
}

void PhyxCalculator::outputConvertedUnit()
{
    if (!popVariables(1))
        return;

    m_resultValue = variableList[0]->value();
    m_resultUnit = "";
    m_result = variableList[0];

    if (!noGuiUpdate)
        emit outputConverted(parameterBuffer);
    parameterBuffer.clear();
}

void PhyxCalculator::unitGroupAdd()
{
    unitSystem->addUnitGroup(stringBuffer);
    stringBuffer.clear();
}

void PhyxCalculator::unitGroupRemove()
{
    unitSystem->removeUnitGroup(unitGroupBuffer);
    unitGroupBuffer.clear();
}

void PhyxCalculator::prefixAdd()
{
    if (!popVariables(1))
        return;

    unitSystem->addPrefix(stringBuffer, variableList[0]->value().real(), unitGroupBuffer, (flagBuffer & InputOnlyFlag));

    unitGroupBuffer.clear();
    stringBuffer.clear();
    clearFlags();

    pushVariables(0,1);
}

void PhyxCalculator::prefixRemove()
{
    unitSystem->removePrefix(prefixBuffer);
    prefixBuffer.clear();
}

void PhyxCalculator::appendLowLevelOperation(QString variableName, PhyxCalculator::LowLevelOperationType type, PhyxVariable *variable)
{
    LowLevelOperation   *operation = new LowLevelOperation;
    LowLevelOperationList *operationList = new LowLevelOperationList;

    operation->type = type;
    operation->variableName = variableName;
    operation->variable = variable;
    operationList->append(operation);
    lowLevelStack.push(operationList);
}

void PhyxCalculator::runLowLevelOperation(PhyxCalculator::LowLevelOperation *operation)
{
    if (operation->type == AssignmentOperation)
    {
        variableManager->addVariable(operation->variableName, operation->variable);
    }
    else if (operation->type == AssignmentRemoveOperation)
    {
        variableManager->removeVariable(operation->variableName);
    }
    else if (operation->type == OutputOperation)
    {
        //set stacklevel temporary to 0 to make outputVariable work
        int tmpStackLevel = stackLevel;
        stackLevel = 1;

        variableStack.push(operation->variable);
        outputVariable();

        stackLevel = tmpStackLevel;
    }
    else if (operation->type == CombinedAssignmentOperationAdd)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitCheckConvertible();
        if (m_error)
            return;
        valueAdd();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationSub)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitCheckConvertible();
        if (m_error)
            return;
        valueSub();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationMul)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitMul();
        if (m_error)
            return;
        valueMul();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationDiv)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitDiv();
        if (m_error)
            return;
        valueDiv();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationMod)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitCheckDimensionless2();
        if (m_error)
            return;
        valueCheckInteger2();
        if (m_error)
            return;
        valueMod();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationAnd)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitCheckDimensionless2();
        if (m_error)
            return;
        valueCheckInteger2();
        if (m_error)
            return;
        bitAnd();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationOr)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitCheckDimensionless2();
        if (m_error)
            return;
        valueCheckInteger2();
        if (m_error)
            return;
        bitOr();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationXor)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitCheckDimensionless2();
        if (m_error)
            return;
        valueCheckInteger2();
        if (m_error)
            return;
        bitXor();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationShiftLeft)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitCheckDimensionless2();
        if (m_error)
            return;
        valueCheckInteger2();
        if (m_error)
            return;
        bitShiftLeft();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
    else if (operation->type == CombinedAssignmentOperationShiftRight)
    {
        variableStack.push(variableManager->getVariable(operation->variableName));
        variableStack.push(operation->variable);
        unitCheckDimensionless2();
        if (m_error)
            return;
        valueCheckInteger2();
        if (m_error)
            return;
        bitShiftRight();
        if (m_error)
            return;
        variableManager->addVariable(operation->variableName, variableStack.pop());
    }
}

void PhyxCalculator::lowLevelAdd()
{
    // Nested function evaluation suppresses top-level output operations. A
    // statement sequence can therefore have fewer than two queued operations;
    // never pop missing entries (e.g. data([x;x^2];x;0;2;1)).
    if (lowLevelStack.size() < 2)
    {
        raiseException(ProgramError);
        return;
    }
    LowLevelOperationList *operationList1 = lowLevelStack.pop();
    LowLevelOperationList *operationList2 = lowLevelStack.pop();

    operationList1->append(*operationList2);
    lowLevelStack.push(operationList1);

    delete operationList2;
}

void PhyxCalculator::lowLevelRun()
{
    if (!lowLevelStack.isEmpty())
    {
        LowLevelOperationList *operationList1 = lowLevelStack.pop();

        for (int i = operationList1->size()-1; i  >= 0; i--)
        {
            if (!m_error)
                runLowLevelOperation(operationList1->at(i));
            else if (operationList1->at(i)->variable)
                operationList1->at(i)->variable->deleteLater();
            delete operationList1->at(i);
        }

        delete operationList1;
    }
}

void PhyxCalculator::lowLevelAssignment()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(stringBuffer, AssignmentOperation, variableList[0]);
    stringBuffer.clear();
}

void PhyxCalculator::lowLevelAssignmentRemove()
{
    appendLowLevelOperation(nameBuffer, AssignmentRemoveOperation, NULL);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentAdd()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationAdd, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentSub()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationSub, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentMul()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationMul, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentDiv()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationDiv, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentMod()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationMod, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentAnd()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationAnd, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentOr()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationOr, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentXor()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationXor, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentShiftLeft()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationShiftLeft, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelCombinedAssignmentShiftRight()
{
    if (!popVariables(1))
        return;

    appendLowLevelOperation(nameBuffer, CombinedAssignmentOperationShiftRight, variableList[0]);
    nameBuffer.clear();
}

void PhyxCalculator::lowLevelOutput()
{
    if (stackLevel <= 1)    //deactivate this function for stack levels > 1
    {
        if (!popVariables(1))
            return;

        appendLowLevelOperation(QString(), OutputOperation, variableList[0]);
    }
}

void PhyxCalculator::calculateDataset(QString expression,
                                      QStringList parameters,
                                      PhyxVariable *startVariable,
                                      PhyxFloatDataType stop,
                                      PhyxFloatDataType step,
                                      PhyxVariableManager::DatasetType datasetType)
{
    const PhyxFloatDataType start = startVariable->value().real();
    const bool logarithmic = datasetType == PhyxVariableManager::LogarithmicDataset;
    if (!PhyxNumeric::isfinite(start) || !PhyxNumeric::isfinite(stop) || !PhyxNumeric::isfinite(step)
        || stop < start || step <= 0 || (logarithmic && start <= 0))
    {
        raiseException(ValueOutOfRangeError);
        return;
    }
    if (logarithmic && step != PhyxNumeric::floor(step))
    {
        raiseException(ValueNotIntegerError);
        return;
    }
    // A logarithmic step argument counts intervals; a linear one is their
    // width. Index-based sampling avoids skipped points and accumulation drift.
    PhyxFloatDataType intervals = logarithmic ? step : (stop - start) / step;
    const PhyxFloatDataType epsilon = std::numeric_limits<PhyxFloatDataType>::epsilon();
    const PhyxFloatDataType rounded = PhyxNumeric::round(intervals);
    if (PhyxNumeric::abs(intervals - rounded) <= 16 * epsilon * std::max(PHYX_FLOAT_ONE, intervals))
        intervals = rounded;
    if (!PhyxNumeric::isfinite(intervals) || intervals >= std::numeric_limits<int>::max())
    {
        raiseException(ValueOutOfRangeError);
        return;
    }
    const int lastIndex = start == stop ? 0 : static_cast<int>(PhyxNumeric::floor(intervals));
    const PhyxFloatDataType logStart = logarithmic ? PhyxNumeric::log10(start) : 0;
    const PhyxFloatDataType logRange = logarithmic ? PhyxNumeric::log10(stop) - logStart : 0;
    QList<PhyxValueDataType> xData;
    QList<PhyxValueDataType> yData;
    PhyxCompoundUnit yUnit;
    const bool callerListActive = listModeActive;
    const ListOperationType callerListType = callerListActive ? listModeType : ListAddType;
    std::unique_ptr<PhyxVariable> callerListValue(callerListActive
        ? variableManager->getVariable(tr("current result")) : nullptr);
    const auto restoreListState = [&]() {
        // A non-value body such as x+ must not leave an interactive list open,
        // or overwrite a list that was active before the dataset command.
        if (listModeActive && !callerListActive) listEnd();
        listModeActive = callerListActive;
        listModeType = callerListType;
        if (callerListValue) variableManager->addVariable(tr("current result"), callerListValue.release());
    };
    for (int i = 0; i <= lastIndex; ++i)
    {
        PhyxFloatDataType value = start;
        if (i > 0)
            value = logarithmic
                ? (i == lastIndex ? stop : PhyxNumeric::pow(PHYX_FLOAT_TEN, logStart + logRange * i / step))
                : start + step * i;
        if (!logarithmic && i == lastIndex
            && PhyxNumeric::abs(value - stop) <= 16 * epsilon * std::max(PhyxNumeric::abs(start), PhyxNumeric::abs(stop)))
            value = stop;
        const int stackDepth = variableStack.size();
        auto parameter = new PhyxVariable();
        PhyxVariable::copyVariable(startVariable, parameter);
        parameter->setValue(PhyxValueDataType(value, PHYX_FLOAT_NULL));
        variableStack.push(parameter);
        if (!executeFunction(expression, parameters, false))
        {
            restoreListState();
            return;
        }
        // A dataset needs exactly one value for each sample. Statements such
        // as assignments may parse successfully but do not return a value.
        if (variableStack.size() != stackDepth + 1)
        {
            restoreListState();
            raiseException(ProgramError);
            return;
        }
        auto result = variableStack.pop();
        if (i == 0)
            PhyxCompoundUnit::copyCompoundUnit(result->unit(), &yUnit);
        xData.append(PhyxValueDataType(value, PHYX_FLOAT_NULL));
        yData.append(result->value());
        result->deleteLater();
    }
    auto dataset = new PhyxVariableManager::PhyxDataset;
    dataset->name = expression;
    dataset->type = datasetType;
    dataset->plotted = true;
    dataset->plotXAxis = 0;
    dataset->plotYAxis = 0;
    auto xUnit = new PhyxCompoundUnit();
    auto resultUnit = new PhyxCompoundUnit();
    PhyxCompoundUnit::copyCompoundUnit(startVariable->unit(), xUnit);
    PhyxCompoundUnit::copyCompoundUnit(&yUnit, resultUnit);
    dataset->unit.append(xUnit);
    dataset->unit.append(resultUnit);
    dataset->data.append(xData);
    dataset->data.append(yData);
    variableManager->addDataset(dataset);
    emit datasetsChanged();
}

void PhyxCalculator::datasetCreateStep()
{
    if (!popVariables(3))
        return;

    PhyxVariable startVariable;
    PhyxVariable::copyVariable(variableList[0], &startVariable);
    PhyxFloatDataType stop = variableList[1]->value().real();
    PhyxFloatDataType step = variableList[2]->value().real();
    QString expression = expressionBuffer;

    QStringList parameters;
    parameters.append(stringBuffer);

    pushVariables(0,3);
    calculateDataset(expression, parameters, &startVariable, stop, step, PhyxVariableManager::LinearDataset);
}

void PhyxCalculator::datasetCreate()
{
    if (!popVariables(2))
        return;

    PhyxVariable startVariable;
    PhyxVariable::copyVariable(variableList[0], &startVariable);
    PhyxFloatDataType start = variableList[0]->value().real();
    PhyxFloatDataType stop = variableList[1]->value().real();
    PhyxFloatDataType step = start == stop ? PHYX_FLOAT_ONE : (stop - start) / PHYX_FLOAT_THOUSAND;
    QString expression = expressionBuffer;

    QStringList parameters;
    parameters.append(stringBuffer);

    pushVariables(0,2);
    calculateDataset(expression, parameters, &startVariable, stop, step, PhyxVariableManager::LinearDataset);
}

void PhyxCalculator::datasetLogCreateStep()
{
    if (!popVariables(3))
        return;

    PhyxVariable startVariable;
    PhyxVariable::copyVariable(variableList[0], &startVariable);
    PhyxFloatDataType stop = variableList[1]->value().real();
    PhyxFloatDataType step = variableList[2]->value().real();
    QString expression = expressionBuffer;

    QStringList parameters;
    parameters.append(stringBuffer);

    pushVariables(0,3);
    calculateDataset(expression, parameters, &startVariable, stop, step, PhyxVariableManager::LogarithmicDataset);
}

void PhyxCalculator::datasetLogCreate()
{
    if (!popVariables(2))
        return;

    PhyxVariable startVariable;
    PhyxVariable::copyVariable(variableList[0], &startVariable);
    PhyxFloatDataType stop = variableList[1]->value().real();
    PhyxFloatDataType step = PHYX_FLOAT_THOUSAND;
    QString expression = expressionBuffer;

    QStringList parameters;
    parameters.append(stringBuffer);

    pushVariables(0,2);
    calculateDataset(expression, parameters, &startVariable, stop, step, PhyxVariableManager::LogarithmicDataset);
}
