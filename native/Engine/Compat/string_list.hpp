#pragma once
#include "containers.hpp"

inline QStringList QString::split(const QString &separator, Qt::SplitBehavior behavior, Qt::CaseSensitivity mode) const
{
    QStringList result;
    if (separator.isEmpty()) {
        if (behavior == Qt::KeepEmptyParts) result.append(QString(""));
        for (QChar character : *this) result.append(QString(character));
        if (behavior == Qt::KeepEmptyParts) result.append(QString(""));
        return result;
    }
    int start = 0;
    for (;;) {
        const int index = indexOf(separator, start, mode);
        const QString part = index < 0 ? mid(start) : mid(start, index - start);
        if (behavior == Qt::KeepEmptyParts || !part.isEmpty()) result.append(part);
        if (index < 0) break;
        start = index + separator.size();
    }
    return result;
}
inline QStringList QString::split(QChar separator, Qt::SplitBehavior behavior) const { return split(QString(separator), behavior); }
inline QStringList QString::split(char separator, Qt::SplitBehavior behavior) const { return split(QChar(separator), behavior); }
inline QStringList QString::split(const char *separator, Qt::SplitBehavior behavior) const { return split(QString(separator), behavior); }
inline QString QString::section(const QString &separator, int start, int end) const
{
    const auto parts = split(separator);
    if (start < 0) start += parts.size();
    if (end < 0) end += parts.size();
    if (start < 0 || start >= parts.size() || end < start) return {};
    QString result;
    for (int index = start; index <= std::min(end, parts.size() - 1); ++index) {
        if (index > start) result.append(separator);
        result.append(parts.at(index));
    }
    return result;
}
