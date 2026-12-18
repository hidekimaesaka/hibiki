#include "database.h"
#include <QImageReader>
#include <stdexcept>
Db::Db(const QString &path) : dir(path) {
    QDir().mkpath(dir + "/art");
    const QString database=QFile::exists(dir+"/sonora.db") && !QFile::exists(dir+"/hibiki.db")
        ? dir+"/sonora.db" : dir+"/hibiki.db";
    if (sqlite3_open(database.toUtf8(), &db) != SQLITE_OK) {
        sqlite3_close(db);
        throw std::runtime_error("Não foi possível abrir a biblioteca.");
    }
    sqlite3_busy_timeout(db, 3500);
    query("PRAGMA foreign_keys=ON");
}
Rows Db::query(const QString &sql, const QVariantList &args) {
    sqlite3_stmt *p = nullptr;
    auto fail = [this]{ throw std::runtime_error(sqlite3_errmsg(db)); };
    if (sqlite3_prepare_v2(db, sql.toUtf8(), -1, &p, nullptr) != SQLITE_OK) fail();
    std::unique_ptr<sqlite3_stmt,decltype(&sqlite3_finalize)> guard(p,sqlite3_finalize);
    int i = 0;
    for (auto &a : args) {
        ++i;
        if (!a.isValid()) sqlite3_bind_null(p,i);
        else if (a.typeId()==QMetaType::Int || a.typeId()==QMetaType::LongLong || a.typeId()==QMetaType::Bool)
            sqlite3_bind_int64(p,i,a.toLongLong());
        else sqlite3_bind_text(p,i,a.toString().toUtf8(),-1,SQLITE_TRANSIENT);
    }
    Rows rows;
    int rc;
    while ((rc=sqlite3_step(p))==SQLITE_ROW) {
        Row r;
        for (int n=0;n<sqlite3_column_count(p);n++) {
            QVariant v;
            switch(sqlite3_column_type(p,n)) {
            case SQLITE_INTEGER: v = qlonglong(sqlite3_column_int64(p,n)); break;
            case SQLITE_FLOAT: v = sqlite3_column_double(p,n); break;
            case SQLITE_NULL: break;
            default: v = QString::fromUtf8(reinterpret_cast<const char*>(sqlite3_column_text(p,n)));
            }
            r.insert(QString::fromUtf8(sqlite3_column_name(p,n)),v);
        }
        rows.append(r);
    }
    if (rc!=SQLITE_DONE) fail();
    return rows;
}
QVariant Db::value(const QString &sql, const QVariantList &args) {
    const auto rows=query(sql,args);
    return rows.empty() ? QVariant() : rows.first().first();
}
void Db::init() {
    const char *sql=R"SQL(
    PRAGMA journal_mode=WAL;
    BEGIN;
    CREATE TABLE IF NOT EXISTS roots(path TEXT PRIMARY KEY);
    CREATE TABLE IF NOT EXISTS tracks(
        id INTEGER PRIMARY KEY, path TEXT UNIQUE NOT NULL, folder TEXT, fingerprint TEXT,
        size INTEGER, modified INTEGER, available INTEGER DEFAULT 1, title TEXT,
        artist TEXT, album TEXT, albumArtist TEXT, albumKey TEXT, genre TEXT, year INTEGER,
        disc INTEGER, number INTEGER, codec TEXT, rate INTEGER, bits INTEGER, channels INTEGER,
        bitrate INTEGER, duration INTEGER, art TEXT, favorite INTEGER DEFAULT 0,
        added INTEGER DEFAULT (unixepoch()), edited INTEGER DEFAULT 0);
    CREATE INDEX IF NOT EXISTS fingerprints ON tracks(fingerprint);
    CREATE INDEX IF NOT EXISTS albums ON tracks(albumKey);
    CREATE TABLE IF NOT EXISTS covers(albumKey TEXT PRIMARY KEY, image TEXT, description TEXT);
    CREATE VIEW IF NOT EXISTS music AS SELECT t.*,coalesce(nullif(c.image,''),art) cover,
        coalesce(c.description,'') description FROM tracks t LEFT JOIN covers c USING(albumKey);
    CREATE VIRTUAL TABLE IF NOT EXISTS search USING fts5(title,artist,album,albumArtist,genre,year,
        tokenize='unicode61 remove_diacritics 2');
    CREATE TRIGGER IF NOT EXISTS track_insert AFTER INSERT ON tracks BEGIN
        INSERT INTO search(rowid,title,artist,album,albumArtist,genre,year) VALUES(new.id,new.title,new.artist,new.album,new.albumArtist,new.genre,new.year);
    END;
    CREATE TRIGGER IF NOT EXISTS track_update AFTER UPDATE OF title,artist,album,albumArtist,genre,year ON tracks BEGIN
        DELETE FROM search WHERE rowid=new.id;
        INSERT INTO search(rowid,title,artist,album,albumArtist,genre,year)
        VALUES(new.id,new.title,new.artist,new.album,new.albumArtist,new.genre,new.year);
    END;
    CREATE TABLE IF NOT EXISTS lists(id INTEGER PRIMARY KEY, title TEXT, description TEXT, cover TEXT,
        section TEXT, collection INTEGER);
    CREATE TABLE IF NOT EXISTS entries(id INTEGER PRIMARY KEY, list INTEGER REFERENCES lists ON DELETE CASCADE,
        track INTEGER REFERENCES tracks, pos INTEGER);
    CREATE INDEX IF NOT EXISTS ordering ON entries(list,pos);
    CREATE TABLE IF NOT EXISTS history(id INTEGER PRIMARY KEY, track INTEGER REFERENCES tracks, played INTEGER DEFAULT (unixepoch()));
    CREATE TABLE IF NOT EXISTS queue(pos INTEGER PRIMARY KEY, track INTEGER REFERENCES tracks);
    COMMIT;
    )SQL";
    if(sqlite3_exec(db,sql,nullptr,nullptr,nullptr)!=SQLITE_OK) throw std::runtime_error(sqlite3_errmsg(db));
}
QString local(const QUrl &url) {
    if(!url.isLocalFile()) return {};
    return QDir::cleanPath(url.toLocalFile());
}
QString picture(const QString &dir, const QByteArray &bytes) {
    if(bytes.isEmpty() || bytes.size()>32*1024*1024) return {};
    const auto hash=QCryptographicHash::hash(bytes,QCryptographicHash::Sha256).toHex();
    const QString path=dir+"/art/"+hash+".jpg";
    if (!QFile::exists(path)) {
        QBuffer input;
        input.setData(bytes);
        input.open(QIODevice::ReadOnly);
        QImageReader reader(&input);
        reader.setAutoTransform(true);
        const auto format=reader.format();
        if(format!="jpeg" && format!="png" && format!="webp") return {};
        const QSize size=reader.size();
        if(!size.isValid() || qint64(size.width())*size.height()>64000000) return {};
        if (size.width()>1800 || size.height()>1800)
            reader.setScaledSize(size.scaled(1800,1800,Qt::KeepAspectRatio));
        QImage img=reader.read();
        QSaveFile file(path);
        if(img.isNull() || !file.open(QFile::WriteOnly) || !img.save(&file,"JPEG",94) || !file.commit()) return {};
        img.scaled(360,360,Qt::KeepAspectRatio,Qt::SmoothTransformation).save(path+".thumb.jpg","JPEG",89);
    }
    return QUrl::fromLocalFile(path).toString();
}
