#include "../Compat/NativeSupport.h"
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

#include "phyxcompoundunit.h"

PhyxCompoundUnit::PhyxCompoundUnit(QObject *parent) :
    PhyxUnit(parent), m_unitSystem(NULL)
{
}

PhyxCompoundUnit::~PhyxCompoundUnit()
{
    /*for (int i = 0; i < m_compounds.size(); i++)
    {
        m_compounds.at(i).unit->deleteLater();
    }*/
    //m_compounds.clear();
}

void PhyxCompoundUnit::copyCompoundUnit(PhyxCompoundUnit *source, PhyxCompoundUnit *destination)
{
    destination->setPowers(source->powers());
    destination->setUnitSystem(source->unitSystem());
    destination->setScaleFactor(source->scaleFactor());
    destination->setOffset(source->offset());
    destination->setCompounds(source->compounds());//copyCompounds(source));
}

bool PhyxCompoundUnit::isSame(PhyxCompoundUnit *unit)
{
    return (this->powersCompare(unit->powers()) && (compoundsCompare(unit->compounds())));//m_compounds == unit->compounds()));
}

bool PhyxCompoundUnit::isConvertible(PhyxCompoundUnit *unit)
{
    return this->powersCompare(unit->powers());
}

bool PhyxCompoundUnit::isOne()
{
    return (compoundsNonNullCount() == 0);
}

bool PhyxCompoundUnit::isSimpleUnit()
{
    if (compoundsNonNullCount() == 1)   //unit has only 1 compound
    {
        for (int i = 0; i < m_compounds.size(); i++)
        {
            if (m_compounds.at(i).power < PHYX_FLOAT_NULL)
                return false;
        }
        return true;    //if function has not returned yet, unit has no negative compound and is simplebas

    }
    return false;
}

void PhyxCompoundUnit::compoundAppend(PhyxUnit *unit, PhyxFloatDataType power)
{
    //PhyxUnit *newUnit = new PhyxUnit();
    //PhyxUnit::copyUnit(unit, newUnit);
    int pos = -1;
    for (int i = 0; i < m_compounds.size(); i++)
    {
        if (m_compounds.at(i).unit == unit)
        {
            pos = i;
            break;
        }
    }
    if (pos == -1)
    {
        m_compounds.append(PhyxCompound());
        pos = m_compounds.size()-1;
    }

    m_compounds[pos].unit = unit;//newUnit;
    m_compounds[pos].power = power;

    //if (unit->offset() != PHYX_FLOAT_NULL)                 // simplify offset units
    //    compoundSimplify(pos);
}

void PhyxCompoundUnit::compoundSimplify(int index)
{
    PhyxUnit *unit = m_compounds.at(index).unit;
    PhyxFloatDataType power = m_compounds.at(index).power;
    // Cancelled compounds must not apply an affine offset a second time.
    if (power == PHYX_FLOAT_NULL)
        return;

    emit scaleValue(pow(unit->scaleFactor(), power));
    emit offsetValue(-unit->offset());

    {

        PhyxUnit *tmpUnit = new PhyxUnit();
        copyUnit(unit,tmpUnit);
        tmpUnit->setOffset(PHYX_FLOAT_NULL);
        tmpUnit->setScaleFactor(PHYX_FLOAT_ONE);
        PhyxUnit *newUnit = m_unitSystem->verifyUnit(tmpUnit);
        if (newUnit != NULL)
        {
            compoundDivide(unit, power);    //remove old unit
            compoundMultiply(newUnit, power); //preserve the outer exponent
        }
        else
        {
            compoundStrip(index);             //strip compound
        }
        tmpUnit->deleteLater();
    }
}

void PhyxCompoundUnit::compoundMultiply(PhyxUnit *unit, PhyxFloatDataType factor)
{
    for (int i = 0; i < m_compounds.size(); i++)
    {
        if (m_compounds.at(i).unit == unit)   //if compounds contain unit
        {
            m_compounds[i].power += factor;      // multiply the with the factor
            return;
        }
    }

    compoundAppend(unit, factor);                    // if compounds not contain unit, add unit
}

void PhyxCompoundUnit::compoundDivide(PhyxUnit *unit, PhyxFloatDataType factor)
{
    compoundMultiply(unit, -factor);               //divide is same as multiply
}

void PhyxCompoundUnit::compoundEqualize(int unitIndex, PhyxCompoundUnit *parentUnit)
{
    if (m_compounds.at(unitIndex).power == PHYX_FLOAT_NULL)
        return;
    for (int i = 0; i < parentUnit->compounds().size(); i++)
    {
        if (parentUnit->compounds().at(i).power == PHYX_FLOAT_NULL)
            continue;
        PhyxUnit *tmpUnit = parentUnit->compounds().at(i).unit;
        PhyxUnit *unit = m_compounds.at(unitIndex).unit;
        if (tmpUnit->isConvertible(unit))
        {
            if (tmpUnit != unit)
            {
                this->compoundSimplify(unitIndex);
                parentUnit->compoundSimplify(i);
            }
        }
    }
}

void PhyxCompoundUnit::compoundStrip(int index)
{
    PhyxCompound compound = m_compounds.at(index);
    compoundDivide(compound.unit, compound.power); //remove the old unit
    PowerMap *powers = compound.unit->powers();
    QMapIterator<QString, PhyxFloatDataType> i(*powers);
    while (i.hasNext())
    {
       i.next();
       // Dimension keys include preferred prefixes (kg), whereas lookup
       // symbols do not (g). Resolve by dimension to preserve the base unit.
       PhyxUnit base;
       base.powerAppend(i.key(), PHYX_FLOAT_ONE);
       PhyxUnit *baseUnit = m_unitSystem->verifyUnit(&base);
       if (baseUnit != NULL)
           compoundMultiply(baseUnit, i.value() * compound.power);
    }
}

void PhyxCompoundUnit::compoundsMultiply(PhyxCompoundList compounds)
{
    for (int i = 0; i < compounds.size(); i++)
        compoundMultiply(compounds.at(i).unit, compounds.at(i).power);
}

void PhyxCompoundUnit::compoundsDivide(PhyxCompoundList compounds)
{
    for (int i = 0; i < compounds.size(); i++)
        compoundDivide(compounds.at(i).unit, compounds.at(i).power);
}

void PhyxCompoundUnit::compoundsEqualize(PhyxCompoundUnit *unit)
{
    // Equal dimensions can use completely different decompositions (J and
    // W*h). Matching individual compounds cannot equalize their scales.
    if (isConvertible(unit) && !isSame(unit))
    {
        simplify();
        unit->simplify();
        return;
    }
    if (this->isDimensionlessUnit())    //simplify all dimensionless units, since they can make problems
        this->simplify();
    if (unit->isDimensionlessUnit())
        unit->simplify();
    for (int i = 0; i < m_compounds.size(); i++)
        compoundEqualize(i, unit);
}

void PhyxCompoundUnit::compoundsRaise(PhyxFloatDataType power)
{
    for (int i = 0; i < m_compounds.size(); i++)
        m_compounds[i].power *= power;
}

void PhyxCompoundUnit::compoundsRoot(PhyxFloatDataType root)
{
    for (int i = 0; i < m_compounds.size(); i++)
        m_compounds[i].power /= root;
}

void PhyxCompoundUnit::compoundsClear()
{
    for (int i = (m_compounds.size()-1); i >= 0; i--)
    {
        //m_compounds.at(i).unit->deleteLater();
        m_compounds.removeAt(i);
    }
}

void PhyxCompoundUnit::compoundsSetNull()
{
    for (int i = 0; i < m_compounds.size(); i++)
        m_compounds[i].power = PHYX_FLOAT_NULL;
}

int PhyxCompoundUnit::compoundsNonNullCount()
{
    int count = 0;
    for (int i = 0; i < m_compounds.size(); i++)
    {
        if (m_compounds.at(i).power != PHYX_FLOAT_NULL)
            count++;
    }

    return count;
}

bool PhyxCompoundUnit::compoundsCompare(const PhyxCompoundList compounds)
{
    int otherNonNullCount = 0;
    for (int i = 0; i < compounds.size(); ++i)
        if (compounds.at(i).power != PHYX_FLOAT_NULL)
            ++otherNonNullCount;
    if (compoundsNonNullCount() != otherNonNullCount)
        return false;
    for (int i = 0; i < m_compounds.size(); i++)
    {
        if (m_compounds.at(i).power != PHYX_FLOAT_NULL)
        {
            bool match = false;
            for (int i2 = 0; i2 < compounds.size(); i2++)
            {
                if (m_compounds[i] == compounds[i2])
                {
                    match = true;
                    break;
                }
            }
            if (!match)
                 return false;
        }
    }
    return true;
}

/*const PhyxCompoundUnit::PhyxCompoundList PhyxCompoundUnit::copyCompounds(PhyxCompoundUnit *sourceUnit)
{
    PhyxCompoundList destinationCompounds;
    PhyxCompoundList sourceCompounds = sourceUnit->compounds();


    for (int i = 0; i < sourceCompounds.size(); i++)
    {
        PhyxCompound compound;
        PhyxUnit *unit = new PhyxUnit(sourceUnit);
        copyUnit(sourceCompounds.at(i).unit, unit);
        compound.power = sourceCompounds.at(i).power;
        compound.unit = unit;
        destinationCompounds.append(compound);
    }
    return destinationCompounds;
}*/

void PhyxCompoundUnit::verify(bool normalizeScale)
{
    if (m_unitSystem != NULL)
    {
        if (!(this->isSimpleUnit() || this->isOne()))
        {
            PhyxUnit *unit = new PhyxUnit();
            unit->setPowers(this->powers());
            PhyxUnit *newUnit = m_unitSystem->verifyUnit(unit);
            unit->deleteLater();
            if (newUnit != NULL)
            {
                // Replacing a product by its SI symbol must also convert its
                // numeric scale (e.g. bar*m^2 -> 100000 N). Power/root callers
                // still have to transform the value, so they must not apply
                // the resulting scale before that numeric operation.
                bool needsConversion = false;
                for (int i = 0; i < m_compounds.size(); ++i)
                {
                    const PhyxCompound &compound = m_compounds.at(i);
                    if (compound.power != PHYX_FLOAT_NULL &&
                        (compound.unit->scaleFactor() != PHYX_FLOAT_ONE ||
                         compound.unit->offset() != PHYX_FLOAT_NULL))
                        needsConversion = true;
                }
                if (needsConversion && !normalizeScale)
                    return;
                if (needsConversion)
                    simplify();
                compoundsSetNull();
                compoundAppend(newUnit, PHYX_FLOAT_ONE);
            }
        }
    }
}

bool PhyxCompoundUnit::add(PhyxCompoundUnit *unit)
{
    if (this->isSame(unit))
    {
        return true;
    }
    else if (this->isConvertible(unit))
    {
        //make units the same
        this->compoundsEqualize(unit);

        return true;
    }
    return false;
}

bool PhyxCompoundUnit::sub(PhyxCompoundUnit *unit)
{
    //same function as add
    return add(unit);
}

void PhyxCompoundUnit::multiply(PhyxCompoundUnit *unit)
{
    simplifyAffine();
    unit->simplifyAffine();
    this->compoundsEqualize(unit);

    if (this->isDimensionlessUnit())
        this->simplify();
    if (unit->isDimensionlessUnit())
        unit->simplify();

    this->powersMultiply(unit->powers());
    this->compoundsMultiply(unit->compounds());

    if (isDimensionlessUnit())
        simplify();
    verify(true);
}

void PhyxCompoundUnit::divide(PhyxCompoundUnit *unit)
{
    simplifyAffine();
    unit->simplifyAffine();
    this->compoundsEqualize(unit);

    if (this->isDimensionlessUnit())
        this->simplify();
    if (unit->isDimensionlessUnit())
        unit->simplify();

    this->powersDivide(unit->powers());
    this->compoundsDivide(unit->compounds());

    if (isDimensionlessUnit())
        simplify();
    verify(true);
}

void PhyxCompoundUnit::raise(PhyxFloatDataType power)
{
    if (power != PHYX_FLOAT_ONE)
        simplifyAffine();
    this->powersRaise(power);
    this->compoundsRaise(power);

    verify();
}

void PhyxCompoundUnit::root(PhyxFloatDataType root)
{
    if (root != PHYX_FLOAT_ONE)
        simplifyAffine();
    this->powersRoot(root);
    this->compoundsRoot(root);

    verify();
}

bool PhyxCompoundUnit::convertTo(PhyxCompoundUnit *unit)
{
    if (!isConvertible(unit))
        return false;
    if (this == unit)
        return true;
    this->simplify();

    for (int i = 0; i < unit->compounds().size(); i++)
    {
        if (unit->compounds().at(i).power == PHYX_FLOAT_NULL)
            continue;
        // make the inverse galilean transformation x = (y+b)/a
        offsetValue(unit->compounds().at(i).unit->offset());
        scaleValue(pow(unit->compounds().at(i).unit->scaleFactor(), -unit->compounds().at(i).power));
    }

    this->compoundsSetNull();
    this->compoundsMultiply(unit->compounds());

    return true;
}

void PhyxCompoundUnit::fromSimpleUnit(PhyxUnit *unit)
{
    compoundsClear();
    compoundAppend(unit,PHYX_FLOAT_ONE);
    setPowers(unit->powers());
}

void PhyxCompoundUnit::simplifyAffine()
{
    for (int i = 0; i < m_compounds.size(); ++i)
    {
        if (m_compounds.at(i).power != PHYX_FLOAT_NULL &&
            m_compounds.at(i).unit->offset() != PHYX_FLOAT_NULL)
        {
            simplify();
            return;
        }
    }
}

void PhyxCompoundUnit::simplify()
{
    //PhyxCompoundList compounds = m_compounds;
    for (int i = 0; i < m_compounds.size(); i++)
    {
        if (m_compounds.at(i).power != PHYX_FLOAT_NULL)
            compoundSimplify(i);
    }
    // Different named units may cancel dimensionally (s*Hz, N*m/J).
    // Their scales have now been applied, so no unit should remain.
    if (isDimensionlessUnit())
        compoundsClear();
}

const QString PhyxCompoundUnit::symbol()
{
    if (m_unitSystem != NULL)
    {
        if (this->isOne())
        {
            return "";
        }

        //build a nice unit symbol
        int positiveCompoundsCount = 0;
        int negativeCompoundsCount = 0;
        QString positiveCompounds;
        QString negativeCompounds;
        QString compoundsString;

        for (int i = 0; i < m_compounds.size(); i++)
        {
            PhyxUnit *unit = m_compounds.at(i).unit;
            PhyxFloatDataType  power = m_compounds.at(i).power;

            if (power > PHYX_FLOAT_NULL)
            {
                if (!positiveCompoundsCount == 0)
                    positiveCompounds.append("*");

                positiveCompounds.append(unit->preferedPrefix());
                positiveCompounds.append(unit->symbol());

                if (power != 1)
                    positiveCompounds.append(QString::fromStdString(PhyxNumeric::toString(power)));

                positiveCompoundsCount++;
            }
            else if (power < PHYX_FLOAT_NULL)
            {
                if (!negativeCompoundsCount == 0)
                    negativeCompounds.append("*");

                negativeCompounds.append(unit->preferedPrefix());
                negativeCompounds.append(unit->symbol());

                if (power != -1)
                    negativeCompounds.append(QString::fromStdString(PhyxNumeric::toString(-power)));

                negativeCompoundsCount++;
            }
        }

        if (positiveCompoundsCount == 0)
            positiveCompounds.append("1");

        if ((positiveCompoundsCount > 1) && (negativeCompoundsCount > 0))
        {
            positiveCompounds.prepend("(");
            positiveCompounds.append(")");
        }

        if (negativeCompoundsCount > 1)
        {
            negativeCompounds.prepend("(");
            negativeCompounds.append(")");
        }

        compoundsString.append(positiveCompounds);

        if (negativeCompoundsCount > 0)
        {
            compoundsString.append("/");
            compoundsString.append(negativeCompounds);
        }

        // unicodify string
        compoundsString.replace(QChar('*'), QChar(0x22C5)); //mathematic dot operator
        compoundsString.replace(QChar('0'), QChar(0x2070));
        compoundsString.replace(QChar('1'), QChar(0x00B9));
        compoundsString.replace(QChar('2'), QChar(0x00B2));
        compoundsString.replace(QChar('3'), QChar(0x00B3));
        compoundsString.replace(QChar('4'), QChar(0x2074));
        compoundsString.replace(QChar('5'), QChar(0x2075));
        compoundsString.replace(QChar('6'), QChar(0x2076));
        compoundsString.replace(QChar('7'), QChar(0x2077));
        compoundsString.replace(QChar('8'), QChar(0x2078));
        compoundsString.replace(QChar('9'), QChar(0x2079));
        compoundsString.replace(QChar('-'), QChar(0x207B));
        // The reciprocal's numerator is an ordinary one, not an exponent.
        if (positiveCompoundsCount == 0)
            compoundsString.replace(0, 1, QStringLiteral("1"));

        return compoundsString;
    }
    return QString();
}

const QString PhyxCompoundUnit::preferedPrefix()
{
    if (this->isSimpleUnit())
    {
        for (int i = 0; i < m_compounds.size(); i++)
        {
            if (m_compounds.at(i).power != PHYX_FLOAT_NULL)
                return m_compounds.at(i).unit->preferedPrefix();
        }
    }

    return QString();
}

const QString PhyxCompoundUnit::unitGroup()
{
    if (this->isSimpleUnit())
    {
        for (int i = 0; i < m_compounds.size(); i++)
        {
            if (m_compounds.at(i).power != PHYX_FLOAT_NULL)
                return m_compounds.at(i).unit->unitGroup();
        }
    }
    else
    {
        QString tmpUnitGroup;   //if all compounds have the same unit group, return this unit group
        for (int i = 0; i < m_compounds.size(); i++)
        {
            if (m_compounds.at(i).power != PHYX_FLOAT_NULL)
            {
                if (tmpUnitGroup.isEmpty())
                    tmpUnitGroup = m_compounds.at(i).unit->unitGroup();
                else if (m_compounds.at(i).unit->unitGroup() != tmpUnitGroup)
                    return QString();
            }
        }
        return tmpUnitGroup;
    }

    return QString();
}
