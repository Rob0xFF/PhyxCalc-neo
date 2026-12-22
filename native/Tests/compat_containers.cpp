#ifdef NATIVE_CONTAINERS
#include "../Engine/Compat/containers.hpp"
#include "../Engine/Compat/string_list.hpp"
#else
#include <QStringList>
#include <QMap>
#include <QStack>
#include <QSet>
#include <QVector>
#endif
#include <iostream>
#include <algorithm>
template<class T> void list(const T &values) { for (const auto &v : values) std::cout << v << ','; std::cout << '\n'; }
int main() {
    QList<int> values{4,2,4,9};
    values.prepend(3); values.append(QList<int>{6,7}); values.removeOne(4);
    list(values); std::cout << values.value(-1,99) << ',' << values.value(99,88) << ',' << values.count(4) << '\n';
    auto copy=values; values.append(10); list(copy); list(values.mid(1,3));
    std::cout << values.indexOf(4,-4) << ',' << values.lastIndexOf(4,-2) << '\n';
    QStack<int> stack; stack.push(2); stack.push(8); std::cout << stack.pop() << ',' << stack.top() << '\n';
    QVector<bool> bools; bools.append(false); bools.append(true); bools[0]=true; list(bools);
    QMap<int,int> map; map.insert(3,30); map.insert(1,10); map.insert(3,31);
    for(auto i=map.constBegin();i!=map.constEnd();++i)std::cout<<i.key()<<':'<<i.value()<<',';
    std::cout << '\n';
    QMapIterator<int,int> snapshot(map); map.remove(1);
    while(snapshot.hasNext()){snapshot.next();std::cout<<snapshot.key()<<':'<<snapshot.value()<<',';}std::cout<<'\n';
    std::cout<<map.value(9,17)<<','<<map.take(3)<<','<<map.isEmpty()<<'\n';
    QMultiMap<int,int> multi;multi.insert(1,10);multi.insert(2,20);multi.insert(1,11);multi.insert(1,12);list(multi.values(1));
    for(auto i=multi.constBegin();i!=multi.constEnd();++i)std::cout<<i.key()<<':'<<i.value()<<',';std::cout<<'\n';
    QStringList strings{"z","a","z","B"}; strings.sort();
    std::cout<<strings.join(';').toStdString()<<'\n';
    std::cout<<strings.contains("b",Qt::CaseInsensitive)<<','<<strings.removeAll("z")<<'\n';
    std::cout<<strings.join("+").toStdString()<<'\n';
    struct Rule { long long value; char data[64]{}; };
    QList<Rule> stable; stable.append(Rule{123});const auto *first=&stable.first();for(int i=0;i<10000;++i)stable.append(Rule{i});
    std::cout<<(first==&stable.first())<<'\n';
}
