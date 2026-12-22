#ifdef QT_ORACLE
#include <QString>
#include <QStringList>
#include <QRegularExpression>
#else
#include "../Engine/Compat/string.hpp"
#include "../Engine/Compat/containers.hpp"
#include "../Engine/Compat/string_list.hpp"
#include "../Engine/Compat/regex.hpp"
#endif
#include <iostream>
#include <vector>
#include <iomanip>
void print(const QString &v) { for(auto c : v.toUtf8()) std::cout<<std::hex<<std::setw(2)<<std::setfill('0')<<int(static_cast<unsigned char>(c));std::cout<<std::dec<<'\n'; }
int main(){
 const std::vector<QString> cases={QString(),QString(""),QString("abc 123"),QString("\t Größe μ µ Ω ß İ ı ﬂ \u00a0"),QString("\n"),QString("=2\n\n"),QString("a,,b,,"),QString("α😀β"),QString("A%%%1-%2-%1-%10"),QString("Z\u2003\u2028X")};
 for(const auto &s:cases){
 print(s.toUpper());print(s.toLower());print(s.trimmed());
 for(int n=-2;n<=s.size()+2;n++) { print(s.left(n));print(s.right(n));for(int c=-2;c<=4;c++)print(s.mid(n,c)); }
 for(const auto &delim:{QString(""),QString(","),QString("\n"),QString("a")}){
 for(const auto b:{Qt::KeepEmptyParts,Qt::SkipEmptyParts}){auto l=s.split(delim,b);std::cout<<l.size()<<'\n';for(const auto&v:l)print(v);}
 for(int from=-s.size()-1;from<=s.size()+1;from++){std::cout<<s.indexOf(delim,from)<<' '<<s.lastIndexOf(delim,from)<<'\n';}
 }
 print(s.arg(QString("%1x")));print(s.arg(15).arg('g'));
 }
 for(int i=0;i<65536;i++){QChar c(i);std::cout<<i<<' '<<c.isDigit()<<c.isNumber()<<c.isLetter()<<c.isSpace()<<c.isUpper()<<c.isLower()<<' '<<c.toLower().unicode()<<' '<<c.toUpper().unicode()<<'\n';}
 QRegularExpression symbol("^[\\p{L}][\\p{L}\\p{N}]{0,31}$");
 for(int i=0;i<65536;i++)std::cout<<"regex "<<i<<' '<<symbol.match(QString(QChar(i))).hasMatch()<<'\n';
}
