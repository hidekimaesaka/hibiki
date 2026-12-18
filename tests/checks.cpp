#include "audio.h"
#include <QtTest>
#include <QImage>
#include <QPainter>

static void fixture(const QString &path,const QString &album,const QString &artist,const QString &title,int n=1) {
    QStringList args{"-hide_banner","-loglevel","error","-f","lavfi","-i",
        "sine=frequency="+QString::number(330+n*30)+":sample_rate=96000:duration=0.75",
        "-ac","2","-metadata","artist="+artist,"-metadata","album="+album,
        "-metadata","title="+title,"-metadata","track="+QString::number(n),"-metadata","date=2026"};
    if(path.endsWith(".flac"))args<<"-sample_fmt"<<"s32"<<"-bits_per_raw_sample"<<"24";
    QCOMPARE(QProcess::execute("ffmpeg",args<<path),0);
}
static QByteArray pcm(const QString &path, Format f={}) {
    Decoder decoder;
    decoder.open(path);
    if(f.rate==0) f={decoder.source.rate,2,32};
    decoder.configure(f,0);
    QByteArray all;
    for(;;) {
        auto block=decoder.next();
        if(block.isEmpty()) return all;
        all+=block;
    }
}
class Checks: public QObject {
    Q_OBJECT
    QTemporaryDir temp;
    QString music, flac, data;
private slots:
    void initTestCase(){
        QVERIFY(temp.isValid());
        QSettings::setDefaultFormat(QSettings::IniFormat);
        QSettings::setPath(QSettings::IniFormat,QSettings::UserScope,temp.path());
        data=temp.filePath("db");
        music=temp.filePath("Músicas");
        QDir().mkpath(music);
        flac=music+"/a.flac";
        fixture(flac,"Horizonte","Água","Maré");
        fixture(music+"/b.flac","Horizonte","Água","Sol",2);
        QImage img(100,100,QImage::Format_RGB32);
        img.fill(QColor("#e18a61"));
        QVERIFY(img.save(music+"/cover.jpg"));
        QFile bad(music+"/bad.mp3");
        QVERIFY(bad.open(QIODevice::WriteOnly));
        bad.write("invalid");
    }
    void scan(){
        Db db(data); db.init();
        auto result=indexFiles(data,{music},{});
        QCOMPARE(result.error,QString());
        QCOMPARE(result.added,2);QCOMPARE(result.errors,1);
        auto r=db.query("SELECT * FROM music WHERE title='Maré'").first();
        QCOMPARE(r["rate"].toInt(),96000);QCOMPARE(r["bits"].toInt(),24);
        QVERIFY(QFileInfo::exists(QUrl(r["cover"].toString()).toLocalFile()));
        QCOMPARE(db.value("SELECT count(*) FROM search WHERE search MATCH 'agua'").toInt(),2);
        QCOMPARE(indexFiles(data,{music},{}).added,0);
        QCOMPARE(db.value("SELECT count(*) FROM tracks").toInt(),2);
    }
    void lists(){
        Library lib(data);
        auto &db=lib.db;
        lib.table.assign(db.query("SELECT * FROM music ORDER BY number"));
        int id=lib.saveList({{"title","Teste"},{"cover",lib.table.at(0)["cover"]}});
        int song=lib.table.at(0)["id"].toInt();
        lib.favorite(song);
        lib.add(id,-1);
        lib.table.assign(db.query("SELECT id entry FROM entries ORDER BY pos"));
        lib.move(0,1);
        QCOMPARE(db.value("SELECT track FROM entries ORDER BY pos DESC LIMIT 1").toInt(),song);
        lib.duplicate(id);
        lib.removeList(id);
        QCOMPARE(db.value("SELECT count(*) FROM entries").toInt(),2);
        QString path=temp.filePath("lista.m3u8");
        lib.exportList(db.value("SELECT id FROM lists").toInt(),QUrl::fromLocalFile(path));
        int imported=indexFiles(data,{},path).playlist;
        QVERIFY(imported>0);
        QCOMPARE(db.value("SELECT count(*) FROM entries WHERE list=?",{imported}).toInt(),2);
        QVERIFY(QFileInfo::exists(flac));
        QString moved=temp.filePath("novo.flac");
        QVERIFY(QFile::rename(flac,moved));
        indexFiles(data,{},{});
        QCOMPARE(db.value("SELECT available FROM tracks WHERE id=?",{song}).toInt(),0);
        indexFiles(data,{moved},{});
        QCOMPARE(lib.track(song)["path"].toString(),moved);
        QVERIFY(lib.track(song)["favorite"].toBool());
        QVERIFY(QFile::rename(moved,flac));
        indexFiles(data,{flac},{});
        QCOMPARE(db.value("SELECT count(*) FROM tracks").toInt(),2);
    }
    void decode(){
        QCOMPARE(pcm(flac).size(),72000*8);
        QCOMPARE(pcm(flac,{48000,2,16}).size(),36000*4);
        for(auto ext:{"mp3","wav","aiff","ogg","opus","aac","m4a"}) {
            auto file=temp.filePath(QString("Test.")+ext);
            fixture(file,"Teste","Teste","Teste");
            QVERIFY(!pcm(file).isEmpty());
        }
        auto alac=temp.filePath("lossless.m4a");
        QCOMPARE(QProcess::execute("ffmpeg",{"-v","error","-i",flac,"-c:a","alac",alac}),0);
        QCOMPARE(pcm(alac),pcm(flac));
    }
#ifndef Q_OS_WIN
    void gapless(){
        auto output=temp.filePath("result.pcm");
        QFile config(temp.filePath("asound.conf"));
        QVERIFY(config.open(QIODevice::WriteOnly));
        config.write("pcm.null { type null }\npcm.snap { type file slave.pcm \"null\" file \""+output.toUtf8()+"\" format \"raw\" }\n");
        config.close();
        qputenv("ALSA_CONFIG_PATH",config.fileName().toUtf8());
        {
            Engine engine;
            QSignalSpy done(&engine,&Engine::finished),next(&engine,&Engine::advanced),path(&engine,&Engine::info);
            engine.start(1,flac,0,"raw:snap",1);
            engine.prepare(music+"/b.flac");
            QTRY_COMPARE_WITH_TIMEOUT(done.size(),1,5000);
            QCOMPARE(done.first().last().toString(),QString());
            QCOMPARE(next.size(),1);
            QVERIFY(path.first().last().toMap()["exact"].toBool());
        }
        QFile result(output);
        QVERIFY(result.open(QIODevice::ReadOnly));
        QByteArray expected;
        for(const auto &file:{flac,music+"/b.flac"}) {
            QProcess reference;
            reference.start("ffmpeg",{"-v","error","-i",file,"-f","s32le","pipe:1"});
            QVERIFY(reference.waitForFinished());
            QCOMPARE(reference.exitCode(),0);
            expected+=reference.readAllStandardOutput();
        }
        auto actual=result.readAll();
        QCOMPARE(actual.size(),expected.size());
        QVERIFY(actual==expected);
        qunsetenv("ALSA_CONFIG_PATH");
    }
#endif
    void sharedPlayback(){
        if(!qEnvironmentVariableIsSet("HIBIKI_VIRTUAL_AUDIO")) QSKIP("Requires a virtual output");
        Library lib(data);
        lib.table.assign(lib.db.query("SELECT * FROM music ORDER BY number"));
        {
            Player p(lib);
            QSignalSpy notices(&p,&Player::notice);
            connect(&p,&Player::notice,&p,[](QString error){qWarning()<<"Player:"<<error;});
            p.setVolume(0.15f);
            p.play(0);
            QTRY_VERIFY_WITH_TIMEOUT(p.path()["rate"].toInt()>0,3000);
            QVERIFY(!p.path()["exact"].toBool());
            QTRY_VERIFY_WITH_TIMEOUT(p.position()>0,3000);
            p.toggle();
            QVERIFY(!p.playing());
            p.seek(140);
            p.toggle();
            QTRY_VERIFY_WITH_TIMEOUT(p.index()==1 || !p.playing(),3000);
            QCOMPARE(p.index(),1);
            QTRY_VERIFY_WITH_TIMEOUT(!p.playing(),3000);
            QCOMPARE(notices.size(),0);
            p.select(1);
            p.toggle();
            p.seek(200);
        }
        Player restored(lib);
        QCOMPARE(restored.queue.count(),2);
        QCOMPARE(restored.index(),1);
        QCOMPARE(restored.position(),200);
        QVERIFY(!restored.playing());
    }
    void largeLibrary(){
        QString dir=temp.filePath("large");
        Db db(dir);db.init();
        db.query("WITH RECURSIVE seq(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM seq WHERE i<50000) "
                 "INSERT INTO tracks (path,title,album,artist,albumKey) SELECT 'path'||i,'Canção '||i,'LP '||(i/10),'Artista',i/10 FROM seq");
        QCOMPARE(db.value("SELECT count(*) FROM search WHERE search MATCH 'cancao'").toInt(),50000);
        Library lib(dir);
        QSignalSpy ready(&lib,&Library::loaded);
        QElapsedTimer t;t.start();
        lib.browse("songs","","cancao","","");
        QTRY_VERIFY_WITH_TIMEOUT(ready.size()>0,12000);
        QCOMPARE(lib.table.count(),50000);
        qInfo()<<"Busca assíncrona 50k (ms)"<<t.elapsed();
    }
    void preview(){
        if(!qEnvironmentVariableIsSet("HIBIKI_FIXTURE")) return;
        QString dir=qEnvironmentVariable("HIBIKI_FIXTURE");
        Db db(dir);db.init();
        QString albums[]={"Horizonte","Amanhecer","Ritmo Azul","Ondas","Lado B","Piano de Rua"};
        QString artists[]={"Água","Jardim","Quinteto","Faixa Sul","Sons","Rio"};
        for(int i=0;i<6;i++) {
            auto folder=dir+"/fixtures/"+QString::number(i);
            QDir().mkpath(folder);
            QImage img(360,360,QImage::Format_RGB32);img.fill(QColor::fromHsl((i*58+10)%360,142,130));
            QPainter p(&img);
            p.setPen(QPen(QColor("#f8e7b9"),6));
            for(int j=0;j<18;j++) p.drawEllipse(QPoint(60*i,90+6*j),40+j*9,40+j*9);
            p.end();
            img.save(folder+"/cover.jpg");
            for(int n=1;n<=3;n++) {
                auto path=folder+"/"+QString::number(n)+".flac";
                if(!QFileInfo::exists(path))fixture(path,albums[i],artists[i],QString("Movimento %1").arg(n),n);
            }
            indexFiles(dir,{folder},{});
        }
    }
};
QTEST_GUILESS_MAIN(Checks)
#include "checks.moc"
