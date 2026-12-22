#ifndef PHYNUMERIC_H
#define PHYNUMERIC_H

#include <boost/multiprecision/cpp_bin_float.hpp>
#include <boost/multiprecision/cpp_complex.hpp>
#include <cmath>
#include <iomanip>
#include <limits>
#include <locale>
#include <sstream>

// Delphi 7 Win32 Extended precision: 64 binary significand bits and a
// 15-bit exponent range. Both real and complex arithmetic use this backend.
// Boost normalizes all values; x87 gradual underflow is not emulated.
using PhyxFloatDataType = boost::multiprecision::cpp_bin_float_double_extended;
using PhyxValueDataType = boost::multiprecision::cpp_complex_extended;
using PhyxIntegerDataType = long int;

static_assert(std::numeric_limits<PhyxFloatDataType>::digits == 64,
              "PhyxCalc requires Delphi Extended significand precision");

namespace PhyxNumeric {
// Preserve native overloads for loop/count calculations while avoiding any
// narrowing conversion when an operand belongs to the calculator backend.
using std::abs; using boost::multiprecision::abs;
using std::fabs; using boost::multiprecision::fabs;
using std::isfinite; using boost::multiprecision::isfinite;
using std::floor; using boost::multiprecision::floor;
using std::ceil; using boost::multiprecision::ceil;
using std::trunc; using boost::multiprecision::trunc;
using std::round; using boost::multiprecision::round;
using std::fmod; using boost::multiprecision::fmod;
using std::pow; using boost::multiprecision::pow;
using std::sqrt; using boost::multiprecision::sqrt;
using std::log; using boost::multiprecision::log;
using std::log10; using boost::multiprecision::log10;
using std::asin; using boost::multiprecision::asin;
using std::acos; using boost::multiprecision::acos;
using std::atan; using boost::multiprecision::atan;
using std::asinh; using boost::multiprecision::asinh;
using std::acosh; using boost::multiprecision::acosh;
using std::atanh; using boost::multiprecision::atanh;
using std::polar; using boost::multiprecision::polar;

inline std::string toString(const PhyxFloatDataType &value, int precision = 20)
{
    std::ostringstream stream;
    stream.imbue(std::locale::classic());
    stream << std::setprecision(precision) << value;
    return stream.str();
}
}

#endif
