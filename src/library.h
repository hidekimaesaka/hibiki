#pragma once
#include "database.h"

class Table : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY changed)
public:
    Rows rows;
    int rowCount(const QModelIndex &parent={}) const override {return parent.isValid()?0:count();}
    int count() const {return int(rows.size());}
    QHash<int,QByteArray> roleNames() const override {return {{Qt::UserRole,"itemData"}};}
    QVariant data(const QModelIndex &index,int role) const override {
        return role==Qt::UserRole && index.isValid() && index.row()<count()?QVariant(rows.at(index.row())):QVariant();
    }
    Q_INVOKABLE QVariantMap at(int i) const {return i>=0 && i<count()?rows.at(i):Row();}
    void assign(const Rows &items) {beginResetModel(); rows=items; endResetModel(); emit changed();}
signals:
    void changed();
};
class Library : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY scanning)
    Q_PROPERTY(int total READ total NOTIFY changed)
    Q_PROPERTY(QVariantList lists READ lists NOTIFY changed)
public:
    Db db;
    Table table;
    Library(QString dir);
    Q_INVOKABLE QString tint() const {
        const QString saved=QSettings().value("accent","#ffffff").toString();
        return saved=="#bcf582" ? "#ffffff" : saved;
    }
    Q_INVOKABLE void setTint(QString tint) {QSettings().setValue("accent",tint);}
    Q_INVOKABLE int fontScale() const {return qBound(40,QSettings().value("fontScale",50).toInt(),100);}
    Q_INVOKABLE void setFontScale(int percent) {QSettings().setValue("fontScale",qBound(40,percent,100));}
    bool busy() const { return watcher.isRunning(); }
    int total() const {return size;}
    QVariantList lists() const {return savedLists;}
    Q_INVOKABLE void scan(QList<QUrl> files={}, bool refresh=false);
    Q_INVOKABLE QStringList folders();
    Q_INVOKABLE void stopWatching(QString folder);
    Q_INVOKABLE void browse(QString page,QString key,QString text,QString filter,QString order);
    Q_INVOKABLE void favorite(int id);
    Q_INVOKABLE void edit(int track, QVariantMap data,bool album);
    Q_INVOKABLE int saveList(QVariantMap data);
    Q_INVOKABLE void removeList(int id);
    Q_INVOKABLE void duplicate(int id);
    Q_INVOKABLE void add(int list,int index);
    Q_INVOKABLE void removeEntry(int entry);
    Q_INVOKABLE void move(int from,int to);
    Q_INVOKABLE void exportList(int id,QUrl dest);
    Q_INVOKABLE QString saveArt(QUrl url);
    Q_INVOKABLE QVariantMap track(int id);
    void refresh();
signals:
    void notice(QString message);
    void changed();
    void scanning();
    void loaded();
    void openList(int id);
private:
    int size=0, generation=0;
    QFutureWatcher<Scan> watcher;
    QTimer timer;
    QVariantList savedLists;
    bool silent=false;
    void apply(const QString &sql,const QVariantList &args);
};
