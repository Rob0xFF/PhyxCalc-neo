#pragma once

// Small, independently implemented STL adapters for the APIs used by the
// calculator. They preserve source-level algorithms without linking Qt.
#include "string.hpp"
#include <algorithm>
#include <deque>
#include <initializer_list>
#include <iterator>
#include <map>
#include <set>
#include <utility>

template<class T>
class QList {
    std::deque<T> items_;
public:
    using value_type = T;
    using iterator = typename std::deque<T>::iterator;
    using const_iterator = typename std::deque<T>::const_iterator;
    using reverse_iterator = typename std::deque<T>::reverse_iterator;
    using const_reverse_iterator = typename std::deque<T>::const_reverse_iterator;
    QList() = default;
    QList(std::initializer_list<T> values) : items_(values) {}
    explicit QList(int size) : items_(static_cast<std::size_t>(std::max(0, size))) {}
    QList(int size, const T &value) : items_(static_cast<std::size_t>(std::max(0, size)), value) {}
    template<class Iterator> QList(Iterator first, Iterator last) : items_(first, last) {}
    int size() const { return static_cast<int>(items_.size()); }
    int count() const { return size(); }
    int length() const { return size(); }
    bool isEmpty() const { return items_.empty(); }
    bool empty() const { return isEmpty(); }
    void clear() { items_.clear(); }
    void reserve(int) {} // deque keeps rule addresses stable while appending.
    void resize(int size) { items_.resize(static_cast<std::size_t>(std::max(0, size))); }
    void append(const T &value) { items_.push_back(value); }
    void append(T &&value) { items_.push_back(std::move(value)); }
    void append(const QList &other) {
        if (this == &other) { const QList copy(other); append(copy); return; }
        items_.insert(items_.end(), other.begin(), other.end());
    }
    void prepend(const T &value) { items_.push_front(value); }
    void push_back(const T &value) { append(value); }
    void push_front(const T &value) { prepend(value); }
    void pop_back() { items_.pop_back(); }
    void pop_front() { items_.pop_front(); }
    void insert(int position, const T &value) { items_.insert(items_.begin() + position, value); }
    iterator insert(iterator position, const T &value) { return items_.insert(position, value); }
    iterator erase(iterator position) { return items_.erase(position); }
    iterator erase(iterator first, iterator last) { return items_.erase(first, last); }
    void replace(int position, const T &value) { items_[position] = value; }
    void removeAt(int position) { items_.erase(items_.begin() + position); }
    void remove(int position, int count = 1) {
        items_.erase(items_.begin() + position, items_.begin() + position + count);
    }
    void removeFirst() { items_.pop_front(); }
    void removeLast() { items_.pop_back(); }
    bool removeOne(const T &value) {
        const auto position = std::find(items_.begin(), items_.end(), value);
        if (position == items_.end()) return false;
        items_.erase(position); return true;
    }
    int removeAll(const T &value) {
        const int previous = size();
        items_.erase(std::remove(items_.begin(), items_.end(), value), items_.end());
        return previous - size();
    }
    T takeAt(int position) { T value = std::move(items_[position]); removeAt(position); return value; }
    T takeFirst() { return takeAt(0); }
    T takeLast() { return takeAt(size() - 1); }
    T &operator[](int position) { return items_[position]; }
    const T &operator[](int position) const { return items_[position]; }
    T &at(int position) { return items_.at(static_cast<std::size_t>(position)); }
    const T &at(int position) const { return items_.at(static_cast<std::size_t>(position)); }
    T value(int position, const T &fallback = T()) const {
        return position >= 0 && position < size() ? items_[position] : fallback;
    }
    T &first() { return items_.front(); }
    const T &first() const { return items_.front(); }
    T &last() { return items_.back(); }
    const T &last() const { return items_.back(); }
    T &front() { return first(); }
    const T &front() const { return first(); }
    T &back() { return last(); }
    const T &back() const { return last(); }
    bool contains(const T &value) const { return indexOf(value) >= 0; }
    int count(const T &value) const { return static_cast<int>(std::count(begin(), end(), value)); }
    int indexOf(const T &value, int from = 0) const {
        if (from < 0) from = std::max(0, size() + from);
        for (int index = from; index < size(); ++index) if (items_[index] == value) return index;
        return -1;
    }
    int lastIndexOf(const T &value, int from = -1) const {
        if (from < 0) from += size();
        for (int index = std::min(from, size() - 1); index >= 0; --index)
            if (items_[index] == value) return index;
        return -1;
    }
    QList mid(int position, int count = -1) const {
        position = std::max(0, position);
        if (position >= size()) return {};
        const int last = count < 0 ? size() : std::min(size(), position + count);
        return QList(begin() + position, begin() + last);
    }
    QList &operator<<(const T &value) { append(value); return *this; }
    QList &operator<<(const QList &other) { append(other); return *this; }
    QList &operator+=(const T &value) { append(value); return *this; }
    QList &operator+=(const QList &other) { append(other); return *this; }
    friend QList operator+(QList left, const QList &right) { left.append(right); return left; }
    friend bool operator==(const QList &a, const QList &b) { return a.items_ == b.items_; }
    friend bool operator!=(const QList &a, const QList &b) { return !(a == b); }
    iterator begin() { return items_.begin(); }
    iterator end() { return items_.end(); }
    const_iterator begin() const { return items_.begin(); }
    const_iterator end() const { return items_.end(); }
    const_iterator constBegin() const { return items_.begin(); }
    const_iterator constEnd() const { return items_.end(); }
    const_iterator cbegin() const { return items_.cbegin(); }
    const_iterator cend() const { return items_.cend(); }
    reverse_iterator rbegin() { return items_.rbegin(); }
    reverse_iterator rend() { return items_.rend(); }
    const_reverse_iterator rbegin() const { return items_.rbegin(); }
    const_reverse_iterator rend() const { return items_.rend(); }
};

template<class T> using QVector = QList<T>;
template<class T> class QStack : public QList<T> {
public:
    void push(const T &value) { this->append(value); }
    T pop() { return this->takeLast(); }
    T &top() { return this->last(); }
    const T &top() const { return this->last(); }
};
template<class A, class B> using QPair = std::pair<A, B>;
template<class A, class B> QPair<A, B> qMakePair(A a, B b) { return {std::move(a), std::move(b)}; }

template<class Key, class Value, bool Multi = false>
class NativeMap {
    using Storage = std::conditional_t<Multi, std::multimap<Key, Value>, std::map<Key, Value>>;
    Storage items_;
    template<class Iter> class MapIterator {
        Iter position_;
        friend class NativeMap;
        explicit MapIterator(Iter position) : position_(position) {}
    public:
        using iterator_category = std::bidirectional_iterator_tag;
        using value_type = Value;
        using difference_type = std::ptrdiff_t;
        using reference = decltype((std::declval<Iter>()->second));
        using pointer = std::add_pointer_t<std::remove_reference_t<reference>>;
        MapIterator() = default;
        const Key &key() const { return position_->first; }
        reference value() const { return position_->second; }
        reference operator*() const { return value(); }
        pointer operator->() const { return &position_->second; }
        MapIterator &operator++() { ++position_; return *this; }
        MapIterator operator++(int) { const auto old = *this; ++*this; return old; }
        MapIterator &operator--() { --position_; return *this; }
        MapIterator operator--(int) { const auto old = *this; --*this; return old; }
        bool operator==(const MapIterator &other) const { return position_ == other.position_; }
        bool operator!=(const MapIterator &other) const { return !(*this == other); }
    };
public:
    using iterator = MapIterator<typename Storage::iterator>;
    using const_iterator = MapIterator<typename Storage::const_iterator>;
    int size() const { return static_cast<int>(items_.size()); }
    int count() const { return size(); }
    int count(const Key &key) const { return static_cast<int>(items_.count(key)); }
    bool isEmpty() const { return items_.empty(); }
    bool contains(const Key &key) const { return items_.find(key) != items_.end(); }
    void clear() { items_.clear(); }
    iterator insert(const Key &key, const Value &value) {
        if constexpr (Multi) {
            // QMultiMap returns newest values first for the same key. Prefix
            // redefinitions rely on that ordering when selecting a unit group.
            return iterator(items_.emplace_hint(items_.lower_bound(key), key, value));
        } else {
            return iterator(items_.insert_or_assign(key, value).first);
        }
    }
    int remove(const Key &key) { return static_cast<int>(items_.erase(key)); }
    Value take(const Key &key) {
        const auto found = items_.find(key);
        if (found == items_.end()) return {};
        Value value = std::move(found->second); items_.erase(found); return value;
    }
    Value value(const Key &key, const Value &fallback = Value()) const {
        const auto found = items_.find(key);
        return found == items_.end() ? fallback : found->second;
    }
    Value &operator[](const Key &key) {
        if constexpr (Multi) {
            auto found = items_.find(key);
            if (found == items_.end()) found = items_.emplace(key, Value());
            return found->second;
        } else { return items_[key]; }
    }
    Value operator[](const Key &key) const { return value(key); }
    QList<Value> values() const {
        QList<Value> values;
        for (const auto &item : items_) values.append(item.second);
        return values;
    }
    QList<Value> values(const Key &key) const {
        QList<Value> values;
        const auto range = items_.equal_range(key);
        for (auto i = range.first; i != range.second; ++i) values.append(i->second);
        return values;
    }
    QList<Key> keys() const {
        QList<Key> keys;
        for (const auto &item : items_) keys.append(item.first);
        return keys;
    }
    iterator begin() { return iterator(items_.begin()); }
    iterator end() { return iterator(items_.end()); }
    const_iterator begin() const { return const_iterator(items_.begin()); }
    const_iterator end() const { return const_iterator(items_.end()); }
    const_iterator constBegin() const { return begin(); }
    const_iterator constEnd() const { return end(); }
    const_iterator cbegin() const { return begin(); }
    const_iterator cend() const { return end(); }
    iterator find(const Key &key) { return iterator(items_.find(key)); }
    const_iterator find(const Key &key) const { return const_iterator(items_.find(key)); }
    const_iterator constFind(const Key &key) const { return find(key); }
    iterator erase(iterator position) { return iterator(items_.erase(position.position_)); }
    iterator lowerBound(const Key &key) { return iterator(items_.lower_bound(key)); }
    const_iterator lowerBound(const Key &key) const { return const_iterator(items_.lower_bound(key)); }
    friend bool operator==(const NativeMap &a, const NativeMap &b) { return a.items_ == b.items_; }
    friend bool operator!=(const NativeMap &a, const NativeMap &b) { return !(a == b); }
};
template<class Key, class Value> using QMap = NativeMap<Key, Value>;
template<class Key, class Value> using QHash = NativeMap<Key, Value>;
template<class Key, class Value> using QMultiMap = NativeMap<Key, Value, true>;
template<class Key, class Value> using QMultiHash = NativeMap<Key, Value, true>;

template<class Key, class Value>
class QMapIterator {
    QMap<Key, Value> snapshot_;
    typename QMap<Key, Value>::const_iterator next_;
    typename QMap<Key, Value>::const_iterator current_;
public:
    explicit QMapIterator(const QMap<Key, Value> &map) : snapshot_(map), next_(snapshot_.constBegin()), current_(snapshot_.constEnd()) {}
    bool hasNext() const { return next_ != snapshot_.constEnd(); }
    auto next() { current_ = next_++; return current_; }
    const Key &key() const { return current_.key(); }
    const Value &value() const { return current_.value(); }
    void toFront() { next_ = snapshot_.constBegin(); current_ = snapshot_.constEnd(); }
};

template<class T>
class QSet {
    std::set<T> items_;
public:
    using iterator = typename std::set<T>::iterator;
    using const_iterator = typename std::set<T>::const_iterator;
    QSet() = default;
    QSet(std::initializer_list<T> values) : items_(values) {}
    template<class Iterator> QSet(Iterator first, Iterator last) : items_(first, last) {}
    int size() const { return static_cast<int>(items_.size()); }
    int count() const { return size(); }
    bool isEmpty() const { return items_.empty(); }
    bool contains(const T &value) const { return items_.find(value) != items_.end(); }
    iterator insert(const T &value) { return items_.insert(value).first; }
    bool remove(const T &value) { return items_.erase(value) != 0; }
    void clear() { items_.clear(); }
    QList<T> values() const { return QList<T>(begin(), end()); }
    QSet &unite(const QSet &other) { items_.insert(other.begin(), other.end()); return *this; }
    QSet &operator<<(const T &value) { insert(value); return *this; }
    iterator begin() { return items_.begin(); }
    iterator end() { return items_.end(); }
    const_iterator begin() const { return items_.begin(); }
    const_iterator end() const { return items_.end(); }
    const_iterator cbegin() const { return items_.cbegin(); }
    const_iterator cend() const { return items_.cend(); }
    const_iterator constBegin() const { return begin(); }
    const_iterator constEnd() const { return end(); }
    friend bool operator==(const QSet &a, const QSet &b) { return a.items_ == b.items_; }
    friend bool operator!=(const QSet &a, const QSet &b) { return !(a == b); }
};

class QStringList : public QList<QString> {
public:
    using QList<QString>::QList;
    using QList<QString>::contains;
    QStringList() = default;
    QStringList(const QList<QString> &items) : QList<QString>(items) {}
    QStringList(const QString &item) { append(item); }
    QString join(const QString &separator) const {
        QString result;
        for (int i = 0; i < size(); ++i) { if (i) result += separator; result += at(i); }
        return result;
    }
    QString join(QChar separator) const { return join(QString(separator)); }
    QString join(char separator) const { return join(QChar(separator)); }
    void sort(Qt::CaseSensitivity sensitivity = Qt::CaseSensitive) {
        std::sort(begin(), end(), [sensitivity](const QString &a, const QString &b) {
            return sensitivity == Qt::CaseSensitive ? a < b : a.toLower() < b.toLower();
        });
    }
    bool contains(const QString &value, Qt::CaseSensitivity sensitivity) const {
        if (sensitivity == Qt::CaseSensitive) return QList<QString>::contains(value);
        const auto lower = value.toLower();
        for (const auto &item : *this) if (item.toLower() == lower) return true;
        return false;
    }
    QStringList filter(const QString &value, Qt::CaseSensitivity sensitivity = Qt::CaseSensitive) const {
        QStringList result;
        for (const auto &item : *this) if (item.contains(value, sensitivity)) result.append(item);
        return result;
    }
    QStringList &operator<<(const QString &value) { append(value); return *this; }
    QStringList &operator<<(const QStringList &values) { append(values); return *this; }
};

template<class Container> void qDeleteAll(const Container &container) { for (auto pointer : container) delete pointer; }
