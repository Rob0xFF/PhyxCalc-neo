#ifndef EDITORTHEME_H
#define EDITORTHEME_H

#include "global.h"
#include <QPalette>
#include <QTextFormat>
#include <cmath>

// Stored colours describe the user's scheme. Resolve them for the current
// palette only when painting; never write the adapted colours back to settings.
namespace EditorTheme {
enum { ErrorOutputProperty = QTextFormat::UserProperty + 1 };

inline QColor composite(const QColor &colour, const QColor &background)
{
    if (!colour.isValid())
        return background;
    const qreal a = colour.alphaF();
    return QColor::fromRgbF(colour.redF() * a + background.redF() * (1 - a),
                            colour.greenF() * a + background.greenF() * (1 - a),
                            colour.blueF() * a + background.blueF() * (1 - a));
}

inline double luminance(const QColor &colour)
{
    const auto linear = [](double channel) {
        return channel <= .04045 ? channel / 12.92 : std::pow((channel + .055) / 1.055, 2.4);
    };
    return .2126 * linear(colour.redF()) + .7152 * linear(colour.greenF()) + .0722 * linear(colour.blueF());
}

inline double contrast(const QColor &foreground, const QColor &background)
{
    const double a = luminance(composite(foreground, background));
    const double b = luminance(background);
    return (qMax(a, b) + .05) / (qMin(a, b) + .05);
}

inline QColor readableColour(QColor colour, const QColor &background)
{
    colour = composite(colour, background);
    if (contrast(colour, background) >= 4.5)
        return colour;
    const QColor target = contrast(Qt::white, background) > contrast(Qt::black, background)
            ? QColor(Qt::white) : QColor(Qt::black);
    // Keep a custom colour's character when possible, changing only its display
    // colour enough for normal-size text to remain legible on this background.
    for (int step = 1; step <= 100; ++step) {
        const qreal amount = step / 100.0;
        const QColor candidate = QColor::fromRgbF(
                    colour.redF() * (1 - amount) + target.redF() * amount,
                    colour.greenF() * (1 - amount) + target.greenF() * amount,
                    colour.blueF() * (1 - amount) + target.blueF() * amount);
        if (contrast(candidate, background) >= 4.5)
            return candidate;
    }
    return target;
}

inline colorSchemeItem defaultItem(int index)
{
    const QColor colours[] = {Qt::black, Qt::white, Qt::darkBlue, Qt::darkGreen,
                              Qt::darkGreen, Qt::darkYellow, Qt::black,
                              Qt::darkMagenta, Qt::darkRed, Qt::black, Qt::red};
    colorSchemeItem item = {colours[qBound(0, index, 10)], Qt::transparent, false, index == 6};
    if (index == 1)
        item.backgroundColor = QColor(144, 168, 192);
    return item;
}

inline colorSchemeItem storedItem(const QList<colorSchemeItem> &scheme, int index)
{
    return index < scheme.size() ? scheme.at(index) : defaultItem(index);
}

inline colorSchemeItem resolve(const colorSchemeItem &stored, int index, const QPalette &palette)
{
    colorSchemeItem result = stored;
    const auto original = defaultItem(index);
    const bool dark = luminance(palette.color(QPalette::Base)) < .3;
    if (index == 1 && stored.backgroundColor == original.backgroundColor)
        result.backgroundColor = palette.color(QPalette::Highlight);
    // The text background is already the editor's Base colour.
    if (index == 0)
        result.backgroundColor = Qt::transparent;
    const QColor background = composite(result.backgroundColor, palette.color(QPalette::Base));
    if (!stored.foregroundColor.isValid() || stored.foregroundColor.alpha() == 0) {
        result.foregroundColor = palette.color(QPalette::Text);
    } else if (stored.foregroundColor == original.foregroundColor) {
        const char *light[] = {nullptr, nullptr, "#174b9b", "#176132", "#176132", "#785400",
                               nullptr, "#84398d", "#a52e26", nullptr, "#b3261e"};
        const char *night[] = {nullptr, nullptr, "#92bcff", "#8bd49c", "#8bd49c", "#e7c875",
                               nullptr, "#dfa7ee", "#ffb29d", nullptr, "#ff9b98"};
        const char *semantic = (dark ? night : light)[qBound(0, index, 10)];
        result.foregroundColor = semantic ? QColor(semantic)
            : palette.color(index == 1 ? QPalette::HighlightedText : QPalette::Text);
    }
    result.foregroundColor = readableColour(result.foregroundColor, background);
    return result;
}

inline QPalette editorPalette(const QList<colorSchemeItem> &scheme, QPalette palette)
{
    const auto storedText = storedItem(scheme, 0);
    palette.setColor(QPalette::Base, composite(storedText.backgroundColor, palette.color(QPalette::Base)));
    const auto text = resolve(storedText, 0, palette);
    const auto selection = resolve(storedItem(scheme, 1), 1, palette);
    palette.setColor(QPalette::Text, text.foregroundColor);
    palette.setColor(QPalette::Highlight, composite(selection.backgroundColor, palette.color(QPalette::Base)));
    palette.setColor(QPalette::HighlightedText, selection.foregroundColor);
    return palette;
}

inline QPalette classicPalette(QPalette palette)
{
    const bool dark = luminance(palette.color(QPalette::Base)) < .3;
    palette.setColor(QPalette::Base, QColor(dark ? "#242522" : "#fffef5"));
    palette.setColor(QPalette::Text, QColor(dark ? "#f1efe6" : "#101010"));
    palette.setColor(QPalette::Window, QColor(dark ? "#292c27" : "#fafff4"));
    return editorPalette({}, palette);
}
}

#endif
