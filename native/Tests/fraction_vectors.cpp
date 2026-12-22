// SPDX-License-Identifier: GPL-3.0-or-later
// Exercise the public conversion directly, before any display rounding.
#include "Core/phyxcalculator.h"
#include <iostream>
#include <limits>
#include <random>

using Real = PhyxFloatDataType;
static void check(const Real &x, int places) {
    auto result = PhyxCalculator::decimalToFraction(x, places);
    if (!(result.denominator > 0) || !PhyxNumeric::isfinite(result.denominator))
        throw std::runtime_error("invalid denominator");
    std::cout << x << '\t' << places << '\t' << result.numerator << '\t' << result.denominator << '\n';
}

int main() {
    std::locale::global(std::locale::classic());
    std::cout << std::setprecision(std::numeric_limits<Real>::max_digits10);
    std::mt19937_64 random(253);
    for (int places = 1; places <= 21; ++places) {
        for (auto s : {"0","0.1","0.5","0.125","1","1.5","2.5","3.14159265358979323846",
                       "0.49999999999999999997","0.50000000000000000005",
                       "1.6180339887498948482","1.0000000000000000001",
                       "1e-4930","9.999999999999999999e-20","1e-19","1.0000000000000000001e-19",
                       "1e-17","1e-10","1e10","123456789012345.6789","4611686018427387903.5",
                       "9999999999999999999","1e19","1.0000000000000000001e19","1e4930"}) {
            check(Real(s), places);
            check(-Real(s), places);
        }
        check(std::numeric_limits<Real>::infinity(), places);
        check(-std::numeric_limits<Real>::infinity(), places);
        check(std::numeric_limits<Real>::quiet_NaN(), places);
        for (int n = 1; n <= 256; ++n) {
            check(Real(1) / n, places);
            check(Real(-355) / n, places);
        }
        for (int n = 0; n < 4600; ++n) {
            const Real mantissa(random());
            const int exponent = int(random() % 129) - 128;
            const Real x = PhyxNumeric::pow(Real(2), exponent) * mantissa;
            check(n % 2 ? -x : x, places);
        }
    }
}
