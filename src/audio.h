#pragma once
#include "library.h"
#include "output.h"

class Engine : public QObject {
    Q_OBJECT
    QTimer *clock;
    std::shared_ptr<Decoder> decoder;
    QFuture<std::shared_ptr<Decoder>> upcoming;
    std::unique_ptr<Output> out;
    QByteArray block;
    QString device, next;
    int serial=0,base=0;
    float volume=.7;
    qint64 frames=0;
    bool draining=false;
    bool processing=false;
    QQueue<std::function<void()>> commands;
    QElapsedTimer updates;
    void begin(std::shared_ptr<Decoder> d,int start);
    void pump();
    void fail(QString why);
public:
    Engine();
    void dispatch(std::function<void()> command);
    void start(int token,QString path,int start,QString output,float vol);
    void prepare(QString path);
    void level(float v);
signals:
    void info(int token,QVariantMap path);
    void progress(int token,int ms);
    void advanced(int token);
    void finished(int token,QString error);
};
class Player : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap current READ current NOTIFY changed)
    Q_PROPERTY(int index READ index NOTIFY changed)
    Q_PROPERTY(bool playing READ playing NOTIFY changed)
    Q_PROPERTY(bool shuffle READ shuffle NOTIFY changed)
    Q_PROPERTY(int repeat READ repeat NOTIFY changed)
    Q_PROPERTY(int position READ position NOTIFY tick)
    Q_PROPERTY(float volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(QString output READ output NOTIFY changed)
    Q_PROPERTY(QVariantList outputs READ outputs NOTIFY outputsChanged)
    Q_PROPERTY(QVariantMap signalPath READ path NOTIFY pathChanged)
    Table &library;
    Db &db;
    QThread thread;
    Engine *engine;
    QSettings prefs;
    int token=0,cursor=-1,ms=0,loop=0,prepared=-1;
    bool active=false,random=false;
    float gain;
    QString device;
    Row signalPath;
    QVariantList sinks;
    QMediaDevices monitor;
    void launch(bool play,bool record=true);
    void prepare();
    void storeQueue();
    void record();
public:
    Table queue;
    Player(Library &lib);
    ~Player();
    Row current() const {return queue.at(cursor);}
    int index()const{return cursor;}
    bool playing()const{return active;}
    bool shuffle()const{return random;}
    int repeat()const{return loop;}
    int position()const{return ms;}
    float volume()const{return gain;}
    QString output()const{return device;}
    QVariantList outputs()const{return sinks;}
    Row path()const{return signalPath;}
    Q_INVOKABLE void setVolume(float v);
    Q_INVOKABLE void setOutput(QString id);
    Q_INVOKABLE void play(int row);
    Q_INVOKABLE void select(int index);
    Q_INVOKABLE void toggle();
    Q_INVOKABLE void seek(int pos);
    Q_INVOKABLE void step(int delta);
    Q_INVOKABLE void cycle(bool shuffle);
    Q_INVOKABLE void append(int row);
    Q_INVOKABLE void remove(int row);
    Q_INVOKABLE void move(int from,int to);
    Q_INVOKABLE void rescanDevices();
    void synchronize();
signals:
    void changed();
    void tick();
    void volumeChanged();
    void pathChanged();
    void outputsChanged();
    void notice(QString message);
};
