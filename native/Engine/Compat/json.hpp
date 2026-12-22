#pragma once
#include "NativeSupport.h"
#include <variant>
#include <memory>
class QJsonObject;
class QJsonArray;
class QJsonValue {
public:
    using Object = std::map<QString,QJsonValue>;
    using Array = std::vector<QJsonValue>;
    std::variant<std::monostate,bool,double,QString,std::shared_ptr<Object>,std::shared_ptr<Array>> storage;
    QJsonValue() = default;
    QJsonValue(bool x) : storage(x) {}
    QJsonValue(int x) : storage(double(x)) {}
    QJsonValue(double x) : storage(x) {}
    QJsonValue(const char *x) : storage(QString(x)) {}
    QJsonValue(const QString &x) : storage(x) {}
    QJsonValue(const QJsonObject &x);
    QJsonValue(const QJsonArray &x);
    bool isUndefined() const { return std::holds_alternative<std::monostate>(storage); }
    bool isString() const { return std::holds_alternative<QString>(storage); }
    bool isObject() const { return std::holds_alternative<std::shared_ptr<Object>>(storage); }
    bool isArray() const { return std::holds_alternative<std::shared_ptr<Array>>(storage); }
    bool toBool(bool fallback=false) const { auto p=std::get_if<bool>(&storage);return p?*p:fallback; }
    int toInt(int fallback=0) const { auto p=std::get_if<double>(&storage);return p&&*p>=INT_MIN&&*p<=INT_MAX?int(*p):fallback; }
    QString toString(QString fallback={}) const { auto p=std::get_if<QString>(&storage);return p?*p:fallback; }
    QJsonObject toObject() const;
    QJsonArray toArray() const;
};
class QJsonObject {
public:
    QJsonValue::Object values;
    QJsonObject() = default;
    QJsonObject(std::initializer_list<std::pair<const QString,QJsonValue>> x) : values(x) {}
    QJsonValue &operator[](const QString &key) { return values[key]; }
    QJsonValue value(const QString &key) const { auto i=values.find(key);return i==values.end()?QJsonValue():i->second; }
    bool contains(const QString &key) const { return values.count(key); }
    bool isEmpty() const { return values.empty(); }
};
class QJsonArray {
public:
    QJsonValue::Array values;
    QJsonArray() = default;
    QJsonArray(std::initializer_list<QJsonValue> x) : values(x) {}
    void append(const QJsonValue &v) { values.push_back(v); }
    int size() const { return int(values.size()); }
    bool isEmpty() const { return values.empty(); }
    auto begin() const { return values.begin(); }
    auto end() const { return values.end(); }
    const QJsonValue &at(int i) const { return values.at(i); }
    static QJsonArray fromStringList(const QStringList &list) { QJsonArray a;for(const auto&s:list)a.append(s);return a; }
};
inline QJsonValue::QJsonValue(const QJsonObject &x):storage(std::make_shared<Object>(x.values)){}
inline QJsonValue::QJsonValue(const QJsonArray &x):storage(std::make_shared<Array>(x.values)){}
inline QJsonObject QJsonValue::toObject() const { QJsonObject x;if(auto p=std::get_if<std::shared_ptr<Object>>(&storage))x.values=**p;return x; }
inline QJsonArray QJsonValue::toArray() const { QJsonArray x;if(auto p=std::get_if<std::shared_ptr<Array>>(&storage))x.values=**p;return x; }
struct QJsonParseError { enum {NoError=0,Invalid=1};int error=NoError; };
class QJsonDocument {
    QJsonValue root;
public:
    enum { Compact=0 };
    QJsonDocument() = default;
    explicit QJsonDocument(const QJsonObject &x):root(x){}
    static QJsonDocument fromJson(const QByteArray &, QJsonParseError *error=nullptr);
    QByteArray toJson(int=Compact) const;
    QJsonObject object() const { return root.toObject(); }
    bool isObject() const { return root.isObject(); }
};
