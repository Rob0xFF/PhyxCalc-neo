#ifndef FORMTHEME_H
#define FORMTHEME_H

#include "editortheme.h"
#include <QPalette>
#include <QString>

// Shared styling only for dropdown and numeric step controls. Callers retain ownership of their
// layout, palette, other controls and application-specific styles.
namespace FormTheme {
inline QString comboBoxStyleSheet(const QPalette &palette, bool modern = false)
{
    const bool dark = EditorTheme::luminance(palette.color(QPalette::Base)) < .3;
    const QColor base = palette.color(QPalette::Base);
    const QColor text = EditorTheme::readableColour(palette.color(QPalette::Text), base);
    const QColor border(modern ? (dark ? "#65788e" : "#9caec2") : (dark ? "#7a9484" : "#81988c"));
    const QColor disabled(modern ? (dark ? "#2b394d" : "#e3eaf3") : (dark ? "#354039" : "#e4e9e2"));
    const QColor muted = EditorTheme::readableColour(modern ? palette.color(QPalette::PlaceholderText) : QColor(dark ? "#b1c2b7" : "#566b60"), disabled);
    const QColor accent = palette.color(QPalette::Highlight);
    const QColor selected = EditorTheme::readableColour(palette.color(QPalette::HighlightedText), accent);
    return QString(
        "QComboBox { combobox-popup: 0; background: %1; color: %2; border: 1px solid %3; border-radius: 5px;"
        " min-height: 24px; padding: 3px 33px 3px 8px; selection-background-color: %4; selection-color: %5; }"
        "QComboBox:hover:enabled { border-color: %4; }"
        "QComboBox:focus { border: 2px solid %4; padding: 2px 32px 2px 7px; }"
        "QComboBox::drop-down { subcontrol-origin: padding; subcontrol-position: top right;"
        " width: 27px; border: 0; border-left: 1px solid %3; border-top-right-radius: 4px;"
        " border-bottom-right-radius: 4px; background: transparent; }"
        "QComboBox::down-arrow { image: url(:/icons/form-chevron-%6); width: 12px; height: 12px; }"
        "QComboBox:disabled { background: %7; color: %8; border-color: %3; }"
        "QComboBox::down-arrow:disabled { image: url(:/icons/form-chevron-%6-disabled); }"
        "QComboBox QAbstractItemView { background: %1; color: %2; border: 1px solid %3;"
        " selection-background-color: %4; selection-color: %5; outline: 0; }")
        .arg(base.name(), text.name(), border.name(), accent.name(), selected.name(),
             dark ? "dark" : "light", disabled.name(), muted.name());
}

inline QString spinBoxStyleSheet(const QPalette &palette, bool modern = false)
{
    const bool dark = EditorTheme::luminance(palette.color(QPalette::Base)) < .3;
    const QColor base = palette.color(QPalette::Base);
    const QColor text = EditorTheme::readableColour(palette.color(QPalette::Text), base);
    const QColor border(modern ? (dark ? "#65788e" : "#9caec2") : (dark ? "#7a9484" : "#81988c"));
    const QColor disabled(modern ? (dark ? "#2b394d" : "#e3eaf3") : (dark ? "#354039" : "#e4e9e2"));
    const QColor muted = EditorTheme::readableColour(modern ? palette.color(QPalette::PlaceholderText) : QColor(dark ? "#b1c2b7" : "#566b60"), disabled);
    const QColor accent = palette.color(QPalette::Highlight);
    const QColor selected = EditorTheme::readableColour(palette.color(QPalette::HighlightedText), accent);
    return QString(
        "QAbstractSpinBox { background: %1; color: %2; border: 1px solid %3; border-radius: 5px;"
        " min-height: 24px; padding: 3px 33px 3px 8px; selection-background-color: %4; selection-color: %5; }"
        "QAbstractSpinBox:focus { border: 2px solid %4; padding: 2px 32px 2px 7px; }"
        "QAbstractSpinBox::up-button { subcontrol-origin: border; subcontrol-position: top right;"
        " width: 27px; height: 16px; border: 0; border-left: 1px solid %3; border-bottom: 1px solid %3;"
        " border-top-right-radius: 4px; background: transparent; }"
        "QAbstractSpinBox::down-button { subcontrol-origin: border; subcontrol-position: bottom right;"
        " width: 27px; height: 16px; border: 0; border-left: 1px solid %3;"
        " border-bottom-right-radius: 4px; background: transparent; }"
        "QAbstractSpinBox::up-arrow { image: url(:/icons/form-chevron-up-%6); width: 10px; height: 10px; }"
        "QAbstractSpinBox::down-arrow { image: url(:/icons/form-chevron-%6); width: 10px; height: 10px; }"
        "QAbstractSpinBox:disabled { background: %7; color: %8; border-color: %3; }"
        "QAbstractSpinBox::up-arrow:disabled, QAbstractSpinBox::up-arrow:off { image: url(:/icons/form-chevron-up-%6-disabled); }"
        "QAbstractSpinBox::down-arrow:disabled, QAbstractSpinBox::down-arrow:off { image: url(:/icons/form-chevron-%6-disabled); }")
        .arg(base.name(), text.name(), border.name(), accent.name(), selected.name(),
             dark ? "dark" : "light", disabled.name(), muted.name());
}

inline QString controlsStyleSheet(const QPalette &palette, bool modern = false)
{
    return comboBoxStyleSheet(palette, modern) + spinBoxStyleSheet(palette, modern);
}
}
#endif
