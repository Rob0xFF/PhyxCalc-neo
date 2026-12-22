#pragma once
#include "NativeSupport.h"
#include <regex>

// Plain UTF-16 document model mirroring the block/cursor operations used by
// LineParser. This is independent code; no Qt document or GUI is linked.
class QTextBlock;
class QTextDocument {
public:
    QString text;
    void setPlainText(const QString &value) {
        text=value;
        text.replace("\r\n","\n");text.replace("\r","\n");
        text.replace(QString(QChar(0x2029)),"\n");
    }
    QString toPlainText() const {
        QString result=text;
        result.replace(QString(QChar(0x2028)),"\n");
        result.replace(QString(QChar(0x00a0))," ");
        return result;
    }
    bool isEmpty() const { return text.isEmpty(); }
    QTextBlock firstBlock() const;
    QTextBlock lastBlock() const;
};
class QTextBlock {
    const QTextDocument *document=nullptr;
    int index=-1;
public:
    QTextBlock()=default;
    QTextBlock(const QTextDocument *d,int i):document(d),index(i){}
    bool isValid() const { return document&&index>=0&&index<document->text.split('\n').size(); }
    int blockNumber() const {return index;}
    int position() const {
        int p=0;auto lines=document->text.split('\n');for(int i=0;i<index&&i<lines.size();++i)p+=lines.at(i).size()+1;return p;
    }
    QString text() const {return isValid()?document->text.split('\n').at(index):QString();}
    QTextBlock next() const {return {document,index+1};}
    QTextBlock previous() const {return {document,index-1};}
    bool operator==(const QTextBlock &other)const{return document==other.document&&index==other.index;}
};
inline QTextBlock QTextDocument::firstBlock()const{return{this,0};}
inline QTextBlock QTextDocument::lastBlock()const{return{this,text.split('\n').size()-1};}

inline QString nativeHtmlText(QString input)
{
    // The engine emits plain values, optional literal-text HTML, and escaped
    // errors. Preserve Qt's visible text convention at this presentation seam.
    std::string value=input.toStdString();
    value=std::regex_replace(value,std::regex("<br\\s*/?>",std::regex::icase),"\n");
    value=std::regex_replace(value,std::regex("<[^>]*>"),"");
    input=QString::fromStdString(value);
    input.replace("&lt;","<");input.replace("&gt;",">");input.replace("&quot;","\"");input.replace("&apos;","'");
    input.replace("&nbsp;"," ");input.replace("&amp;","&");
    return input;
}
class QTextCursor {
    QTextDocument *document;
    int pos=0,anchor=0;
public:
    enum Operation{StartOfBlock,EndOfBlock,NextBlock,End};
    enum Mode{MoveAnchor,KeepAnchor};
    explicit QTextCursor(QTextDocument *d):document(d){}
    QTextBlock block() const {
        int index=0;for(int i=0;i<std::min(pos,document->text.size());++i)if(document->text.at(i)=='\n')++index;
        return{document,index};
    }
    void clearSelection(){anchor=pos;}
    int position()const{return pos;}
    void setPosition(int p,Mode mode=MoveAnchor){pos=std::max(0,std::min(p,document->text.size()));if(mode==MoveAnchor)anchor=pos;}
    bool atEnd()const{return pos==document->text.size();}
    void movePosition(Operation op,Mode mode=MoveAnchor){
        const auto b=block();int p=pos;
        if(op==StartOfBlock)p=b.position();
        else if(op==EndOfBlock)p=b.position()+b.text().size();
        else if(op==NextBlock)p=b.next().isValid()?b.next().position():pos;
        else if(op==End)p=document->text.size();
        setPosition(p,mode);
    }
    void removeSelectedText(){int start=std::min(pos,anchor),end=std::max(pos,anchor);document->text.replace(start,end-start,"");pos=anchor=start;}
    void insertText(const QString &text){removeSelectedText();document->text.insert(pos,text);pos+=text.size();anchor=pos;}
    void insertBlock(){insertText("\n");}
    void insertHtml(const QString &html){insertText(nativeHtmlText(html));}
};
