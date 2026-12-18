#include "decoder.h"
#include <taglib/fileref.h>
#include <taglib/tag.h>

static QString tag(AVFormatContext *ctx,AVStream *s,const char *key) {
    auto *v=av_dict_get(ctx->metadata,key,nullptr,0);
    if(!v) v=av_dict_get(s->metadata,key,nullptr,0);
    return v?QString::fromUtf8(v->value).trimmed():QString();
}
static QString signature(QFile &f) {
    QCryptographicHash hash(QCryptographicHash::Sha256);
    hash.addData(QByteArray::number(f.size()));
    hash.addData(f.read(65536));
    if (f.size()>65536) {
        if(f.size()>196608) {
            f.seek(f.size()/2-32768);
            hash.addData(f.read(65536));
        }
        f.seek(qMax<qint64>(65536,f.size()-65536));
        hash.addData(f.read(65536));
    }
    return hash.result().toHex();
}
static QString coverFor(const QFileInfo &fi,Decoder &d,const QString &dir) {
    for(unsigned i=0;i<d.ctx->nb_streams;++i) {
        const auto &pic=d.ctx->streams[i]->attached_pic;
        if(pic.size>0 && pic.size<=32*1024*1024) {
            QString art=picture(dir,QByteArray::fromRawData(reinterpret_cast<const char*>(pic.data),pic.size));
            if(!art.isEmpty()) return art;
        }
    }
    auto folder=fi.absoluteDir();
    auto names=folder.entryList({"cover.*","folder.*","front.*"},QDir::Files);
    for(auto name:names) {
        QFile image(folder.filePath(name));
        if(!image.open(QIODevice::ReadOnly) || image.size()>32*1024*1024) continue;
        QString art=picture(dir,image.readAll());
        if(!art.isEmpty()) return art;
    }
    return {};
}
static void readOne(Db &db,const QFileInfo &fi,Scan &scan,bool refresh) {
    auto path=fi.absoluteFilePath();
    auto modified=fi.lastModified().toMSecsSinceEpoch();
    auto old=db.query("SELECT id,modified,size,available,edited FROM tracks WHERE path=?",{path});
    if(!old.empty() && !refresh && old[0]["modified"]==modified && old[0]["size"]==fi.size()) {
        if(!old[0]["available"].toBool()) {
            db.query("UPDATE tracks SET available=1 WHERE path=?",{path});
            scan.changed=true;
        }
        return;
    }
    QFile f(path);
    if(!f.open(QIODevice::ReadOnly)) throw std::runtime_error("Falha de leitura");
    auto hash=signature(f);
    Decoder d;
    d.open(path,true);
    auto *s=d.audio();
    auto prop=[&](const char *key){return tag(d.ctx,s,key);};
    QString title=prop("title"), artist=prop("artist"), album=prop("album"), genre=prop("genre");
    int year=prop("date").left(4).toInt(),number=prop("track").section('/',0,0).toInt();
#ifdef Q_OS_WIN
    TagLib::FileRef ref(path.toStdWString().c_str(),false);
#else
    TagLib::FileRef ref(path.toUtf8().constData(),false);
#endif
    if(!ref.isNull() && ref.tag()) {
        auto *t=ref.tag();
        auto use=[](QString &dest,const TagLib::String &v){if(dest.isEmpty()) dest=QString::fromStdString(v.to8Bit(true)).trimmed();};
        use(title,t->title()); use(artist,t->artist()); use(album,t->album()); use(genre,t->genre());
        if(!year) year=int(t->year());
        if(!number) number=int(t->track());
    }
    if(title.isEmpty()) title=fi.completeBaseName();
    if(artist.isEmpty()) artist="Artista desconhecido";
    QString aa=prop("album_artist");
    if(aa.isEmpty()) aa=artist;
    QString key=album.isEmpty()?fi.absolutePath():aa.toCaseFolded()+QChar(31)+album.toCaseFolded()+QChar(31)+QString::number(year);
    if(album.isEmpty()) album=fi.absoluteDir().dirName();
    int disc=prop("disc").section('/',0,0).toInt();
    auto cover=coverFor(fi,d,db.dir);
    int length=s->duration!=AV_NOPTS_VALUE?int(av_rescale_q(s->duration,s->time_base,{1,1000})):
        (d.ctx->duration>0?int(d.ctx->duration/1000):0);
    auto codec=QString::fromLatin1(avcodec_get_name(s->codecpar->codec_id)).toUpper();
    if(codec.startsWith("PCM_")) codec=fi.suffix().toUpper();
    if(old.empty()) {
        auto matches=db.query("SELECT id,path,edited FROM tracks WHERE fingerprint=?",{hash});
        if(matches.size()==1 && !QFileInfo::exists(matches[0]["path"].toString())) old=matches;
    }
    db.query("BEGIN IMMEDIATE");
    int id;
    if(old.empty()) {
        db.query("INSERT INTO tracks(path) VALUES(?)",{path});
        id=db.last();
        scan.added++;
    } else id=old[0]["id"].toInt();
    db.query("UPDATE tracks SET path=?,folder=?,fingerprint=?,size=?,modified=?,available=1,codec=?,"
             "rate=?,bits=?,channels=?,bitrate=?,duration=?,art=? WHERE id=?",
             {path,fi.absolutePath(),hash,fi.size(),modified,codec,d.source.rate,d.source.bits,d.source.channels,
             qlonglong(d.ctx->bit_rate/1000),length,cover,id});
    if(old.empty() || !old[0]["edited"].toBool())
        db.query("UPDATE tracks SET title=?,artist=?,album=?,albumArtist=?,albumKey=?,genre=?,year=?,disc=?,number=? WHERE id=?",
                 {title,artist,album,aa,key,genre,year,disc,number,id});
    db.query("COMMIT");
    scan.changed=true;
}
Scan indexFiles(QString dir,QStringList paths,QString m3u) {
    Scan scan;
    try {
        Db db(dir);
        db.query("PRAGMA synchronous=NORMAL");
        bool refresh=paths.contains(":refresh");
        paths.removeAll(":refresh");
        QStringList playlist;
        if(!m3u.isEmpty()) {
            QFile file(m3u);
            if(!file.open(QIODevice::ReadOnly) || file.size()>32*1024*1024) throw std::runtime_error("Playlist inválida");
            auto folder=QFileInfo(file).absoluteDir();
            QTextStream stream(&file);
            while(!stream.atEnd()) {
                QString line=stream.readLine().trimmed();
                if(line.isEmpty() || line.startsWith('#')) continue;
                line.replace('\\','/');
                if(line.startsWith("file:")) line=local(QUrl(line));
                if(line.isEmpty() || line.contains("://") || line.startsWith("//") || line.contains('\0')) {scan.errors++; continue;}
                auto path=QDir::cleanPath(folder.absoluteFilePath(line));
                playlist<<path;
                paths<<path;
            }
        }
        if(paths.isEmpty()) {
            for(auto &r:db.query("SELECT path FROM roots")) paths<<r["path"].toString();
            for(auto &r:db.query("SELECT path FROM tracks WHERE available=0")) paths<<r["path"].toString();
        }
        QSet<QString> files;
        const QStringList filters={"*.mp3","*.flac","*.m4a","*.aac","*.wav","*.aif","*.aiff","*.ogg","*.oga","*.opus","*.alac"};
        for(auto &path:paths) {
            QFileInfo info(path);
            if(info.isDir()) {
                db.query("INSERT OR IGNORE INTO roots VALUES(?)",{info.absoluteFilePath()});
                QDirIterator it(path,filters,QDir::Files,QDirIterator::Subdirectories);
                while(it.hasNext()) files.insert(it.next());
            } else if(info.isFile() && QDir::match(filters,info.fileName())) files.insert(info.absoluteFilePath());
        }
        for(auto r:db.query("SELECT path,available FROM tracks")) {
            QString path=r["path"].toString();
            QFileInfo existing(path);
            if(!existing.exists()) {
                if(r["available"].toBool()) {
                    scan.changed=true;
                    db.query("UPDATE tracks SET available=0 WHERE path=?",{path});
                }
            } else if(refresh || paths.isEmpty()) files.insert(path);
        }
        for(auto &path:files) {
            try {readOne(db,QFileInfo(path),scan,refresh);}
            catch(const std::exception &e) {
                ++scan.errors;
                db.query("UPDATE tracks SET available=0 WHERE path=?",{path});
                scan.changed=true;
                qWarning()<<"Leitura:"<<QFileInfo(path).fileName()<<e.what();
            }
        }
        if(!m3u.isEmpty()) {
            db.query("BEGIN IMMEDIATE");
            db.query("INSERT INTO lists(title,description,cover,section,collection) VALUES(?,'','','',0)",{QFileInfo(m3u).completeBaseName()});
            scan.playlist=db.last();
            int pos=0;
            for(auto &path:playlist) {
                auto id=db.value("SELECT id FROM tracks WHERE path=?",{path});
                if(id.isValid()) db.query("INSERT INTO entries(list,track,pos) VALUES(?,?,?)",{scan.playlist,id,pos++});
                else ++scan.errors;
            }
            db.query("COMMIT");
            scan.changed=true;
        }
    } catch(const std::exception &e) { scan.error=QString::fromUtf8(e.what()); }
    return scan;
}
