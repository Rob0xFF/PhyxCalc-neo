#ifndef MODERNTHEME_H
#define MODERNTHEME_H
#include "editortheme.h"
#include "formtheme.h"
#include <QApplication>
#include <QDynamicPropertyChangeEvent>
#include <QWidget>
#include <QStyle>
#include <QTimer>

namespace ModernTheme {
inline bool enabled(const QWidget *widget = nullptr) {
    for (auto *owner = widget; owner; owner = owner->parentWidget())
        if (owner->property("modernAppearance").isValid()) return owner->property("modernAppearance").toBool();
    return !qApp->property("modernAppearance").isValid() || qApp->property("modernAppearance").toBool();
}
struct Colors {
    bool dark;
    QString window, surface, alternate, text, muted, border, accent, disabled, error;
    explicit Colors(const QPalette &p = QApplication::palette()) : dark(EditorTheme::luminance(p.color(QPalette::Base)) < .3),
        window(dark ? "#18212d" : "#f0f3f8"), surface(dark ? "#253142" : "#ffffff"),
        alternate(dark ? "#202b3b" : "#f3f6fa"), text(dark ? "#eff4fc" : "#202b39"),
        muted(dark ? "#bdc9d8" : "#4d5e72"), border(dark ? "#65788e" : "#9caec2"),
        accent(dark ? "#315f99" : "#245d9e"), disabled(dark ? "#2b394d" : "#e3eaf3"),
        error(dark ? "#ffb5ac" : "#a22c29") {}
    QString backdrop() const {
        return dark ? "qlineargradient(x1:0,y1:0,x2:1,y2:1,stop:0 #253548,stop:0.5 #1a2534,stop:1 #17212e)"
                    : "qlineargradient(x1:0,y1:0,x2:1,y2:1,stop:0 #e5eefb,stop:0.5 #f6f8fc,stop:1 #e9eff7)";
    }
    QString glass() const {
        return dark ? "qlineargradient(x1:0,y1:0,x2:0.15,y2:1,stop:0 rgba(76,93,116,205),stop:0.5 rgba(40,54,74,220),stop:1 rgba(31,43,60,230))"
                    : "qlineargradient(x1:0,y1:0,x2:0.15,y2:1,stop:0 rgba(255,255,255,242),stop:0.5 rgba(242,247,255,218),stop:1 rgba(226,237,252,225))";
    }
    QPalette palette() const {
        QPalette p = QApplication::palette();
        for (auto group : {QPalette::Active, QPalette::Inactive, QPalette::Disabled}) {
            const QColor fg(group == QPalette::Disabled ? muted : text);
            p.setColor(group, QPalette::Window, QColor(window));
            p.setColor(group, QPalette::WindowText, fg);
            p.setColor(group, QPalette::Base, QColor(surface));
            p.setColor(group, QPalette::AlternateBase, QColor(alternate));
            p.setColor(group, QPalette::Text, fg);
            p.setColor(group, QPalette::Button, QColor(group == QPalette::Disabled ? disabled : surface));
            p.setColor(group, QPalette::ButtonText, fg);
            p.setColor(group, QPalette::Highlight, QColor(accent));
            p.setColor(group, QPalette::HighlightedText, Qt::white);
            p.setColor(group, QPalette::PlaceholderText, QColor(muted));
            p.setColor(group, QPalette::Link, QColor(dark ? "#a8ccff" : "#245d9e"));
        }
        return p;
    }
};
inline QString scrollbars(const Colors &c) {
    return QString(
        "QScrollBar:vertical { background: transparent; width: 10px; margin: 1px; }"
        "QScrollBar:horizontal { background: transparent; height: 10px; margin: 1px; }"
        "QScrollBar::handle { background: %1; border-radius: 4px; min-width: 24px; min-height: 24px; }"
        "QScrollBar::add-line, QScrollBar::sub-line { width: 0; height: 0; }"
        "QScrollBar::add-page, QScrollBar::sub-page { background: transparent; }").arg(c.border);
}
inline QString panels(const Colors &c) {
    return QString(
        "QDockWidget { background: %1; color: %2; border: 1px solid %3; border-radius: 14px; }"
        "QWidget[modernPanel=\"true\"] { background: transparent; }"
        "QWidget#modernDockTitleBar { background: transparent; }"
        "QLabel#dockTitleLabel { color: %2; font-size: 13px; font-weight: 600; background: transparent; }"
        "QToolButton#dockCloseButton, QToolButton#dockFloatButton { color: %4; border: 0; border-radius: 12px; padding: 0; background: transparent; }"
        "QToolButton#dockCloseButton:hover, QToolButton#dockFloatButton:hover { color: %2; background: %5; }"
        "QTableView, QListView { background: transparent; alternate-background-color: %6; color: %2; border: 0; outline: 0; selection-background-color: %7; selection-color: white; }"
        "QTableView::item { padding: 5px 7px; border: 0; }"
        "QListView::item { padding: 5px 7px; border-radius: 6px; }"
        "QTableView::item:hover, QListView::item:hover { background: %5; }"
        "QTableView::item:selected, QListView::item:selected { background: %7; color: white; }"
        "QHeaderView { background: transparent; }"
        "QHeaderView::section { background: %6; color: %4; border: 0; border-bottom: 1px solid %3; padding: 7px; font-size: 11px; font-weight: 600; }"
        "QTableCornerButton::section { background: %6; border: 0; }"
        "QPushButton#manageCustomUnitsButton { background: %5; color: %2; border: 1px solid %3; border-radius: 9px; padding: 6px 10px; text-align: left; }"
        "QPushButton#manageCustomUnitsButton:hover { background: %6; }")
        .arg(c.glass(), c.text, c.border, c.muted, c.surface, c.alternate, c.accent) + scrollbars(c);
}
inline QString dialogs(const Colors &c) {
    return QString(
        "QDialog, QMainWindow#PlotWindow { background: %1; color: %2; }"
        "QLabel, QCheckBox, QRadioButton { color: %2; background: transparent; }"
        "QCheckBox, QRadioButton { spacing: 7px; }"
        "QCheckBox::indicator, QRadioButton::indicator, QGroupBox::indicator { width: 16px; height: 16px; border: 1px solid %3; background: %4; }"
        "QCheckBox::indicator, QGroupBox::indicator { border-radius: 4px; }"
        "QCheckBox::indicator:checked, QGroupBox::indicator:checked { background: %5; border-color: %5; image: url(:/icons/settings-check); }"
        "QRadioButton::indicator { border-radius: 9px; }"
        "QRadioButton::indicator:checked { background: white; border: 5px solid %5; width: 8px; height: 8px; }"
        "QCheckBox::indicator:disabled, QRadioButton::indicator:disabled, QGroupBox::indicator:disabled { background-color: %7; }"
        "QGroupBox { color: %2; background: %8; border: 1px solid %3; border-radius: 12px; margin-top: 14px; padding-top: 14px; }"
        "QGroupBox::title { subcontrol-origin: margin; left: 12px; padding: 0 5px; }"
        "QTextEdit, QPlainTextEdit, QTextBrowser { background: %4; color: %2; border: 1px solid %3; border-radius: 8px; selection-background-color: %5; selection-color: white; }"
        "QLineEdit { background: %4; border: 1px solid %3; border-radius: 8px; selection-background-color: %5; selection-color: white; min-height: 24px; padding: 3px 8px; }"
        "QPushButton { color: %2; background: %8; border: 1px solid %3; border-radius: 9px; padding: 6px 12px; min-height: 22px; }"
        "QPushButton:hover, QPushButton:focus { border-color: %5; }"
        "QToolButton { background: %8; color: %2; border: 1px solid %3; border-radius: 6px; padding: 3px; }"
        "QToolButton:hover, QToolButton:focus { border-color: %5; }"
        "QPushButton:default { color: white; background: %5; border-color: %5; }"
        "QPushButton:disabled { background: %7; color: %6; } QLineEdit:disabled { background: %7; }"
        "QListView, QTreeView, QTableView { color: %2; background: %4; alternate-background-color: %7; border: 0; selection-background-color: %5; selection-color: white; outline: 0; }"
        "QListView::item { padding: 7px 9px; border-radius: 7px; }"
        "QListView::item:selected, QTreeView::item:selected, QTableView::item:selected { background: %5; color: white; }"
        "QListWidget#creditsNavigation { background: transparent; }"
        "QHeaderView::section { background: %7; color: %6; border: 0; padding: 6px; }"
        "QTabBar::tab { background: transparent; color: %6; border: 0; padding: 8px 12px; }"
        "QTabBar::tab:selected { background: %4; color: %2; border-radius: 8px; }"
        "QTabWidget::pane { border: 0; }")
        .arg(c.window, c.text, c.border, c.surface, c.accent, c.muted, c.disabled, c.glass())
        + scrollbars(c) + FormTheme::controlsStyleSheet(c.palette(), true);
}

// Dialogs without their own theme controller follow the same modern material.
// Their original stylesheet/palette is restored when Classic is active.
class Observer : public QObject {
    QWidget *m_widget;
    QString m_originalStyle;
    QPalette m_originalPalette;
    bool m_hadPalette;
    bool m_legacyFormControls;
    bool m_polishChildren;
    bool m_refreshing = false;
public:
    explicit Observer(QWidget *widget, bool legacyFormControls = false, bool polishChildren = false) : QObject(widget), m_widget(widget),
        m_originalStyle(widget->styleSheet()), m_originalPalette(widget->palette()), m_hadPalette(widget->testAttribute(Qt::WA_SetPalette)), m_legacyFormControls(legacyFormControls), m_polishChildren(polishChildren) {
        qApp->installEventFilter(this);
        if (m_polishChildren) widget->installEventFilter(this);
        connect(qApp, &QGuiApplication::paletteChanged, this, [this](const QPalette &) { refresh(); });
        refresh();
    }
    void refresh() {
        if (m_refreshing) return;
        m_refreshing = true;
        if (enabled(m_widget)) {
            const Colors c;
            m_widget->setPalette(c.palette());
            m_widget->setStyleSheet(dialogs(c));
        } else {
            m_widget->setStyleSheet(m_legacyFormControls ? FormTheme::controlsStyleSheet(QApplication::palette()) : m_originalStyle);
            m_widget->setPalette(m_hadPalette ? m_originalPalette : QPalette());
        }
        if (m_polishChildren)
            for (QWidget *child : m_widget->findChildren<QWidget *>()) {
                child->style()->unpolish(child);
                child->style()->polish(child);
                child->update();
            }
        m_refreshing = false;
    }
    bool eventFilter(QObject *object, QEvent *event) override {
        if (object == qApp && event->type() == QEvent::DynamicPropertyChange
                && static_cast<QDynamicPropertyChangeEvent *>(event)->propertyName() == "modernAppearance") refresh();
        if (object == m_widget && event->type() == QEvent::Show)
            QTimer::singleShot(0, this, [this]() { refresh(); });
        return false;
    }
};
inline void install(QWidget *widget, bool legacyFormControls = false, bool polishChildren = false) { new Observer(widget, legacyFormControls, polishChildren); }
}
#endif
