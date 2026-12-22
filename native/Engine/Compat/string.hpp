#pragma once

// Small UTF-16 value types for the original parser's string operations.
// Implemented with the C++ standard library and macOS ICU, without Qt.
#include <algorithm>
#include <cerrno>
#include <climits>
#include <cstdint>
#include <cstdlib>
#include <iomanip>
#include <limits>
#include <locale>
#include <sstream>
#include <string>
#include <type_traits>
#include <vector>
#include <unicode/uchar.h>
#include <unicode/ustring.h>

namespace Qt {
enum CaseSensitivity { CaseInsensitive = 0, CaseSensitive = 1 };
enum SplitBehavior { KeepEmptyParts = 0, SkipEmptyParts = 1 };
}

namespace PhyxUnicode {
// The established parser uses Unicode 13.0. Keep classification and case
// behavior stable when macOS updates ICU to a newer Unicode database.
inline bool known(UChar32 value) {
    // Apple's ICU assigns vendor-specific categories to some private-use
    // code points; the calculator's Unicode database does not.
    if (value >= 0xe000 && value <= 0xf8ff) return false;
    UVersionInfo age{}; u_charAge(value, age);
    return age[0] != 0 && age[0] <= 13;
}
inline std::u16string map(const char16_t *source, int length, bool upper) {
    std::u16string result;
    for (int offset = 0; offset < length;) {
        const int start = offset;
        UChar32 point;
        U16_NEXT(reinterpret_cast<const UChar *>(source), offset, length, point);
        if (!known(point)) { result.append(source + start, source + offset); continue; }
        UChar output[8] = {};
        UErrorCode error = U_ZERO_ERROR;
        const auto transform = upper ? u_strToUpper : u_strToLower;
        const int size = transform(output, 8, reinterpret_cast<const UChar *>(source + start), offset - start, "", &error);
        bool supported = U_SUCCESS(error);
        for (int i = 0; supported && i < size;) { UChar32 mapped; U16_NEXT(output, i, size, mapped); supported = known(mapped); }
        if (supported) result.append(reinterpret_cast<const char16_t *>(output), static_cast<size_t>(size));
        else result.append(source + start, source + offset);
    }
    return result;
}
}

class QByteArray : public std::string {
public:
    using std::string::string;
    QByteArray() = default;
    QByteArray(const std::string &value) : std::string(value) {}
    QByteArray(std::string &&value) : std::string(std::move(value)) {}
    const char *constData() const { return c_str(); }
    bool isEmpty() const { return empty(); }
};

class QChar {
    char16_t value_ = 0;
public:
    constexpr QChar() = default;
    constexpr QChar(char value) : value_(static_cast<unsigned char>(value)) {}
    constexpr QChar(char16_t value) : value_(value) {}
    constexpr QChar(unsigned short value) : value_(value) {}
    constexpr QChar(int value) : value_(static_cast<char16_t>(value)) {}
    constexpr operator char16_t() const { return value_; }
    constexpr unsigned short unicode() const { return value_; }
    constexpr char toLatin1() const { return value_ <= 255 ? static_cast<char>(value_) : 0; }
    static constexpr QChar fromLatin1(char value) { return QChar(value); }
    constexpr bool isNull() const { return value_ == 0; }
    bool isSpace() const { return u_isUWhiteSpace(value_); }
    bool isDigit() const { return PhyxUnicode::known(value_) && u_charType(value_) == U_DECIMAL_DIGIT_NUMBER; }
    bool isNumber() const {
        const auto kind = u_charType(value_);
        return PhyxUnicode::known(value_) && (kind == U_DECIMAL_DIGIT_NUMBER || kind == U_LETTER_NUMBER || kind == U_OTHER_NUMBER);
    }
    bool isLetter() const {
        const auto kind = u_charType(value_);
        return PhyxUnicode::known(value_) && kind >= U_UPPERCASE_LETTER && kind <= U_OTHER_LETTER;
    }
    bool isLetterOrNumber() const { return isLetter() || isNumber(); }
    bool isUpper() const { return PhyxUnicode::known(value_) && u_charType(value_) == U_UPPERCASE_LETTER; }
    bool isLower() const { return value_ == 0x0295 || (PhyxUnicode::known(value_) && u_charType(value_) == U_LOWERCASE_LETTER); }
    QChar toLower() const { const auto result = PhyxUnicode::map(&value_, 1, false); return result.size() == 1 ? QChar(result[0]) : *this; }
    QChar toUpper() const { const auto result = PhyxUnicode::map(&value_, 1, true); return result.size() == 1 ? QChar(result[0]) : *this; }
    friend constexpr bool operator==(QChar a, QChar b) { return a.value_ == b.value_; }
    friend constexpr bool operator!=(QChar a, QChar b) { return !(a == b); }
    friend constexpr bool operator<(QChar a, QChar b) { return a.value_ < b.value_; }
    friend constexpr bool operator>(QChar a, QChar b) { return b < a; }
    friend constexpr bool operator<=(QChar a, QChar b) { return !(b < a); }
    friend constexpr bool operator>=(QChar a, QChar b) { return !(a < b); }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    friend constexpr bool operator==(QChar a, T b) { return a == QChar(static_cast<int>(b)); }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    friend constexpr bool operator==(T a, QChar b) { return QChar(static_cast<int>(a)) == b; }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    friend constexpr bool operator!=(QChar a, T b) { return !(a == b); }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    friend constexpr bool operator!=(T a, QChar b) { return !(a == b); }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    friend constexpr bool operator<(QChar a, T b) { return a < QChar(static_cast<int>(b)); }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    friend constexpr bool operator>(QChar a, T b) { return a > QChar(static_cast<int>(b)); }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    friend constexpr bool operator<=(QChar a, T b) { return a <= QChar(static_cast<int>(b)); }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    friend constexpr bool operator>=(QChar a, T b) { return a >= QChar(static_cast<int>(b)); }
};

class QStringList;
class QRegularExpression;

class QString {
    std::u16string value_;
    bool null_ = true;

    static std::u16string decode(const char *bytes, int count) {
        if (!bytes) return {};
        if (count < 0) count = static_cast<int>(std::char_traits<char>::length(bytes));
        UErrorCode error = U_ZERO_ERROR;
        int32_t required = 0;
        u_strFromUTF8WithSub(nullptr, 0, &required, bytes, count, 0xfffd, nullptr, &error);
        error = U_ZERO_ERROR;
        std::u16string result(static_cast<size_t>(required), u'\0');
        u_strFromUTF8WithSub(reinterpret_cast<UChar *>(result.data()), required, nullptr,
                            bytes, count, 0xfffd, nullptr, &error);
        return result;
    }

    QString mapped(bool upper) const {
        return QString(PhyxUnicode::map(value_.data(), size(), upper));
    }

public:
    static constexpr auto KeepEmptyParts = Qt::KeepEmptyParts;
    static constexpr auto SkipEmptyParts = Qt::SkipEmptyParts;
    QString() = default;
    QString(const char *value) : value_(decode(value, -1)), null_(value == nullptr) {}
    QString(const std::string &value) : value_(decode(value.data(), static_cast<int>(value.size()))), null_(false) {}
    QString(std::u16string value) : value_(std::move(value)), null_(false) {}
    QString(QChar value) : value_(1, static_cast<char16_t>(value)), null_(false) {}
    QString(char value) : QString(QChar(value)) {}
    QString(int count, QChar value) : value_(static_cast<size_t>(std::max(0, count)), static_cast<char16_t>(value)), null_(false) {}

    static QString fromUtf8(const char *value, int count = -1) { return QString(decode(value, count)); }
    static QString fromUtf8(const QByteArray &value) { return fromUtf8(value.data(), static_cast<int>(value.size())); }
    static QString fromUtf8(const std::string &value) { return fromUtf8(value.data(), static_cast<int>(value.size())); }
    static QString fromStdString(const std::string &value) { return fromUtf8(value); }
    static QString fromUtf16(const unsigned short *value, int count = -1) {
        if (!value) return {};
        const auto *data = reinterpret_cast<const char16_t *>(value);
        if (count < 0) count = static_cast<int>(std::char_traits<char16_t>::length(data));
        return QString(std::u16string(data, static_cast<size_t>(count)));
    }
    static QString fromLatin1(const char *value, int count = -1) {
        if (!value) return {};
        if (count < 0) count = static_cast<int>(std::char_traits<char>::length(value));
        std::u16string result;
        for (int index = 0; index < count; ++index) result += static_cast<unsigned char>(value[index]);
        return QString(std::move(result));
    }
    QByteArray toUtf8() const {
        UErrorCode error = U_ZERO_ERROR;
        int32_t required = 0;
        const auto *source = reinterpret_cast<const UChar *>(value_.data());
        u_strToUTF8WithSub(nullptr, 0, &required, source, size(), '?', nullptr, &error);
        error = U_ZERO_ERROR;
        QByteArray result(static_cast<size_t>(required), '\0');
        u_strToUTF8WithSub(result.data(), required, nullptr, source, size(), '?', nullptr, &error);
        return result;
    }
    std::string toStdString() const { return toUtf8(); }
    const std::u16string &utf16String() const { return value_; }
    const unsigned short *utf16() const { return reinterpret_cast<const unsigned short *>(value_.c_str()); }
    int size() const { return static_cast<int>(value_.size()); }
    int length() const { return size(); }
    int count() const { return size(); }
    bool isEmpty() const { return value_.empty(); }
    bool isNull() const { return null_; }
    void clear() { value_.clear(); null_ = true; }
    void reserve(int count) { if (count > 0) value_.reserve(static_cast<size_t>(count)); }
    QChar at(int index) const { return QChar(value_.at(static_cast<size_t>(index))); }
    QChar operator[](int index) const { return at(index); }
    char16_t &operator[](int index) { null_ = false; return value_.at(static_cast<size_t>(index)); }
    auto begin() const { return value_.begin(); }
    auto end() const { return value_.end(); }
    auto cbegin() const { return value_.cbegin(); }
    auto cend() const { return value_.cend(); }
    QString &append(const QString &text) { value_ += text.value_; null_ = false; return *this; }
    QString &append(QChar character) { value_ += static_cast<char16_t>(character); null_ = false; return *this; }
    QString &append(char character) { return append(QChar(character)); }
    QString &append(const char *text) { return append(QString(text)); }
    QString &prepend(const QString &text) { value_.insert(0, text.value_); null_ = false; return *this; }
    QString &prepend(QChar character) { value_.insert(value_.begin(), static_cast<char16_t>(character)); null_ = false; return *this; }
    QString &prepend(char character) { return prepend(QChar(character)); }
    QString &prepend(const char *text) { return prepend(QString(text)); }
    QString &operator+=(const QString &text) { return append(text); }
    QString &operator+=(QChar character) { return append(character); }
    QString &operator+=(char character) { return append(character); }
    friend QString operator+(QString left, const QString &right) { return left.append(right); }
    friend QString operator+(QString left, QChar right) { return left.append(right); }
    friend QString operator+(QString left, char right) { return left.append(right); }
    friend QString operator+(QChar left, const QString &right) { return QString(left).append(right); }
    friend QString operator+(char left, const QString &right) { return QString(left).append(right); }
    friend QString operator+(const char *left, const QString &right) { return QString(left).append(right); }
    friend QString operator+(QString left, const char *right) { return left.append(right); }
    friend bool operator==(const QString &left, const QString &right) { return left.value_ == right.value_; }
    friend bool operator!=(const QString &left, const QString &right) { return !(left == right); }
    friend bool operator<(const QString &left, const QString &right) { return left.value_ < right.value_; }
    friend bool operator>(const QString &left, const QString &right) { return right < left; }
    friend bool operator<=(const QString &left, const QString &right) { return !(right < left); }
    friend bool operator>=(const QString &left, const QString &right) { return !(left < right); }
    QString mid(int position, int count = -1) const {
        if (position > size()) return {};
        if (position < 0) {
            if (count >= 0) { count += position; if (count <= 0) return {}; }
            position = 0;
        }
        if (count < 0) count = size() - position;
        return QString(value_.substr(static_cast<size_t>(position), static_cast<size_t>(std::max(0, count))));
    }
    QString left(int count) const { return count < 0 || count >= size() ? *this : mid(0, count); }
    QString right(int count) const { return count < 0 || count >= size() ? *this : mid(size() - count); }
    void chop(int count) { truncate(std::max(0, size() - std::max(0, count))); }
    void truncate(int count) { if (count < size()) value_.resize(static_cast<size_t>(std::max(0, count))); }
    QString trimmed() const {
        int first = 0, last = size();
        while (first < last && at(first).isSpace()) ++first;
        while (last > first && at(last - 1).isSpace()) --last;
        return mid(first, last - first);
    }
    QString toLower() const { return mapped(false); }
    QString toUpper() const { return mapped(true); }
    int indexOf(const QString &part, int from = 0, Qt::CaseSensitivity mode = Qt::CaseSensitive) const {
        if (from < 0) from = size() + from;
        if (part.size() == 1 && from == -1) from = size() - 1;
        if (from < 0 || from > size()) return -1;
        if (mode == Qt::CaseInsensitive) return toLower().indexOf(part.toLower(), from);
        const auto index = value_.find(part.value_, static_cast<size_t>(from));
        return index == std::u16string::npos ? -1 : static_cast<int>(index);
    }
    int indexOf(QChar part, int from = 0, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return indexOf(QString(part), from, mode); }
    int indexOf(char part, int from = 0, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return indexOf(QChar(part), from, mode); }
    int indexOf(const char *part, int from = 0, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return indexOf(QString(part), from, mode); }
    int lastIndexOf(const QString &part, int from = -1, Qt::CaseSensitivity mode = Qt::CaseSensitive) const {
        if (from < 0) from += size();
        if (part.size() == 1 && from >= size()) return -1;
        if (from < 0 || from > size()) return -1;
        if (mode == Qt::CaseInsensitive) return toLower().lastIndexOf(part.toLower(), from);
        const auto index = value_.rfind(part.value_, static_cast<size_t>(from));
        return index == std::u16string::npos ? -1 : static_cast<int>(index);
    }
    int lastIndexOf(QChar part, int from = -1) const { return lastIndexOf(QString(part), from); }
    int lastIndexOf(char part, int from = -1) const { return lastIndexOf(QChar(part), from); }
    bool contains(const QString &part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return indexOf(part, 0, mode) >= 0; }
    bool contains(QChar part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return contains(QString(part), mode); }
    bool contains(char part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return contains(QChar(part), mode); }
    bool contains(const char *part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return contains(QString(part), mode); }
    bool contains(const QRegularExpression &pattern) const;
    bool startsWith(const QString &part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return size() >= part.size() && left(part.size()).compare(part, mode) == 0; }
    bool startsWith(QChar part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return startsWith(QString(part), mode); }
    bool startsWith(char part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return startsWith(QChar(part), mode); }
    bool startsWith(const char *part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return startsWith(QString(part), mode); }
    bool endsWith(const QString &part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return size() >= part.size() && right(part.size()).compare(part, mode) == 0; }
    bool endsWith(QChar part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return endsWith(QString(part), mode); }
    bool endsWith(char part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return endsWith(QChar(part), mode); }
    bool endsWith(const char *part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return endsWith(QString(part), mode); }
    int compare(const QString &other, Qt::CaseSensitivity mode = Qt::CaseSensitive) const {
        if (mode == Qt::CaseInsensitive) return toLower().compare(other.toLower());
        return value_.compare(other.value_);
    }
    int count(const QString &part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const {
        if (part.isEmpty()) return size() + 1;
        int total = 0, position = 0;
        while ((position = indexOf(part, position, mode)) >= 0) { ++total; ++position; }
        return total;
    }
    int count(QChar part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return count(QString(part), mode); }
    int count(char part, Qt::CaseSensitivity mode = Qt::CaseSensitive) const { return count(QChar(part), mode); }
    QString &insert(int position, const QString &text) {
        if (position < 0) return *this;
        if (position > size()) value_.resize(static_cast<size_t>(position), u' ');
        value_.insert(static_cast<size_t>(position), text.value_); null_ = false; return *this;
    }
    QString &insert(int position, QChar character) { return insert(position, QString(character)); }
    QString &remove(int position, int count) {
        if (position < 0) position += size();
        if (position >= 0 && position < size() && count > 0) value_.erase(static_cast<size_t>(position), static_cast<size_t>(count));
        return *this;
    }
    QString &remove(QChar character, Qt::CaseSensitivity mode = Qt::CaseSensitive) { return replace(QString(character), QString(""), mode); }
    QString &remove(char character, Qt::CaseSensitivity mode = Qt::CaseSensitive) { return remove(QChar(character), mode); }
    QString &remove(const QString &text, Qt::CaseSensitivity mode = Qt::CaseSensitive) { return replace(text, QString(""), mode); }
    QString &remove(const QRegularExpression &pattern);
    QString &replace(int position, int count, const QString &after) {
        if (position < 0 || position > size()) return *this;
        value_.replace(static_cast<size_t>(position), static_cast<size_t>(std::max(0, count)), after.value_); null_ = false; return *this;
    }
    QString &replace(const QString &before, const QString &after, Qt::CaseSensitivity mode = Qt::CaseSensitive) {
        if (before.isEmpty()) {
            for (int position = size(); position >= 0; --position) insert(position, after);
            return *this;
        }
        int position = 0;
        while ((position = indexOf(before, position, mode)) >= 0) {
            replace(position, before.size(), after); position += after.size();
        }
        return *this;
    }
    QString &replace(QChar before, QChar after, Qt::CaseSensitivity mode = Qt::CaseSensitive) { return replace(QString(before), QString(after), mode); }
    QString &replace(char before, char after, Qt::CaseSensitivity mode = Qt::CaseSensitive) { return replace(QChar(before), QChar(after), mode); }
    QString &replace(const char *before, QChar after, Qt::CaseSensitivity mode = Qt::CaseSensitive) { return replace(QString(before), QString(after), mode); }
    QStringList split(const QString &separator, Qt::SplitBehavior behavior = Qt::KeepEmptyParts,
                      Qt::CaseSensitivity mode = Qt::CaseSensitive) const;
    QStringList split(QChar separator, Qt::SplitBehavior behavior = Qt::KeepEmptyParts) const;
    QStringList split(char separator, Qt::SplitBehavior behavior = Qt::KeepEmptyParts) const;
    QStringList split(const char *separator, Qt::SplitBehavior behavior = Qt::KeepEmptyParts) const;
    QString section(const QString &separator, int start, int end = -1) const;
    QString section(QChar separator, int start, int end = -1) const { return section(QString(separator), start, end); }
    QString section(char separator, int start, int end = -1) const { return section(QChar(separator), start, end); }
    QString section(const char *separator, int start, int end = -1) const { return section(QString(separator), start, end); }
    long long toLongLong(bool *ok = nullptr, int base = 10) const {
        const std::string text = trimmed().toStdString();
        char *end = nullptr; errno = 0;
        const long long result = std::strtoll(text.c_str(), &end, base);
        const bool valid = !text.empty() && errno != ERANGE && end == text.c_str() + text.size();
        if (ok) *ok = valid;
        return valid ? result : 0;
    }
    int toInt(bool *ok = nullptr, int base = 10) const {
        bool valid = false; const long long result = toLongLong(&valid, base);
        valid = valid && result >= INT_MIN && result <= INT_MAX;
        if (ok) *ok = valid;
        return valid ? static_cast<int>(result) : 0;
    }
    double toDouble(bool *ok = nullptr) const {
        std::istringstream stream(trimmed().toStdString()); stream.imbue(std::locale::classic());
        double result = 0; stream >> result;
        const bool valid = !stream.fail() && stream.peek() == std::char_traits<char>::eof();
        if (ok) *ok = valid;
        return valid ? result : 0;
    }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    static QString number(T value, int base = 10) {
        if (base == 10) return QString(std::to_string(value));
        if (base < 2 || base > 36) return {};
        using Unsigned = std::make_unsigned_t<T>;
        bool negative = std::is_signed_v<T> && value < 0;
        Unsigned remaining = negative ? Unsigned(0) - static_cast<Unsigned>(value) : static_cast<Unsigned>(value);
        std::string output;
        do { output += "0123456789abcdefghijklmnopqrstuvwxyz"[remaining % base]; remaining /= base; } while (remaining);
        if (negative) output += '-';
        std::reverse(output.begin(), output.end()); return QString(output);
    }
    static QString number(double value, char format = 'g', int precision = 6) {
        std::ostringstream stream; stream.imbue(std::locale::classic());
        if (format == 'f' || format == 'F') stream << std::fixed;
        if (format == 'e' || format == 'E') stream << std::scientific;
        if (format == 'G' || format == 'E' || format == 'F') stream << std::uppercase;
        stream << std::setprecision(precision) << value; return QString(stream.str());
    }
    QString arg(const QString &replacement) const {
        int lowest = 100;
        for (int index = 0; index + 1 < size(); ++index) {
            if (at(index) != '%' || at(index + 1) < '0' || at(index + 1) > '9') continue;
            int value = at(index + 1).unicode() - '0';
            if (index + 2 < size() && at(index + 2) >= '0' && at(index + 2) <= '9') value = value * 10 + at(index + 2).unicode() - '0';
            lowest = std::min(lowest, value);
        }
        if (lowest == 100) return *this;
        QString output;
        for (int index = 0; index < size(); ++index) {
            if (at(index) == '%' && index + 1 < size() && at(index + 1) >= '0' && at(index + 1) <= '9') {
                int value = at(index + 1).unicode() - '0', length = 2;
                if (index + 2 < size() && at(index + 2) >= '0' && at(index + 2) <= '9') { value = value * 10 + at(index + 2).unicode() - '0'; ++length; }
                if (value == lowest) { output.append(replacement); index += length - 1; continue; }
            }
            output.append(at(index));
        }
        return output;
    }
    QString arg(QChar value) const { return arg(QString(value)); }
    QString arg(char value) const { return arg(QChar(value)); }
    QString arg(const char *value) const { return arg(QString(value)); }
    template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
    QString arg(T value) const { return arg(number(value)); }
    QString arg(double value) const { return arg(number(value)); }
    QString arg(const QString &first, const QString &second) const { return arg(first).arg(second); }
    QString toHtmlEscaped() const {
        QString result = *this;
        result.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;");
        return result;
    }
};

namespace std {
template<> struct hash<QString> {
    size_t operator()(const QString &value) const noexcept { return hash<u16string>{}(value.utf16String()); }
};
}
