#include "PhyxEngine.h"
#include "Core/phyxcalculator.h"


#include "Compat/json.hpp"
#include "Compat/document.hpp"
#include <cstdlib>
#include <cstring>
#include <iomanip>
#include <memory>
#include <mutex>

namespace {
std::recursive_mutex engineMutex;
QString rawNumber(PhyxFloatDataType value)
{
    std::ostringstream stream;
    stream.imbue(std::locale::classic());
    stream << std::setprecision(std::numeric_limits<PhyxFloatDataType>::max_digits10) << value;
    return QString::fromStdString(stream.str());
}

struct Settings {
    int precision = 15;
    int unitMode = PhyxCalculator::MinimizeUnitOutputMode;
    int prefixMode = PhyxCalculator::UsePrefix;
    char format = 'g';
    QString imaginaryUnit = "i";
    QChar decimalSeparator;
    bool fractions = false;
    QString language = "en";
};

class Engine {
public:
    Engine() : cursor(&document) {
        const QString data = QString::fromStdString(phyxResources.at(":/settings/symbols.txt"));
        for (const auto &line : data.split('\n')) {
            const auto parts = line.split(';');
            if (parts.size() < 2 || parts.at(0).trimmed().isEmpty()) continue;
            for (const auto &name : parts.at(0).split(',')) symbols.append(qMakePair(name,parts.at(1)));
        }
        int maxSize=0;
        for(const auto &symbol:symbols)maxSize=std::max(maxSize,symbol.first.size());
        for(int length=1;length<=maxSize;++length)
            for(int i=0;i<symbols.size();++i)if(symbols.at(i).first.size()==length){const auto item=symbols.takeAt(i);symbols.insert(0,item);}
        reset();
    }


    QJsonObject request(const QJsonObject &request)
    {
        const auto options = request.value("settings").toObject();
        QString error;
        if (!configure(options, &error)) return failure(error);
        const QString op = request.value("op").toString("evaluate");
        if (op == "validateUnit" || op == "validateUnits") {
            QJsonArray candidate = request.contains("customUnits") ? request.value("customUnits").toArray() : customUnits;
            if (request.contains("customUnits") && !request.value("customUnits").isArray()) return failure("customUnits must be an array");
            if (request.contains("unit")) candidate.append(request.value("unit"));
            return validateUnits(candidate, nullptr, &error) ? QJsonObject{{"ok", true}} : failure(error);
        }
        if (request.contains("customUnits")) {
            if (!request.value("customUnits").isArray()) return failure("customUnits must be an array");
            auto candidate = request.value("customUnits").toArray();
            if (!validateUnits(candidate, calculator.get(), &error)) return failure(error);
            customUnits = candidate;
        }
        if (op == "reset" || (op == "evaluate" && request.value("reset").toBool(true))) reset();
        if (!startupError.isEmpty()) return failure(startupError);
        calculator->setDecimalSeparator(settings.decimalSeparator);
        if (op == "record") return record(request.value("text").toString());
        if (op == "evaluateLine") return evaluateLine(request.value("text").toString(),
            request.value("line").toInt(), request.value("advance").toBool(true), request.value("caret").toInt(-1));
        if (op == "evaluate") return evaluate(request.value("text").toString(), !request.value("reset").toBool(true));
        if (op == "snapshot" || op == "configure" || op == "reset") return snapshot();
        return failure("Unknown engine operation: " + op);
    }

private:
    Settings settings;
    std::unique_ptr<PhyxCalculator> calculator;
    QJsonArray customUnits;
    QList<QPair<QString,QString>> symbols;
    QString startupError;
    QTextDocument document;
    QTextCursor cursor;
    QJsonArray events;
    bool processingDocument = false;
    bool emittedResult = false;
    QString converted, outputText;
    int sourceLine = 0;
    int sourceOffset = 0;

    static QJsonObject failure(const QString &error) { return {{"ok", false}, {"error", error}}; }

    bool configure(const QJsonObject &o, QString *error)
    {
        Settings next = settings;
        if (o.contains("precision")) next.precision = o.value("precision").toInt(-1);
        if (o.contains("unitMode")) next.unitMode = o.value("unitMode").toInt(-1);
        if (o.contains("prefixMode")) next.prefixMode = o.value("prefixMode").toInt(-1);
        if (o.contains("format")) {
            const QString f = o.value("format").toString();
            next.format = f.size() == 1 ? f.at(0).toLatin1() : '\0';
        }
        if (o.contains("imaginaryUnit")) next.imaginaryUnit = o.value("imaginaryUnit").toString();
        if (o.contains("fractions")) next.fractions = o.value("fractions").toBool();
        if (o.contains("language")) next.language = o.value("language").toString();
        if (o.contains("decimalSeparator")) {
            const QString separator = o.value("decimalSeparator").toString();
            if (separator == "auto") next.decimalSeparator = QChar();
            else if (separator == "comma" || separator == ",") next.decimalSeparator = ',';
            else if (separator == "point" || separator == ".") next.decimalSeparator = '.';
            else { *error = "Invalid decimal separator"; return false; }
        }
        if (next.precision < 1 || next.precision > 21 || next.unitMode < 1 || next.unitMode > 3
            || next.prefixMode < 1 || next.prefixMode > 2 || !QString("gGeEfF").contains(next.format)
            || (next.imaginaryUnit != "i" && next.imaginaryUnit != "j")
            || (next.language != "de" && next.language != "en")) {
            *error = "Invalid engine settings"; return false;
        }
        settings = next;
        phyxLanguage = settings.language;
        return true;
    }

    bool validateUnits(const QJsonArray &entries, PhyxCalculator *target, QString *error)
    {
        if (entries.size() > 1024) { *error = "Es können höchstens 1024 eigene Einheiten gespeichert werden."; return false; }
        PhyxCalculator validator;
        int definitionErrors=0;
        validator.outputError = [&] { ++definitionErrors; };
        validator.loadFile(":/settings/definitions.txt");
        validator.outputError = [] {};
        if(definitionErrors){*error=QObject::tr("Die Standardeinheiten enthalten ungültige Definitionen.");return false;}
        static const QRegularExpression symbolPattern("^[\\p{L}][\\p{L}\\p{N}]{0,31}$");
        static const QRegularExpression controls("[\\x{0000}-\\x{001F}\\x{007F}]");
        static const QRegularExpression disallowed("[=;\\[\\]@#\"\\\\:<>?\\x{0000}-\\x{001F}\\x{007F}]");
        static const QRegularExpression volatileFunction("(?<![\\p{L}_])(?:rand|randi|randg|random|rnd|rndi|rndg|ans|now|time|date)(?![\\p{L}_])",QRegularExpression::CaseInsensitiveOption);
        const QSet<QString> reserved={"i","j","e","pi",QString::fromUtf8("π"),"rand","randi","randg","random","rnd","rndi","rndg","ans","now","time","date"};
        std::vector<std::unique_ptr<PhyxUnit>> resolved;
        for(const auto &item:entries){
            if(!item.isObject()){*error=QObject::tr("Ungültige Einheitendefinition.");return false;}
            const auto entry=item.toObject();
            if(!entry.value("symbol").isString()||!entry.value("definition").isString()
                ||(entry.contains("name")&&!entry.value("name").isString())){
                *error=QObject::tr("Die Datei mit eigenen Einheiten enthält einen ungültigen Eintrag.");return false;
            }
            const QString symbol=entry.value("symbol").toString().trimmed();
            QString name=entry.value("name").toString().trimmed();if(name.isEmpty())name=symbol;
            const QString definition=entry.value("definition").toString().trimmed();
            if(!symbolPattern.match(symbol).hasMatch()){*error=QObject::tr("Das Symbol muss mit einem Buchstaben beginnen und darf höchstens 32 Buchstaben oder Ziffern enthalten.");return false;}
            if(name.size()>100||controls.match(name).hasMatch()){*error=QObject::tr("Der Name darf höchstens 100 Zeichen und keine Zeilenumbrüche enthalten.");return false;}
            bool occupied=validator.units().contains(symbol)||validator.variables()->contains(symbol)||validator.constants()->contains(symbol)||reserved.contains(symbol.toLower())||validator.functions().contains(symbol,Qt::CaseInsensitive);
            const auto existingUnits=validator.units();
            for(const auto &prefix:validator.prefixes()){
                occupied|=!prefix.symbol.isEmpty()&&prefix.symbol==symbol;
                for(auto i=existingUnits.cbegin();i!=existingUnits.cend();++i)
                    if(prefix.unitGroup==i.value()->unitGroup()&&prefix.symbol+i.key()==symbol)occupied=true;
            }
            if(occupied){*error=QObject::tr("Das Symbol „%1“ ist bereits vergeben. Bestehende Einheiten werden nicht ersetzt.").arg(symbol);return false;}
            if(target&&!target->units().contains(symbol)&&(target->variables()->contains(symbol)||target->constants()->contains(symbol)||target->functions().contains(symbol))){
                *error=QObject::tr("Das Symbol „%1“ wird bereits in einem geöffneten Dokument verwendet.").arg(symbol);return false;
            }
            if(definition.isEmpty()||definition.size()>512||disallowed.match(definition).hasMatch()||definition.contains("++")||definition.contains("--")||definition.contains("//")||definition.contains("/*")||volatileFunction.match(definition).hasMatch()){
                *error=QObject::tr("Gib einen festen Zahlenwert mit Einheit ein, zum Beispiel 1,7018m. Zuweisungen, Befehle und Zufallswerte sind nicht erlaubt.");return false;
            }
            for(const auto &function:validator.functions())if(validator.function(function)&&definition.contains(function)){
                *error=QObject::tr("Eigene Funktionen sind in dauerhaften Einheitendefinitionen nicht erlaubt.");return false;
            }
            validator.setExpression(definition);
            int resultCount=0;validator.outputResult=[&]{++resultCount;};
            const bool evaluated=validator.evaluate();validator.outputResult=[]{};
            if(!evaluated||validator.hasError()){*error=QObject::tr("Ungültige Definition für „%1“: %2").arg(symbol).arg(validator.errorString());return false;}
            if(resultCount!=1||!validator.result()){*error=QObject::tr("Die Definition muss einen vollständigen einzelnen Wert ergeben, zum Beispiel 1,7018m.");return false;}
            PhyxVariable canonical;PhyxVariable::copyVariable(validator.result(),&canonical);canonical.unit()->simplify();
            const auto value=canonical.value();
            if(value.imag()!=0||!PhyxNumeric::isfinite(value.real())||value.real()<=0){*error=QObject::tr("Eine Einheit braucht einen positiven, endlichen reellen Umrechnungsfaktor.");return false;}
            PhyxUnit unit;unit.setSymbol(symbol);unit.setName(name);unit.setPowers(canonical.unit()->powers());unit.setScaleFactor(value.real());
            if(!validator.installCustomUnit(&unit)){*error=QObject::tr("Die Einheit „%1“ konnte nicht angelegt werden.").arg(symbol);return false;}
            resolved.emplace_back(new PhyxUnit);
            PhyxUnit::copyUnit(&unit,resolved.back().get());
        }
        // Validate the complete candidate list before changing a live document.
        if(target)for(const auto &unit:resolved)
            if(!target->units().contains(unit->symbol())&&!target->installCustomUnit(unit.get())){
                *error=QObject::tr("Die Einheit „%1“ konnte nicht angelegt werden.").arg(unit->symbol());return false;
            }
        return true;
    }

    void reset()
    {
        processingDocument = false;
        calculator.reset(new PhyxCalculator);
        startupError.clear();
        int definitionErrors = 0;
        calculator->outputError = [&] { ++definitionErrors; };
        QFile definitions(":/settings/definitions.txt");
        if (!definitions.open(QIODevice::ReadOnly)) startupError = "Missing standard definitions";
        else calculator->loadFile(":/settings/definitions.txt");
        calculator->outputError = [] {};
        if (definitionErrors) startupError = QString("%1 errors in standard definitions").arg(definitionErrors);
        if (startupError.isEmpty() && !customUnits.isEmpty()) validateUnits(customUnits, calculator.get(), &startupError);
        calculator->setDecimalSeparator(settings.decimalSeparator);
        calculator->outputResult = [&] {
            emittedResult = true;
            if (processingDocument) {
                const auto result = formatted(calculator->result());
                emitEvent("result", "=" + result.value + result.unit);
            }
        };
        calculator->outputConverted = [&](const QString &text) {
            converted = text;
            if (processingDocument) emitEvent("result", "=" + formatted(calculator->result()).value + text);
        };
        calculator->outputText = [&](const QString &text) {
            outputText = text;
            if (processingDocument) emitEvent("text", "=" + text);
        };
        calculator->outputError = [&] {
            if (processingDocument) emitEvent("error", "=> " + calculator->errorString().toHtmlEscaped());
        };
    }

    PhyxCalculator::ResultVariable formatted(PhyxVariable *variable) const
    {
        return calculator->formatVariable(variable, static_cast<PhyxCalculator::OutputMode>(settings.unitMode),
            static_cast<PhyxCalculator::PrefixMode>(settings.prefixMode), settings.precision,
            settings.format, settings.imaginaryUnit, settings.fractions);
    }

    QString scalar(PhyxFloatDataType value) const
    {
        return PhyxCalculator::complexToString(value, settings.precision, settings.format,
            settings.imaginaryUnit, false, settings.fractions, calculator->decimalSeparator());
    }

    void emitEvent(const QString &kind, const QString &html)
    {
        // Same block replacement rules as LineParser::insertOutput, using our
        // independent plain UTF-16 document model without a GUI dependency.
        cursor.clearSelection();
        const QTextBlock block = cursor.block();
        QTextBlock outputBlock;
        if (block.text().trimmed().isEmpty() && block.previous().isValid()
            && block.previous().text().trimmed().startsWith('=')) outputBlock = block.previous();
        else if (block.text().isEmpty()) outputBlock = block;
        else if (block.next().isValid() && (block.next().text().isEmpty()
            || block.next().text().trimmed().startsWith('='))) outputBlock = block.next();
        if (outputBlock.isValid()) {
            cursor.setPosition(outputBlock.position());
            cursor.movePosition(QTextCursor::EndOfBlock, QTextCursor::KeepAnchor);
            cursor.removeSelectedText();
        } else {
            cursor.movePosition(QTextCursor::EndOfBlock);
            cursor.insertBlock();
        }
        cursor.insertHtml(html);
        QJsonObject event{{"kind", kind}, {"text", cursor.block().text()}, {"line", sourceLine},
                          {"start", sourceOffset + calculator->errorStartPosition()},
                          {"end", sourceOffset + calculator->errorEndPosition()}};
        if (kind == "error") event["code"] = calculator->errorNumber();
        events.append(event);
    }

    QString expression(bool *commentOnly) const
    {
        bool inComment = false;
        const QTextBlock current = cursor.block();
        for (QTextBlock block = document.firstBlock(); block.isValid(); block = block.next()) {
            QString expression = block.text();
            bool quoted = false, sawComment = inComment;
            const bool resultLine = !inComment && expression.trimmed().startsWith('=');
            if (!resultLine) {
                for (int i = 0; i < expression.size(); ++i) {
                    if (inComment) {
                        if (expression.mid(i, 2) == "*/") {
                            expression[i] = ' '; expression[++i] = ' '; inComment = false;
                        } else expression[i] = ' ';
                    } else if (expression.at(i) == '"') quoted = !quoted;
                    else if (!quoted && expression.mid(i, 2) == "//") {
                        expression.replace(i, expression.size() - i, QString(expression.size() - i, ' '));
                        sawComment = true; break;
                    } else if (!quoted && expression.mid(i, 2) == "/*") {
                        expression[i] = ' '; expression[++i] = ' '; inComment = true; sawComment = true;
                    }
                }
            }
            if (block == current) {
                *commentOnly = sawComment && expression.trimmed().isEmpty();
                return expression.trimmed();
            }
        }
        *commentOnly = false;
        return {};
    }

    void nextLine()
    {
        cursor.movePosition(QTextCursor::EndOfBlock);
        if (cursor.atEnd()) cursor.insertText("\n");
        else cursor.movePosition(QTextCursor::NextBlock);
    }

    QJsonObject evaluate(const QString &text, bool allowEmpty)
    {
        events = {};
        document.setPlainText(text);
        cursor = QTextCursor(&document);
        processingDocument = true;
        if (!document.isEmpty() || allowEmpty) {
            for (;;) {
                const QTextBlock block = cursor.block();
                const bool lastInputBlock = !block.next().isValid();
                const bool lastEmptyBlock = lastInputBlock && block.text().isEmpty();
                sourceLine = block.blockNumber();
                sourceOffset = block.position();
                QString line = block.text().trimmed();
                const QString oldLine = line;
                for (const auto &symbol : symbols) line.replace(symbol.first, symbol.second, Qt::CaseSensitive);
                if (line != oldLine) {
                    cursor.movePosition(QTextCursor::StartOfBlock);
                    cursor.movePosition(QTextCursor::EndOfBlock, QTextCursor::KeepAnchor);
                    cursor.insertText(line);
                }
                bool commentOnly = false;
                const QString source = expression(&commentOnly);
                if ((line.isEmpty() || line.at(0) != '=') && !commentOnly) {
                    calculator->setExpression(source);
                    if (!calculator->expression().isEmpty()) calculator->evaluate();
                }
                if (!lastEmptyBlock) nextLine();
                if (lastInputBlock) {
                    if (lastEmptyBlock && !document.lastBlock().text().isEmpty()) {
                        cursor.movePosition(QTextCursor::End); nextLine();
                    }
                    break;
                }
            }
        }
        processingDocument = false;
        auto result = snapshot();
        result["source"] = text;
        result["transcript"] = document.toPlainText();
        result["events"] = events;
        bool success = true;
        for (const auto &event : events) success &= event.toObject().value("kind").toString() != "error";
        result["ok"] = success;
        return result;
    }

    QJsonObject evaluateLine(const QString &text, int lineIndex, bool advance, int caret)
    {
        events = {};
        document.setPlainText(text);
        QTextBlock block = document.firstBlock();
        for (int i=0;i<lineIndex&&block.isValid();++i) block=block.next();
        if (lineIndex<0||!block.isValid()) return failure("Invalid document line");
        cursor=QTextCursor(&document);cursor.setPosition(block.position());
        if(caret>=block.position()&&caret<=block.position()+block.text().size())cursor.setPosition(caret);
        processingDocument=true;sourceLine=lineIndex;sourceOffset=block.position();
        QString line=block.text().trimmed();const QString oldLine=line;
        for(const auto &symbol:symbols)line.replace(symbol.first,symbol.second,Qt::CaseSensitive);
        if(line!=oldLine){cursor.movePosition(QTextCursor::StartOfBlock);cursor.movePosition(QTextCursor::EndOfBlock,QTextCursor::KeepAnchor);cursor.insertText(line);}
        const int previousPosition=cursor.position();
        bool commentOnly=false;const QString source=expression(&commentOnly);
        if((line.isEmpty()||line.at(0)!='=')&&!commentOnly){
            calculator->setExpression(source);
            if(!calculator->expression().isEmpty())calculator->evaluate();
        }
        if(advance)nextLine();
        else cursor.setPosition(previousPosition);
        processingDocument=false;
        auto result=snapshot();result["source"]=text;result["transcript"]=document.toPlainText();
        result["events"]=events;result["caret"]=cursor.position();
        bool success=true;for(const auto &event:events)success&=event.toObject().value("kind").toString()!="error";
        result["ok"]=success;return result;
    }

    QJsonArray variableList(PhyxVariableManager::PhyxVariableMap *variables) const
    {
        QJsonArray list;
        for (auto it = variables->cbegin(); it != variables->cend(); ++it) {
            const auto display = formatted(it.value());
            list.append(QJsonObject{{"name", it.key()}, {"symbol", it.key()}, {"value", display.value},
                {"unit", display.unit}, {"dimension", it.value()->unit()->dimensionString()},
                {"real", rawNumber(it.value()->value().real())}, {"imag", rawNumber(it.value()->value().imag())}});
        }
        return list;
    }

    QJsonObject snapshot() const
    {
        QJsonObject result{{"ok", true}, {"variables", variableList(calculator->variables())},
                           {"constants", variableList(calculator->constants())}};
        QJsonArray units;
        const auto map = calculator->units();
        for (auto it = map.cbegin(); it != map.cend(); ++it) {
            const auto unit = it.value();
            units.append(QJsonObject{{"name", unit->name()}, {"symbol", unit->preferedPrefix() + it.key()},
                {"dimension", unit->dimensionString()}, {"value", scalar(unit->scaleFactor())},
                {"factor", scalar(unit->scaleFactor())}, {"offset", scalar(unit->offset())}, {"group", unit->unitGroup()}});
        }
        result["units"] = units;
        QJsonArray functions;
        for (const auto &name : calculator->functions()) {
            const auto function = calculator->function(name);
            functions.append(QJsonObject{{"name", name}, {"symbol", name},
                {"parameters", function ? QJsonArray::fromStringList(function->parameters) : QJsonArray()},
                {"definition", function ? function->expression : QString()}});
        }
        result["functions"] = functions;
        QJsonArray datasets;
        for (const auto *dataset : *calculator->datasets()) {
            QJsonArray columns, unitNames, points;
            for (const auto &column : dataset->data) {
                QJsonArray values;
                for (const auto &value : column)
                    values.append(QJsonObject{{"real", rawNumber(value.real())}, {"imag", rawNumber(value.imag())}});
                columns.append(values);
            }
            for (auto *unit : dataset->unit) unitNames.append(unit->symbol());
            if(dataset->data.size()>=2)
                for(int i=0;i<std::min(dataset->data.at(0).size(),dataset->data.at(1).size());++i)
                    points.append(QJsonObject{{"x",rawNumber(dataset->data.at(0).at(i).real())},
                        {"y",rawNumber(dataset->data.at(1).at(i).real())},
                        {"imagX",rawNumber(dataset->data.at(0).at(i).imag())},
                        {"imagY",rawNumber(dataset->data.at(1).at(i).imag())}});
            datasets.append(QJsonObject{{"name", dataset->name}, {"columns", columns}, {"units", unitNames},
                {"points",points}, {"logarithmic", dataset->type == PhyxVariableManager::LogarithmicDataset}});
        }
        result["datasets"] = datasets;
        result["precisionBits"] = std::numeric_limits<PhyxFloatDataType>::digits;
        result["decimalSeparator"] = QString(calculator->decimalSeparator());
        return result;
    }

    QJsonObject record(const QString &expression)
    {
        converted.clear(); outputText.clear(); emittedResult = false;
        calculator->setExpression(expression);
        const bool success = calculator->evaluate() && !calculator->hasError();
        QJsonObject result{{"expression", expression}, {"ok", success}, {"converted", converted}, {"text", outputText}};
        if (!success) result["error"] = calculator->errorString();
        if (success && (emittedResult || !converted.isEmpty()) && calculator->result()) {
            auto *value = calculator->result();
            result["real"] = rawNumber(value->value().real());
            result["imag"] = rawNumber(value->value().imag());
            result["formatted_number"] = PhyxCalculator::complexToString(value->value(), settings.precision,
                'g', "i", false, false, calculator->decimalSeparator());
            result["unit"] = value->unit()->symbol();
            QJsonObject dimensions;
            for (auto it = value->unit()->powers()->cbegin(); it != value->unit()->powers()->cend(); ++it)
                dimensions[it.key()] = rawNumber(it.value());
            result["dimensions"] = dimensions;
            auto canonical = value->value();
            for (const auto &component : value->unit()->compounds()) {
                if (component.power == 0) continue;
                canonical *= PhyxNumeric::pow(component.unit->scaleFactor(), component.power);
                canonical -= component.unit->offset();
            }
            result["si_real"] = rawNumber(canonical.real()); result["si_imag"] = rawNumber(canonical.imag());
            for (int mode = 1; mode <= 3; ++mode) {
                const auto formatted = calculator->formatVariable(value, static_cast<PhyxCalculator::OutputMode>(mode),
                    PhyxCalculator::UseNoPrefix, settings.precision, 'g', "i", false);
                result[QString("format%1").arg(mode)] = formatted.value + formatted.unit;
            }
            const auto prefixed = calculator->formatVariable(value, PhyxCalculator::MinimizeUnitOutputMode,
                PhyxCalculator::UsePrefix, settings.precision, 'g', "i", false);
            result["prefixed"] = prefixed.value + prefixed.unit;
            const auto fraction = calculator->formatVariable(value, PhyxCalculator::MinimizeUnitOutputMode,
                PhyxCalculator::UseNoPrefix, settings.precision, 'g', "i", true);
            result["fraction"] = fraction.value + fraction.unit;
        }
        return result;
    }
};
}

extern "C" void *phyx_engine_create()
{
    std::lock_guard<std::recursive_mutex> lock(engineMutex);
    try { return new Engine; } catch (...) { return nullptr; }
}
extern "C" void phyx_engine_destroy(void *engine) { std::lock_guard<std::recursive_mutex> lock(engineMutex); delete static_cast<Engine *>(engine); QObject::collectDeferred(); }
extern "C" char *phyx_engine_request(void *engine, const char *json)
{
    std::lock_guard<std::recursive_mutex> lock(engineMutex);
    QJsonObject response;
    try {
        QJsonParseError error;
        const auto request = QJsonDocument::fromJson(QByteArray(json ? json : ""), &error);
        if (!engine || error.error != QJsonParseError::NoError || !request.isObject())
            response = {{"ok", false}, {"error", "Invalid engine handle or JSON request"}};
        else response = static_cast<Engine *>(engine)->request(request.object());
        QObject::collectDeferred();
    } catch (const std::exception &error) {
        response = {{"ok", false}, {"error", QString::fromUtf8(error.what())}};
    } catch (...) { response = {{"ok", false}, {"error", "Unknown engine failure"}}; }
    const auto bytes = QJsonDocument(response).toJson(QJsonDocument::Compact);
    char *copy = static_cast<char *>(std::malloc(static_cast<size_t>(bytes.size()) + 1));
    if (copy) { std::memcpy(copy, bytes.constData(), bytes.size()); copy[bytes.size()] = '\0'; }
    return copy;
}
extern "C" void phyx_engine_free(char *json) { std::free(json); }
