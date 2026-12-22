#include "PhyxEngine.h"
#include "Compat/json.hpp"
#include <iostream>

int main(int argc, char **argv)
{
    void *engine = phyx_engine_create();
    if (!engine) return 2;
    auto send = [&](const QJsonObject &request) {
        const auto bytes = QJsonDocument(request).toJson(QJsonDocument::Compact);
        char *reply = phyx_engine_request(engine, bytes.constData());
        if (!reply) return false;
        std::cout << reply << '\n' << std::flush; phyx_engine_free(reply); return true;
    };
    if (argc > 1) {
        QJsonObject settings;
        for (int i=1;i<argc;++i) {
            const QString expression=QString::fromUtf8(argv[i]);
            if (expression=="--record") continue;
            if (expression.startsWith("--precision=")) {
                bool valid=false;const int precision=expression.mid(12).toInt(&valid);
                if(!valid||precision<1||precision>21){std::cerr<<"Expected --precision=1 through 21\n";phyx_engine_destroy(engine);return 2;}
                settings["precision"] = precision;continue;
            }
            if (expression.startsWith("--decimal-separator=")) {
                const QString mark=expression.mid(20);
                if(mark!="auto"&&mark!="comma"&&mark!="point"){
                    std::cerr<<"Expected --decimal-separator=auto, comma or point\n";phyx_engine_destroy(engine);return 2;
                }
                settings["decimalSeparator"] = mark;continue;
            }
            if (!send({{"op", "record"}, {"text", expression}, {"settings", settings}})) return 2;
        }
    } else {
        std::string line;
        while (std::getline(std::cin,line)) {
            char *reply = phyx_engine_request(engine, line.c_str());
            if (!reply) return 2;
            std::cout << reply << '\n' << std::flush; phyx_engine_free(reply);
        }
    }
    phyx_engine_destroy(engine);
    return 0;
}
