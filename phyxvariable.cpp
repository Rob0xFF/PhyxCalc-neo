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

#include "phyxvariable.h"
#include <cmath>
#include <limits>

PhyxVariable::PhyxVariable(QObject *parent) :
    QObject(parent)
{
    m_value = 1;
    m_unit = new PhyxCompoundUnit(this);
    connect(m_unit, SIGNAL(offsetValue(PhyxFloatDataType)),
            this, SLOT(offsetValue(PhyxFloatDataType)));
    connect(m_unit, SIGNAL(scaleValue(PhyxFloatDataType)),
            this, SLOT(scaleValue(PhyxFloatDataType)));
}

PhyxVariable::~PhyxVariable()
{
    m_unit->deleteLater();
}

bool PhyxVariable::convertUnit(PhyxCompoundUnit *unit)
{
    return m_unit->convertTo(unit);
}

void PhyxVariable::copyVariable(PhyxVariable *source, PhyxVariable *destination)
{
    //PhyxCompoundUnit *unit = new PhyxCompoundUnit();
    PhyxCompoundUnit::copyCompoundUnit(source->unit(), destination->unit());
    //destination->setUnit(unit);
    destination->setValue(source->value());
}

void PhyxVariable::setUnit(PhyxUnit *unit)
{
    m_unit->fromSimpleUnit(unit);
}

bool PhyxVariable::isComplex()
{
    return (m_value.imag() != PHYX_FLOAT_NULL);
}

bool PhyxVariable::isPositive()
{
    return (m_value.real() >= PHYX_FLOAT_NULL);
}

bool PhyxVariable::isInteger()
{
    const PhyxFloatDataType value = m_value.real();
    // Keep the upper bound exclusive before converting to the signed integer.
    const PhyxFloatDataType minimum = static_cast<PhyxFloatDataType>(std::numeric_limits<PhyxIntegerDataType>::min());
    return !isComplex() && PhyxNumeric::isfinite(value) &&
            value >= minimum && value < -minimum && PhyxNumeric::trunc(value) == value;
}

PhyxIntegerDataType PhyxVariable::toInt()
{
    const PhyxFloatDataType value = m_value.real();
    const PhyxFloatDataType minimum = static_cast<PhyxFloatDataType>(std::numeric_limits<PhyxIntegerDataType>::min());
    if (!PhyxNumeric::isfinite(value) || value < minimum || value >= -minimum)
        return 0;
    return static_cast<PhyxIntegerDataType>(value);
}
