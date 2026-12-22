#pragma once
#include "string.hpp"
#include <memory>
#include <unicode/uregex.h>

class QRegularExpressionMatch {
    bool matched_ = false;
    QString subject_;
    std::vector<std::pair<int, int>> groups_;
    friend class QRegularExpression;
public:
    bool hasMatch() const { return matched_; }
    int capturedStart(int index = 0) const { return index >= 0 && index < static_cast<int>(groups_.size()) ? groups_[index].first : -1; }
    int capturedEnd(int index = 0) const { return index >= 0 && index < static_cast<int>(groups_.size()) ? groups_[index].second : -1; }
    int capturedLength(int index = 0) const { return capturedStart(index) < 0 ? 0 : capturedEnd(index) - capturedStart(index); }
    QString captured(int index = 0) const { return capturedStart(index) < 0 ? QString() : subject_.mid(capturedStart(index), capturedLength(index)); }
};

class QRegularExpression {
    std::shared_ptr<URegularExpression> pattern_;
    QString expression_;
public:
    enum PatternOption { NoPatternOption = 0, CaseInsensitiveOption = 1, DotMatchesEverythingOption = 2, MultilineOption = 4 };
    explicit QRegularExpression(const QString &expression = QString(), int options = NoPatternOption) : expression_(expression) {
        UErrorCode error = U_ZERO_ERROR;
        // Apple's ICU gives vendor-private characters letter/number categories.
        // PCRE's Unicode properties in the reference calculator do not.
        QString portable = expression;
        portable.replace("\\p{L}", "[\\p{L}&&[^\\uE000-\\uF8FF]]");
        portable.replace("\\p{N}", "[\\p{N}&&[^\\uE000-\\uF8FF]]");
        uint32_t flags = 0;
        if (options & CaseInsensitiveOption) flags |= UREGEX_CASE_INSENSITIVE;
        if (options & DotMatchesEverythingOption) flags |= UREGEX_DOTALL;
        if (options & MultilineOption) flags |= UREGEX_MULTILINE;
        auto *compiled = uregex_open(reinterpret_cast<const UChar *>(portable.utf16()), portable.size(), flags, nullptr, &error);
        if (U_SUCCESS(error) && compiled) pattern_.reset(compiled, uregex_close);
        else if (compiled) uregex_close(compiled);
    }
    bool isValid() const { return static_cast<bool>(pattern_); }
    QString pattern() const { return expression_; }
    QRegularExpressionMatch match(const QString &subject, int offset = 0) const {
        QRegularExpressionMatch result;
        if (!pattern_) return result;
        UErrorCode error = U_ZERO_ERROR;
        std::unique_ptr<URegularExpression, decltype(&uregex_close)> regex(uregex_clone(pattern_.get(), &error), uregex_close);
        if (U_FAILURE(error) || !regex) return result;
        uregex_setText(regex.get(), reinterpret_cast<const UChar *>(subject.utf16()), subject.size(), &error);
        if (offset < 0) offset = std::max(0, subject.size() + offset);
        if (!uregex_find(regex.get(), offset, &error) || U_FAILURE(error)) return result;
        result.matched_ = true;
        result.subject_ = subject;
        const int count = uregex_groupCount(regex.get(), &error);
        for (int index = 0; index <= count; ++index)
            result.groups_.emplace_back(uregex_start(regex.get(), index, &error), uregex_end(regex.get(), index, &error));
        return result;
    }
};

inline bool QString::contains(const QRegularExpression &pattern) const { return pattern.match(*this).hasMatch(); }
inline QString &QString::remove(const QRegularExpression &pattern)
{
    int position = 0;
    for (;;) {
        const auto match = pattern.match(*this, position);
        if (!match.hasMatch()) break;
        const int start = match.capturedStart(), length = match.capturedLength();
        remove(start, length);
        position = start + (length == 0 ? 1 : 0);
        if (position > size()) break;
    }
    return *this;
}
