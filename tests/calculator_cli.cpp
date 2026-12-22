#include "phyxcalculator.h"
#include <QCoreApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTextStream>
#include <iomanip>
#include <limits>
#include <locale>

static QString number(PhyxFloatDataType value)
{
    std::ostringstream stream;
    stream.imbue(std::locale::classic());
    stream << std::setprecision(std::numeric_limits<PhyxFloatDataType>::max_digits10) << value;
    return QString::fromStdString(stream.str());
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    PhyxCalculator calculator;
    int definitionErrors = 0;
    auto connection = QObject::connect(&calculator, &PhyxCalculator::outputError,
                                      [&]() { ++definitionErrors; });
    calculator.loadFile(":/settings/definitions.txt");
    QObject::disconnect(connection);
    if (definitionErrors) {
        QTextStream(stderr) << definitionErrors << " definition errors\n";
        return 2;
    }
    QString converted;
    QString outputText;
    bool emittedResult = false;
    int precision = 15;
    QObject::connect(&calculator, &PhyxCalculator::outputConverted,
                     [&](QString text) { converted = text; });
    QObject::connect(&calculator, &PhyxCalculator::outputResult,
                     [&]() { emittedResult = true; });
    QObject::connect(&calculator, &PhyxCalculator::outputText,
                     [&](QString text) { outputText = text; });
    QTextStream output(stdout);
    for (const QString &expression : app.arguments().mid(1)) {
        if (expression.startsWith("--precision=")) {
            bool ok = false;
            precision = expression.mid(QString("--precision=").size()).toInt(&ok);
            if (!ok || precision < 1 || precision > 21) {
                QTextStream(stderr) << "Expected --precision=1 through 21\n";
                return 2;
            }
            continue;
        }
        if (expression.startsWith("--decimal-separator=")) {
            const QString separator = expression.mid(QString("--decimal-separator=").size());
            if (separator != "comma" && separator != "point" && separator != "auto") {
                QTextStream(stderr) << "Expected --decimal-separator=auto, comma or point\n";
                return 2;
            }
            calculator.setDecimalSeparator(separator == "auto" ? QChar() : separator == "comma" ? QChar(',') : QChar('.'));
            continue;
        }
        converted.clear();
        outputText.clear();
        emittedResult = false;
        calculator.setExpression(expression);
        bool success = calculator.evaluate() && !calculator.hasError();
        QJsonObject record;
        record["expression"] = expression;
        record["ok"] = success;
        if (!success) record["error"] = calculator.errorString();
        record["converted"] = converted;
        record["text"] = outputText;
        if (success && (emittedResult || !converted.isEmpty()) && calculator.result()) {
            PhyxVariable *result = calculator.result();
            record["real"] = number(result->value().real());
            record["imag"] = number(result->value().imag());
            record["formatted_number"] = PhyxCalculator::complexToString(
                result->value(), precision, 'g', "i", false, false, calculator.decimalSeparator());
            record["unit"] = result->unit()->symbol();
            QJsonObject dimensions;
            for (auto it = result->unit()->powers()->cbegin(); it != result->unit()->powers()->cend(); ++it)
                dimensions[it.key()] = number(it.value());
            record["dimensions"] = dimensions;
            // Independent value-to-SI calculation; do not use simplify/convertTo here.
            auto canonical = result->value();
            for (const auto &component : result->unit()->compounds()) {
                if (component.power == 0) continue;
                canonical *= PhyxNumeric::pow(component.unit->scaleFactor(), component.power);
                canonical -= component.unit->offset();
            }
            record["si_real"] = number(canonical.real());
            record["si_imag"] = number(canonical.imag());
            for (int mode = 1; mode <= 3; ++mode) {
                auto formatted = calculator.formatVariable(result, static_cast<PhyxCalculator::OutputMode>(mode),
                    PhyxCalculator::UseNoPrefix, precision, 'g', "i", false);
                record[QString("format%1").arg(mode)] = formatted.value + formatted.unit;
            }
            auto prefixed = calculator.formatVariable(result, PhyxCalculator::MinimizeUnitOutputMode,
                    PhyxCalculator::UsePrefix, precision, 'g', "i", false);
            record["prefixed"] = prefixed.value + prefixed.unit;
            auto fraction = calculator.formatVariable(result, PhyxCalculator::MinimizeUnitOutputMode,
                    PhyxCalculator::UseNoPrefix, precision, 'g', "i", true);
            record["fraction"] = fraction.value + fraction.unit;
        }
        output << QJsonDocument(record).toJson(QJsonDocument::Compact) << '\n';
        output.flush();
        QCoreApplication::sendPostedEvents(nullptr, QEvent::DeferredDelete);
    }
}
