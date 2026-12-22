#include "phyxcalculator.h"
#include <QCoreApplication>
#include <QTextStream>
#include <cmath>

// Source: PhyxCalc 2.5.3 CalcUnit.pas, PU/UTZ/UTN, SU, basekonv,
// onlyprefix and konv_f/konv_fk; documentation sections 7 through 9.
int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    PhyxCalculator calc;
    int failures = 0;
    QString rendered;
    auto format = [&]() {
        return calc.formatVariable(calc.result(), PhyxCalculator::MinimizeUnitOutputMode,
            PhyxCalculator::UseNoPrefix, 15, 'g', "i", false);
    };
    QObject::connect(&calc, &PhyxCalculator::outputResult, [&]() {
        const auto result = format();
        rendered = result.value + result.unit;
    });
    QObject::connect(&calc, &PhyxCalculator::outputConverted, [&](QString target) {
        rendered = format().value + target;
    });
    QObject::connect(&calc, &PhyxCalculator::outputError, [&]() {
        QTextStream(stderr) << "ERROR " << calc.expression() << ": " << calc.errorString() << '\n';
    });
    calc.loadFile(":/settings/definitions.txt");
    if (argc > 1) {
        for (const QString &expression : app.arguments().mid(1)) {
            calc.setExpression(expression);
            if (calc.evaluate() && calc.result())
                QTextStream(stdout) << expression << " = " << double(calc.result()->value().real())
                                    << " " << calc.result()->unit()->symbol() << '\n';
        }
        return 0;
    }
    auto check = [&](const QString &expression, double expected,
                     const PhyxUnit::PowerMap &dimensions) {
        calc.setExpression(expression);
        if (!calc.evaluate() || !calc.result()) { ++failures; return; }
        PhyxVariable canonical;
        PhyxVariable::copyVariable(calc.result(), &canonical);
        canonical.unit()->simplify();
        if (PhyxNumeric::abs(canonical.value().real() - expected) > 1e-10 * std::max(1., PhyxNumeric::abs(expected))
            || canonical.value().imag() != 0 || *canonical.unit()->powers() != dimensions) {
            ++failures;
            QTextStream(stderr) << "FAIL " << expression << ": " << double(canonical.value().real())
                                << " " << canonical.unit()->dimensionString() << '\n';
        }
    };
    check("1J/mol*K", 1, {{"kg",1},{"m",2},{"s",-2},{"mol",-1},{"K",-1}});
    check("1kg*m^2/s^2*A^2", 1, {{"kg",1},{"m",2},{"s",-2},{"A",-2}});
    check("6/2*3", 9, {});
    check("-2^2", -4, {});
    check("2^3^2", 64, {});
    check("2^3!", 40320, {});
    check("(-2)^2", 4, {});
    check("1m/s*2s", 2, {{"m",1}});
    check("5k.", 5000, {});
    check("2m.", .002, {});
    check("1cm->[]", .01, {{"m",1}});
    check("(2+3)m", 5, {{"m",1}});
    check("2cm^2", .0002, {{"m",2}});
    check("(2cm)^2", .0004, {{"m",2}});
    check("10°C", 283.15, {{"K",1}});
    calc.setExpression("m=5");
    if (!calc.evaluate()) ++failures;
    check("3m/s", 3, {{"m",1},{"s",-1}});
    check("3s* m", 15, {{"s",1}});
    calc.setExpression("3s*m");
    if (calc.evaluate()) { ++failures; QTextStream(stderr) << "FAIL ambiguous unit/variable accepted\n"; }
    calc.setExpression("m=");
    if (!calc.evaluate()) ++failures;
    auto roundtrip = [&](const QString &expression, double real, double imaginary,
                         const PhyxUnit::PowerMap &dimensions) {
        calc.setExpression(expression);
        if (!calc.evaluate()) { ++failures; return; }
        const QString output = rendered;
        calc.setExpression(output);
        if (!calc.evaluate() || !calc.result()) {
            ++failures; QTextStream(stderr) << "FAIL roundtrip " << expression << " -> " << output << '\n'; return;
        }
        PhyxVariable canonical;
        PhyxVariable::copyVariable(calc.result(), &canonical);
        canonical.unit()->simplify();
        if (PhyxNumeric::abs(canonical.value().real() - real) > 1e-10 * std::max(1., PhyxNumeric::abs(real))
            || PhyxNumeric::abs(canonical.value().imag() - imaginary) > 1e-10 * std::max(1., PhyxNumeric::abs(imaginary))
            || *canonical.unit()->powers() != dimensions) {
            ++failures; QTextStream(stderr) << "FAIL changed value " << expression << " -> " << output << '\n';
        }
    };
    roundtrip("22->-2", 22, 0, {});
    roundtrip("1->,5", 1, 0, {});
    roundtrip("22->4.4", 22, 0, {});
    roundtrip("1m->-1m", 1, 0, {{"m",1}});
    roundtrip("1m->(50cm+0,5m)", 1, 0, {{"m",1}});
    roundtrip("3*arcsin(0.5)->pi/8", std::acos(-1.) / 2, 0, {});
    roundtrip("(1+2i)->2", 1, 2, {});
    roundtrip("(1+2i)m->cm", 1, 2, {{"m",1}});
    roundtrip("1cm->[]", .01, 0, {{"m",1}});
    roundtrip("2/mol", 2, 0, {{"mol",-1}});
    // CalcUnit.pas NU accepts signed integers. Fractional powers apply to
    // a parenthesized quantity. Delphi's displayed m^0.5 is not a valid NU.
    calc.setExpression("2m^0.5");
    if (calc.evaluate()) ++failures;
    check("(4m)^0.5", 2, {{"m",.5}});
    check("2*(1m)^0.5", 2, {{"m",.5}});
    roundtrip("2m^4", 2, 0, {{"m",4}});
    roundtrip("1J/mol*K", 1, 0, {{"kg",1},{"m",2},{"s",-2},{"mol",-1},{"K",-1}});
    // Original konv_u/konv_f divide dimensions too, then retain the residual
    // unit in the output. Re-entering the actual displayed text preserves A.
    roundtrip("1m->s", 1, 0, {{"m",1}});
    roundtrip("1s->m", 1, 0, {{"s",1}});
    roundtrip("12N->kg", 12, 0, {{"kg",1},{"m",1},{"s",-2}});
    roundtrip("1m->(2s+3s)", 1, 0, {{"m",1}});
    roundtrip("2cm->s", .02, 0, {{"m",1}});
    roundtrip("(1+2i)m->s", 1, 2, {{"m",1}});
    roundtrip("4m->pi", 4, 0, {{"m",1}});
    roundtrip("1->m", 1, 0, {});
    roundtrip("1m->1/s", 1, 0, {{"m",1}});
    calc.setExpression("1m->cm");
    if (!calc.evaluate()) ++failures;
    check("#", 1, {{"m",1}});
    QTextStream(stdout) << "Original syntax: " << failures << " failures\n";
    return failures ? 1 : 0;
}
