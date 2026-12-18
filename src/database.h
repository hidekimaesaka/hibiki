#pragma once
#include <QtCore>
#include <sqlite3.h>

using Row = QVariantMap;
using Rows = QList<Row>;
class Db {
    sqlite3 *db = nullptr;
public:
    explicit Db(const QString &dir);
    ~Db() { sqlite3_close(db); }
    Q_DISABLE_COPY(Db)
    void init();
    Rows query(const QString &sql, const QVariantList &args = {});
    QVariant value(const QString &sql, const QVariantList &args = {});
    int last() const { return int(sqlite3_last_insert_rowid(db)); }
    QString dir;
};
QString local(const QUrl &url);
QString picture(const QString &dir, const QByteArray &data);
struct Scan {
    int added = 0;
    int errors = 0;
    int playlist = 0;
    bool changed = false;
    QString error;
};
Scan indexFiles(QString dir, QStringList paths, QString m3u);
