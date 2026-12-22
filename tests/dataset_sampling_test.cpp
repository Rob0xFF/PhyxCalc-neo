#include "phyxcalculator.h"
#include <QCoreApplication>
#include <QTextStream>
#include <cmath>

// doc/doc_en.txt: data's fifth argument is a step size; datalog's is
// the number of logarithmically spaced intervals (default: 1000).
int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    PhyxCalculator calc;
    calc.loadFile(":/settings/definitions.txt");
    int failures = 0, checks = 0;
    auto require = [&](bool valid, const QString &message) {
        ++checks;
        if (!valid) { ++failures; QTextStream(stderr) << "FAIL " << message << '\n'; }
    };
    auto close = [](PhyxFloatDataType a, PhyxFloatDataType b) {
        return PhyxNumeric::abs(a - b) <= 1e-12L * std::max(PHYX_FLOAT_ONE, PhyxNumeric::abs(b));
    };
    auto sample = [&](const QString &expression, bool logarithmic, int count,
                      PhyxFloatDataType first, PhyxFloatDataType last,
                      PhyxFloatDataType spacing) {
        const int before = calc.datasets()->size();
        calc.setExpression(expression);
        const bool success = calc.evaluate();
        require(success && calc.datasets()->size() == before + 1, expression + " creates dataset");
        if (!success || calc.datasets()->size() != before + 1) return;
        const auto dataset = calc.dataset(before);
        require(dataset->type == (logarithmic ? PhyxVariableManager::LogarithmicDataset
                                             : PhyxVariableManager::LinearDataset), expression + " type");
        const auto &x = dataset->data.at(0), &y = dataset->data.at(1);
        require(x.size() == count && y.size() == count, expression + " point count");
        if (x.isEmpty()) return;
        require(close(x.first().real(), first) && close(x.last().real(), last), expression + " endpoints");
        bool spaced = true, evaluated = true;
        for (int i = 0; i < x.size(); ++i) {
            evaluated &= close(y.at(i).real(), x.at(i).real() * x.at(i).real());
            if (i > 0)
                spaced &= close(logarithmic ? x.at(i).real() / x.at(i-1).real()
                                            : x.at(i).real() - x.at(i-1).real(), spacing);
        }
        require(spaced, expression + " constant ratio/difference");
        require(evaluated, expression + " y=x^2");
    };
    sample("datalog([x^2];x;1;100;2)", true, 3, 1, 100, 10);
    sample("data([x^2];x;1;5;2)", false, 3, 1, 5, 2);
    if (app.arguments().contains("--baseline")) return failures ? 1 : 0;
    sample("datalog([x^2];x;0.01;1;4)", true, 5, .01L, 1, PhyxNumeric::sqrt(10.L));
    sample("datalog([x^2];x;1;1000)", true, 1001, 1, 1000, PhyxNumeric::pow(1000.L, .001L));
    sample("datalog([x^2];x;2;2;3)", true, 1, 2, 2, 1);
    sample("datalog([x^2];x;2;2)", true, 1, 2, 2, 1);
    sample("data([x^2];x;2;2)", false, 1, 2, 2, 0);
    sample("data([x^2];x;2;2;3)", false, 1, 2, 2, 0);
    sample("data([x^2];x;0;1;0.1)", false, 11, 0, 1, .1L);
    sample("data([x^2];x;0;1;0.3)", false, 4, 0, .9L, .3L);
    sample("data([x^2];x;0;1)", false, 1001, 0, 1, .001L);
    const QStringList invalid = {
        "datalog([x];x;0;10;2)", "datalog([x];x;-1;10;2)",
        "datalog([x];x;1;10;0)", "datalog([x];x;1;10;-2)",
        "datalog([x];x;1;10;2.5)", "datalog([x];x;10;1;2)",
        "data([x];x;0;10;0)", "data([x];x;0;10;-1)",
        "data([x];x;10;0;1)", "data([1/(x-1)];x;0;2;1)",
        "data([x;x^2];x;0;2;1)", "data([x;x^2];x;0;2;1)",
        "datalog([x;x^2];x;1;10;2)", "data([x=1];x;0;2;1)",
        "data([x->hex];x;0;2;1)", "data([x+];x;0;2;1)"
    };
    for (const QString &expression : invalid) {
        const int before = calc.datasets()->size();
        calc.setExpression(expression);
        require(!calc.evaluate() && calc.hasError() && calc.datasets()->size() == before,
                expression + " rejects without partial dataset");
    }
    calc.setExpression("2+2");
    require(calc.evaluate() && calc.result()->value().real() == 4, "recovery after failed dataset");
    calc.setExpression("10+");
    require(calc.evaluate(), "list before failed dataset");
    calc.setExpression("data([x+];x;0;2;1)");
    require(!calc.evaluate() && calc.hasError(), "list-producing dataset body rejected");
    calc.setExpression("0");
    require(calc.evaluate(), "existing list continues after the dataset error");
    calc.setExpression("");
    require(calc.result() && calc.result()->value().real() == 10,
            "failed dataset preserves an existing interactive list");
    calc.setExpression("x=7m");
    require(calc.evaluate(), "existing variable before invalid dataset");
    const int beforeInvalid = calc.datasets()->size();
    calc.setExpression("data([x->hex];x;0;2;1)");
    require(!calc.evaluate() && calc.hasError() && calc.datasets()->size() == beforeInvalid,
            "text-only body fails without a partial dataset");
    QCoreApplication::sendPostedEvents(nullptr, QEvent::DeferredDelete);
    calc.setExpression("x");
    require(calc.evaluate() && calc.result()->value().real() == 7
            && calc.result()->unit()->symbol() == "m", "failed dataset restores existing parameter variable");
    const int beforeNested = calc.datasets()->size();
    calc.setExpression("data([max(x;1)];x;0;2;1)");
    require(calc.evaluate() && calc.datasets()->size() == beforeNested + 1,
            "nested function argument semicolons remain valid");
    if (calc.datasets()->size() == beforeNested + 1) {
        const auto &values = calc.dataset(beforeNested)->data.at(1);
        require(values.size() == 3 && values.at(0).real() == 1 && values.at(1).real() == 1
                && values.at(2).real() == 2, "nested max sampling returns exact values");
    }
    QTextStream(stdout) << "Dataset sampling: " << checks << " checks, " << failures << " failures\n";
    return failures ? 1 : 0;
}
