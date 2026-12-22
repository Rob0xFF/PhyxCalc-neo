// Test-only reference: runs the existing Qt desktop document path unchanged.
// This executable and its Qt/Qwt dependencies are never shipped in the native app.
#include "lineparser.h"
#include <QApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSignalBlocker>
#include <QTextStream>
#include <QTextDocument>
#include <memory>
#include <iomanip>

static QString rawNumber(const PhyxFloatDataType &value)
{
    std::ostringstream stream;
    stream.imbue(std::locale::classic());
    stream << std::setprecision(std::numeric_limits<PhyxFloatDataType>::max_digits10) << value;
    return QString::fromStdString(stream.str());
}

static QJsonArray datasetRecords(PhyxCalculator *calculator)
{
    QJsonArray datasets;
    for (const auto *dataset : *calculator->datasets()) {
        QJsonArray columns, units;
        for (const auto &column : dataset->data) {
            QJsonArray values;
            for (const auto &value : column)
                values.append(QJsonObject{{"real", rawNumber(value.real())}, {"imag", rawNumber(value.imag())}});
            columns.append(values);
        }
        for (auto *unit : dataset->unit) units.append(unit->symbol());
        datasets.append(QJsonObject{{"name", dataset->name}, {"columns", columns}, {"units", units},
            {"logarithmic", dataset->type == PhyxVariableManager::LogarithmicDataset}});
    }
    return datasets;
}

static QJsonObject evaluate(const QJsonObject &request)
{
    const QJsonObject options = request.value("settings").toObject();
    AppSettings settings = {};
    settings.output.unitMode = options.value("unitMode").toInt(1);
    settings.output.prefixMode = options.value("prefixMode").toInt(1);
    settings.output.numbers.decimalPrecision = options.value("precision").toInt(15);
    const QString mark = options.value("decimalSeparator").toString("auto");
    settings.output.numbers.decimalSeparator = mark == "comma" ? QChar(',') : mark == "point" ? QChar('.') : QChar();
    settings.output.numbers.format = options.value("format").toString("g").at(0).toLatin1();
    settings.output.imaginaryUnit = options.value("imaginaryUnit").toString("i");
    settings.output.numbers.useFractions = options.value("fractions").toBool(false);
    settings.textEditor.font = QFont("Arial", 12);
    QTextEdit edit;
    UnitLoader loader;
    loader.loadSymbols(":/settings/");
    LineParser parser;
    parser.setCalculationEdit(&edit);
    parser.setUnitLoader(&loader);
    parser.setAppSettings(&settings);
    std::unique_ptr<PlotWindow> plot;
    if (request.value("datasets").toBool()) {
        plot.reset(new PlotWindow);
        parser.setPlotWindow(plot.get());
    }
    auto *calculator = parser.phyxCalculator();
    {
        QSignalBlocker silence(calculator);
        calculator->loadFile(":/settings/definitions.txt");
    }
    QJsonArray events;
    bool ok = true;
    auto add = [&](const QString &kind, const QString &text) {
        events.append(QJsonObject{{"kind", kind}, {"text", text}});
    };
    auto formatted = [&]() {
        return calculator->formatVariable(calculator->result(),
            static_cast<PhyxCalculator::OutputMode>(settings.output.unitMode),
            static_cast<PhyxCalculator::PrefixMode>(settings.output.prefixMode),
            settings.output.numbers.decimalPrecision, settings.output.numbers.format,
            settings.output.imaginaryUnit, settings.output.numbers.useFractions);
    };
    QObject::connect(calculator, &PhyxCalculator::outputResult, [&]() {
        const auto result = formatted();
        add("result", "=" + result.value + result.unit);
    });
    QObject::connect(calculator, &PhyxCalculator::outputConverted, [&](const QString &target) {
        add("result", "=" + formatted().value + target);
    });
    QObject::connect(calculator, &PhyxCalculator::outputText, [&](const QString &text) {
        add("text", "=" + text);
    });
    QObject::connect(calculator, &PhyxCalculator::outputError, [&]() {
        ok = false;
        add("error", "=> " + calculator->errorString());
    });
    if (request.contains("steps")) {
        QJsonArray results;
        for (const auto &stepValue : request.value("steps").toArray()) {
            const auto step = stepValue.toObject();
            events = {}; ok = true;
            edit.setPlainText(step.value("text").toString());
            const QTextBlock block = edit.document()->findBlockByNumber(step.value("line").toInt());
            if (!block.isValid()) return {{"ok", false}, {"error", "Invalid document line"}};
            QTextCursor cursor(edit.document());
            cursor.setPosition(step.value("caret").toInt(block.position()));
            edit.setTextCursor(cursor);
            parser.parseLine(step.value("advance").toBool(true));
            results.append(QJsonObject{{"ok", ok}, {"transcript", edit.toPlainText()},
                                       {"events", events}, {"caret", edit.textCursor().position()}});
        }
        return {{"steps", results}};
    }
    edit.setPlainText(request.value("text").toString());
    parser.parseAll();
    const QString transcript = edit.toPlainText();
    const QJsonArray firstEvents = events;
    const QJsonArray firstDatasets = datasetRecords(calculator);
    events = {};
    parser.parseAll();
    return {{"ok", ok}, {"transcript", transcript}, {"events", firstEvents}, {"datasets", firstDatasets},
            {"recalculated", edit.toPlainText()}, {"recalculatedEvents", events}};
}

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QTextStream input(stdin), output(stdout);
    input.setCodec("UTF-8"); output.setCodec("UTF-8");
    for (QString line; input.readLineInto(&line); ) {
        QJsonParseError error;
        const auto document = QJsonDocument::fromJson(line.toUtf8(), &error);
        if (error.error != QJsonParseError::NoError || !document.isObject()) return 2;
        output << QJsonDocument(evaluate(document.object())).toJson(QJsonDocument::Compact) << '\n';
        output.flush();
        QCoreApplication::sendPostedEvents(nullptr, QEvent::DeferredDelete);
    }
}
