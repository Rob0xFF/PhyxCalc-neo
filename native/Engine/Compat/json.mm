#import <Foundation/Foundation.h>
#include "json.hpp"
static QString nativeString(NSString *value)
{
    NSData *data=[value dataUsingEncoding:NSUTF8StringEncoding];
    return QString::fromUtf8(QByteArray(std::string(static_cast<const char *>(data.bytes),data.length)));
}
static NSString *foundationString(const QString &value)
{
    const auto bytes=value.toStdString();
    return [[NSString alloc] initWithBytes:bytes.data() length:bytes.size() encoding:NSUTF8StringEncoding];
}
static QJsonValue fromNative(id value)
{
    if ([value isKindOfClass:NSString.class]) return nativeString(value);
    if ([value isKindOfClass:NSNumber.class]) {
        if (CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID()) return bool([value boolValue]);
        return double([value doubleValue]);
    }
    if ([value isKindOfClass:NSDictionary.class]) {
        QJsonObject result;
        for (NSString *key in value) result[nativeString(key)] = fromNative(value[key]);
        return result;
    }
    if ([value isKindOfClass:NSArray.class]) {
        QJsonArray result;for(id item in value)result.append(fromNative(item));return result;
    }
    return {};
}
static id toNative(const QJsonValue &value)
{
    if (auto p=std::get_if<bool>(&value.storage)) return @(*p);
    if (auto p=std::get_if<double>(&value.storage)) return @(*p);
    if (auto p=std::get_if<QString>(&value.storage)) return foundationString(*p);
    if (auto p=std::get_if<std::shared_ptr<QJsonValue::Object>>(&value.storage)) {
        NSMutableDictionary *result=[NSMutableDictionary dictionary];
        for(const auto &[key,v]:**p)result[foundationString(key)]=toNative(v);
        return result;
    }
    if (auto p=std::get_if<std::shared_ptr<QJsonValue::Array>>(&value.storage)) {
        NSMutableArray *result=[NSMutableArray array];for(const auto&v:**p)[result addObject:toNative(v)];return result;
    }
    return NSNull.null;
}
QJsonDocument QJsonDocument::fromJson(const QByteArray &bytes, QJsonParseError *error)
{
    @autoreleasepool {
        NSError *err=nil;
        NSData *data=[NSData dataWithBytes:bytes.data() length:bytes.size()];
        id value=[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingFragmentsAllowed error:&err];
        if(error)error->error=err?QJsonParseError::Invalid:QJsonParseError::NoError;
        QJsonDocument result;result.root=fromNative(value);return result;
    }
}
QByteArray QJsonDocument::toJson(int) const
{
    @autoreleasepool {
        NSData *data=[NSJSONSerialization dataWithJSONObject:toNative(root) options:NSJSONWritingSortedKeys error:nil];
        return QByteArray(std::string(static_cast<const char *>(data.bytes),data.length));
    }
}
