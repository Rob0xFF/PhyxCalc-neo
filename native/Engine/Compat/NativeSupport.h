#pragma once
#include "string.hpp"
#include "containers.hpp"
#include "string_list.hpp"
#include "regex.hpp"
#include "../Core/Resources.h"
#include <algorithm>
#include <cstdint>
#include <functional>
#include <fstream>
#include <set>
#include <stdexcept>
#include <vector>
#include <cstdlib>

#define Q_OBJECT
#define Q_PROPERTY(...)
#define Q_FLAGS(...)
#define Q_DECLARE_FLAGS(Name, Enum) using Name = int;
#define Q_DECLARE_OPERATORS_FOR_FLAGS(...)
#define Q_UNUSED(x) (void)(x)
#define QStringLiteral(x) QString(x)
#define slots
#define emit
#define foreach(variable, collection) for (variable : phyxCopyForIteration(collection))
template<typename T> T phyxCopyForIteration(const T &value) { return value; }
using qint32 = std::int32_t;
using qint64 = std::int64_t;
using qlonglong = long long;
using quint64 = std::uint64_t;

inline QString phyxLanguage = "en";
QString phyxTranslate(const char *text);

// Independent ownership/deferred-destruction implementation. Signal delivery
// is direct std::function invocation; there is no event loop or Qt runtime.
class QObject {
    QObject *owner = nullptr;
    std::set<QObject *> children;
    inline static std::set<QObject *> pending;
public:
    explicit QObject(QObject *parent = nullptr) { setParent(parent); }
    QObject(const QObject &) = delete;
    QObject &operator=(const QObject &) = delete;
    virtual ~QObject() {
        pending.erase(this);
        if (owner) owner->children.erase(this);
        while (!children.empty()) delete *children.begin();
    }
    void setParent(QObject *parent) {
        if (owner) owner->children.erase(this);
        owner = parent;
        if (owner) owner->children.insert(this);
    }
    void deleteLater() { pending.insert(this); }
    static void collectDeferred() { while (!pending.empty()) delete *pending.begin(); }
    static QString tr(const char *text) { return phyxTranslate(text); }
};
struct NativeDebug {
    template<typename T> NativeDebug &operator<<(const T &) { return *this; }
};
inline NativeDebug qDebug() { return {}; }
template<typename... Args> [[noreturn]] inline void qFatal(const char *message, Args...) { throw std::runtime_error(message); }

struct QIODevice { enum { ReadOnly = 1, Text = 2 }; };
class QFile {
    QString path;
    std::string contents;
public:
    explicit QFile(QString name) : path(name) {}
    bool open(int) {
        const auto p = path.toStdString();
        const auto resource = phyxResources.find(p);
        if (resource != phyxResources.end()) { contents = resource->second; return true; }
        std::ifstream file(p, std::ios::binary);
        if (!file) return false;
        contents.assign(std::istreambuf_iterator<char>(file), std::istreambuf_iterator<char>());
        return true;
    }
    QByteArray readAll() const { return QByteArray(contents); }
};
class QRandomGenerator {
public:
    static QRandomGenerator *global() { static QRandomGenerator instance; return &instance; }
    std::uint64_t generate64() { std::uint64_t value; arc4random_buf(&value, sizeof(value)); return value; }
};
