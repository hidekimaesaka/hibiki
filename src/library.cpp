#include "library.h"
#include <QtConcurrent>

Library::Library(QString dir):db(dir) {
    db.init();
    refresh();
    connect(&watcher,&QFutureWatcher<Scan>::finished,this,[this]{
        auto s=watcher.result();
        emit scanning();
        if(!s.error.isEmpty()) emit notice(s.error);
        else if(!silent) emit notice(QString("%1 novas faixas · %2 falhas de leitura").arg(s.added).arg(s.errors));
        if(s.changed || !silent) refresh();
        if(s.playlist) emit openList(s.playlist);
    });
    connect(&timer,&QTimer::timeout,this,[this] { if(!busy()) scan({}); });
    timer.start(60000);
    QTimer::singleShot(0,this,[this]{if(!busy()) scan({});});
}
void Library::refresh() {
    size=db.value("SELECT count(*) FROM tracks").toInt();
    savedLists.clear();
    for(auto r:db.query("SELECT l.*,count(e.id) amount FROM lists l LEFT JOIN entries e ON e.list=l.id "
                        "GROUP BY l.id ORDER BY section COLLATE NOCASE,title COLLATE NOCASE")) savedLists<<r;
    emit changed();
}
QStringList Library::folders() {
    QStringList result;
    for(const auto &row:db.query("SELECT path FROM roots ORDER BY path")) result<<row.value("path").toString();
    return result;
}
void Library::stopWatching(QString folder) {
    db.query("DELETE FROM roots WHERE path=?",{folder});
    emit notice("Monitoramento desativado. As faixas importadas continuam na biblioteca.");
}
void Library::scan(QList<QUrl> files,bool refreshAll) {
    if(busy()) {emit notice("Aguarde o fim da leitura atual.");return;}
    QStringList paths;
    QString playlist;
    for(auto &f:files) {
        auto path=local(f);
        if(path.isEmpty()) continue;
        if(path.endsWith(".m3u8",Qt::CaseInsensitive)||path.endsWith(".m3u",Qt::CaseInsensitive)) playlist=path;
        else paths<<path;
    }
    silent=files.isEmpty() && !refreshAll;
    if(refreshAll) paths<<":refresh";
    watcher.setFuture(QtConcurrent::run(indexFiles,db.dir,paths,playlist));
    emit scanning();
}
void Library::browse(QString page,QString key,QString text,QString filter,QString order) {
    QString select="m.*", join, group, sort="albumArtist, album, disc, number, title";
    QStringList where{"1"};
    QVariantList args;
    if(page=="albums" || page=="home") {
        select="album title, albumArtist artist, albumKey ref, max(cover) cover, count(*) amount, year, max(added) recent";
        group=" GROUP BY albumKey";
        sort=page=="home"?"recent DESC, max(id) DESC":"album COLLATE NOCASE";
    } else if(page=="artists" || page=="folders" || page=="genres" || page=="years") {
        auto field=QString(page=="artists"?"artist":page=="folders"?"folder":page=="genres"?"genre":"year");
        select=field+" title,"+field+" ref,max(cover) cover,count(*) amount";
        group=" GROUP BY "+field;
        sort=field+" COLLATE NOCASE";
    } else if(page=="album" || page=="artist" || page=="folder" || page=="year" || page=="genre") {
        where<<(page=="album"?"albumKey":page)+"=?";
        args<<key;
        sort="album,disc,number,title";
    } else if(page=="favorites") where<<"favorite=1";
    else if(page=="missing") where<<"available=0";
    else if(page=="duplicates") where<<"fingerprint IN (SELECT fingerprint FROM tracks GROUP BY fingerprint HAVING count(*)>1)";
    else if(page=="history") {
        join=" JOIN (SELECT track,max(id) last FROM history GROUP BY track) h ON h.track=m.id";
        sort="h.last DESC";
    } else if(page=="list") {
        select+=",e.id entry";
        join=" JOIN entries e ON e.track=m.id";
        where<<"e.list=?";
        args<<key;
        sort="e.pos,e.id";
    } else sort="title COLLATE NOCASE";
    if(filter=="hi") where<<"bits>=24 AND rate>48000";
    if(filter=="lossless") where<<"codec IN ('FLAC','ALAC','WAV','AIF','AIFF')";
    if(filter=="compressed") where<<"codec NOT IN ('FLAC','ALAC','WAV','AIF','AIFF')";
    QStringList terms;
    for(auto word:text.split(QRegularExpression("[^\\p{L}\\p{N}]+"),Qt::SkipEmptyParts)) terms<<"\""+word+"\"*";
    if(!terms.empty()) {
        where<<"m.id IN (SELECT rowid FROM search WHERE search MATCH ?)";
        args<<terms.join(" AND ");
    }
    if(order=="name") sort="title COLLATE NOCASE";
    if(order=="new") sort=group.isEmpty()?"m.id DESC":"max(m.id) DESC";
    const auto sql="SELECT "+select+" FROM music m"+join+" WHERE "+where.join(" AND ")+group+" ORDER BY "+sort;
    auto *job=new QFutureWatcher<Rows>(this);
    connect(job,&QFutureWatcher<Rows>::finished,this,[this,job,g=++generation]{
        job->deleteLater();
        if(g!=generation) return;
        try {table.assign(job->result()); emit loaded();}
        catch(...) { emit notice("Não foi possível consultar a biblioteca."); }
    });
    job->setFuture(QtConcurrent::run([dir=db.dir,sql,args]{return Db(dir).query(sql,args);}));
}
QVariantMap Library::track(int id) { return db.query("SELECT * FROM music WHERE id=?",{id}).value(0); }
void Library::apply(const QString &sql,const QVariantList &args) {
    db.query(sql,args);
    refresh();
}
void Library::favorite(int id){apply("UPDATE tracks SET favorite=1-favorite WHERE id=?",{id});}
QString Library::saveArt(QUrl url) {
    QFile f(local(url));
    QString result;
    if(f.open(QIODevice::ReadOnly) && f.size()<=32*1024*1024) result=picture(db.dir,f.readAll());
    if(result.isEmpty()) emit notice("Use uma imagem JPG, PNG ou WebP válida de até 32 MB.");
    return result;
}
void Library::edit(int id,Row r,bool album) {
    auto key=track(id)["albumKey"];
    if(album) {
        db.query("BEGIN IMMEDIATE");
        db.query("INSERT OR REPLACE INTO covers VALUES(?,?,?)",{key,r["cover"],r["description"]});
        db.query("UPDATE tracks SET album=?,albumArtist=?,year=?,genre=?,edited=1 WHERE albumKey=?",
                 {r["title"],r["artist"],r["year"],r["genre"],key});
        db.query("COMMIT");
    } else db.query("UPDATE tracks SET title=?,artist=?,genre=?,year=?,edited=1 WHERE id=?",
                    {r["title"],r["artist"],r["genre"],r["year"],id});
    refresh();
}
int Library::saveList(Row r) {
    int id=r["id"].toInt();
    QVariantList args{r["title"],r["description"],r["cover"],r["section"],r["collection"].toInt()};
    if(id) db.query("UPDATE lists SET title=?,description=?,cover=?,section=?,collection=? WHERE id=?",args<<id);
    else {
        db.query("INSERT INTO lists(title,description,cover,section,collection) VALUES(?,?,?,?,?)",args);
        id=db.last();
    }
    refresh();
    return id;
}
void Library::removeList(int id) { apply("DELETE FROM lists WHERE id=?",{id}); }
void Library::duplicate(int id) {
    db.query("BEGIN IMMEDIATE");
    db.query("INSERT INTO lists(title,description,cover,section,collection) SELECT title||' (cópia)',description,cover,section,collection FROM lists WHERE id=?",{id});
    db.query("INSERT INTO entries(list,track,pos) SELECT ?,track,pos FROM entries WHERE list=?",{db.last(),id});
    db.query("COMMIT");
    refresh();
}
void Library::add(int list,int index) {
    db.query("BEGIN IMMEDIATE");
    int pos=db.value("SELECT coalesce(max(pos),-1)+1 FROM entries WHERE list=?",{list}).toInt();
    auto insert=[&](Row r){ if(r.contains("id")) db.query("INSERT INTO entries(list,track,pos) VALUES(?,?,?)",{list,r["id"],pos++}); };
    if(index==-1) {for(const auto &row:std::as_const(table.rows)) insert(row);}
    else insert(table.at(index));
    db.query("COMMIT");
    refresh();
    emit notice("Adicionado à playlist.");
}
void Library::removeEntry(int entry) { apply("DELETE FROM entries WHERE id=?",{entry}); }
void Library::move(int from,int to) {
    if(from==to || from<0 || to<0 || from>=table.count() || to>=table.count()) return;
    auto copy=table.rows;
    copy.move(from,to);
    db.query("BEGIN IMMEDIATE");
    for(int i=0;i<copy.size();i++) db.query("UPDATE entries SET pos=? WHERE id=?",{i,copy[i]["entry"]});
    db.query("COMMIT");
    refresh();
}
void Library::exportList(int id,QUrl dest) {
    auto path=local(dest);
    if(!path.endsWith(".m3u8",Qt::CaseInsensitive)) path+=".m3u8";
    QSaveFile f(path);
    if(!f.open(QIODevice::WriteOnly)) {emit notice(f.errorString());return;}
    f.write("#EXTM3U\n");
    auto dir=QFileInfo(path).absoluteDir();
    for(auto &r:db.query("SELECT path FROM tracks t JOIN entries e ON t.id=e.track WHERE e.list=? ORDER BY pos",{id})) {
        QString rel=dir.relativeFilePath(r["path"].toString());
        if(rel.startsWith('#')) rel="./"+rel;
        f.write(rel.toUtf8()+"\n");
    }
    emit notice(f.commit()?"Playlist exportada.":f.errorString());
}
