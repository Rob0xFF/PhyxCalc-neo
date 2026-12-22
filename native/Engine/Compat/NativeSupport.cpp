#include "NativeSupport.h"
#include "../Core/Translations.h"
QString phyxTranslate(const char *text)
{
    if (phyxLanguage != "de") {
        const auto found=phyxEnglish.find(text);
        return found==phyxEnglish.end()?QString(text):QString(found->second);
    }
    const auto found = phyxGerman.find(text);
    return found == phyxGerman.end() ? QString(text) : QString(found->second);
}
