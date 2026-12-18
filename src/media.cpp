#include "audio.h"
#include <QQuickWindow>
#ifdef Q_OS_WIN
#include <windows.h>
class MediaKeys final : public QAbstractNativeEventFilter {
public:
    Player *p;
    bool nativeEventFilter(const QByteArray &,void *message,qintptr *result) override {
        auto *msg=static_cast<MSG*>(message);
        if(msg->message!=WM_APPCOMMAND) return false;
        switch(GET_APPCOMMAND_LPARAM(msg->lParam)) {
        case APPCOMMAND_MEDIA_PLAY_PAUSE:p->toggle();break;
        case APPCOMMAND_MEDIA_NEXTTRACK:p->step(1);break;
        case APPCOMMAND_MEDIA_PREVIOUSTRACK:p->step(-1);break;
        default:return false;
        }
        *result=TRUE;
        return true;
    }
};
void mediaKeys(Player &p,QQuickWindow*) {
    static MediaKeys media;
    media.p=&p;
    qApp->installNativeEventFilter(&media);
}
#else
#include <QtDBus>
class Root : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface","org.mpris.MediaPlayer2")
    Q_PROPERTY(QString Identity READ identity)
    Q_PROPERTY(bool CanRaise READ yes)
    Q_PROPERTY(bool CanQuit READ yes)
    QQuickWindow *win;
public:
    Root(Player *p,QQuickWindow *w):QDBusAbstractAdaptor(p),win(w){}
    QString identity() const {return "Hibiki";}
    bool yes() const {return true;}
public slots:
    void Raise(){win->show();win->raise();win->requestActivate();}
    void Quit(){QCoreApplication::quit();}
};
class Remote : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface","org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus READ status)
    Q_PROPERTY(QVariantMap Metadata READ metadata)
    Q_PROPERTY(bool CanControl READ yes)
    Q_PROPERTY(bool CanPlay READ yes)
    Q_PROPERTY(bool CanPause READ yes)
    Q_PROPERTY(bool CanGoNext READ yes)
    Q_PROPERTY(bool CanGoPrevious READ yes)
    Q_PROPERTY(bool CanSeek READ yes)
    Q_PROPERTY(qlonglong Position READ position)
    Player *p;
public:
    Remote(Player *player):QDBusAbstractAdaptor(player),p(player) {
        connect(p,&Player::changed,this,[this]{
            auto msg=QDBusMessage::createSignal("/org/mpris/MediaPlayer2","org.freedesktop.DBus.Properties","PropertiesChanged");
            msg<<QString("org.mpris.MediaPlayer2.Player")<<Row{{"PlaybackStatus",status()},{"Metadata",metadata()}}<<QStringList{};
            QDBusConnection::sessionBus().send(msg);
        });
    }
    QString status()const{return p->playing()?"Playing":p->index()<0?"Stopped":"Paused";}
    bool yes()const{return true;}
    qlonglong position()const{return qlonglong(p->position())*1000;}
    Row metadata()const{
        auto r=p->current();
        if(r.isEmpty()) return {};
        return {{"xesam:title",r["title"]},{"xesam:artist",QStringList{r["artist"].toString()}},
                {"xesam:album",r["album"]},{"mpris:artUrl",r["cover"]},
                {"mpris:trackid",QVariant::fromValue(QDBusObjectPath("/track/"+r["id"].toString()))},
                {"mpris:length",r["duration"].toLongLong()*1000}};
    }
public slots:
    void PlayPause(){p->toggle();}
    void Play(){if(!p->playing()) PlayPause();}
    void Pause(){if(p->playing()) PlayPause();}
    void Stop(){Pause();p->seek(0);}
    void Next(){p->step(1);}
    void Previous(){p->step(-1);}
    void Seek(qlonglong delta){p->seek(p->position()+delta/1000);}
    void SetPosition(QDBusObjectPath id,qlonglong pos){if(id.path()=="/track/"+p->current()["id"].toString())p->seek(pos/1000);}
};
void mediaKeys(Player &p,QQuickWindow *win){
    new Root(&p,win);
    new Remote(&p);
    auto bus=QDBusConnection::sessionBus();
    if(bus.registerService("org.mpris.MediaPlayer2.hibiki"))
        bus.registerObject("/org/mpris/MediaPlayer2",&p,QDBusConnection::ExportAdaptors);
}
#include "media.moc"
#endif
