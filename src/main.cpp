#include "audio.h"
#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QMessageBox>
#include <QFontDatabase>
extern "C" {
#include <libavutil/log.h>
}
void mediaKeys(Player &player,QQuickWindow *window);
int main(int argc,char **argv) {
    QApplication app(argc,argv);
    app.setOrganizationName("Sonora");
    app.setApplicationName("Sonora");
    const QString previousData=QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    QSettings previousSettings;
    app.setOrganizationName("Hibiki");
    app.setApplicationName("Hibiki");
    app.setWindowIcon(QIcon(":/ui/logo.svg"));
    app.setDesktopFileName("hibiki");
    QFontDatabase::addApplicationFont(":/ui/fonts/Roboto-Regular.ttf");
    QFontDatabase::addApplicationFont(":/ui/fonts/Roboto-Medium.ttf");
    QFontDatabase::addApplicationFont(":/ui/fonts/Roboto-Bold.ttf");
    QFont interfaceFont=app.font();
    interfaceFont.setFamily("Roboto");
    app.setFont(interfaceFont);
#if defined(HIBIKI_PREVIEW) && defined(Q_OS_WIN)
    QFontDatabase::addApplicationFont("Z:/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf");
    QFontDatabase::addApplicationFont("Z:/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf");
#endif
    av_log_set_level(AV_LOG_ERROR);
    QQuickStyle::setStyle("Fusion");
    try {
        QString data=QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
        // Keep the existing catalog and its absolute artwork paths usable after the rename.
        if(!QFile::exists(data+"/hibiki.db") && QFile::exists(previousData+"/sonora.db")) {
            data=previousData;
            QSettings settings;
            for(const auto &key:previousSettings.allKeys())
                if(!settings.contains(key)) settings.setValue(key,previousSettings.value(key));
        }
        Library library(data);
        Player player(library);
        QQmlApplicationEngine engine;
        auto *c=engine.rootContext();
        c->setContextProperty("lib",&library);
        c->setContextProperty("tracks",&library.table);
        c->setContextProperty("player",&player);
        c->setContextProperty("playQueue",&player.queue);
        const QString music=QStandardPaths::writableLocation(QStandardPaths::MusicLocation);
        c->setContextProperty("musicFolder",QUrl::fromLocalFile(QDir(music).exists()?music:QDir::homePath()));
        engine.load(QUrl("qrc:/ui/Main.qml"));
        if(engine.rootObjects().isEmpty()) return 1;
        auto *window=qobject_cast<QQuickWindow*>(engine.rootObjects().first());
        mediaKeys(player,window);
        #ifdef HIBIKI_PREVIEW
        if(qEnvironmentVariableIsSet("HIBIKI_DIALOG"))
            QTimer::singleShot(850,window,[window]{
                if(qEnvironmentVariable("HIBIKI_DIALOG")=="settings") QMetaObject::invokeMethod(window,"settings");
                else QMetaObject::invokeMethod(window,"editList",Q_ARG(QVariant,QVariantMap{}));
            });
        if(qEnvironmentVariableIsSet("HIBIKI_PAGE"))
            QTimer::singleShot(550,window,[window]{
                QMetaObject::invokeMethod(window,"go",Q_ARG(QVariant,qEnvironmentVariable("HIBIKI_PAGE")),Q_ARG(QVariant,QString()),Q_ARG(QVariant,QString()),Q_ARG(QVariant,false));
            });
        if(qEnvironmentVariableIsSet("HIBIKI_SCREEN"))
            QTimer::singleShot(1800,window,[window] {
                window->grabWindow().save(qEnvironmentVariable("HIBIKI_SCREEN"));
                QCoreApplication::quit();
            });
        #endif
        return app.exec();
    } catch(const std::exception &e) {
        QMessageBox::critical(nullptr,"Hibiki",QString::fromUtf8(e.what()));
        return 1;
    }
}
