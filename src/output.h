#pragma once
#include "decoder.h"
#include <QAudioSink>
#include <QMediaDevices>

QVariantList devices();
class Output {
    struct Native;
    std::unique_ptr<Native> direct;
    std::unique_ptr<QAudioSink> shared;
    QIODevice *io=nullptr;
    bool floating=false;
    QByteArray conversion;
public:
    Format format;
    QString name,backend;
    bool exact=false;
    Output(const QString &id, const Decoder &d, float volume);
    ~Output();
    void setVolume(float value) { if(shared) shared->setVolume(value); }
    int write(QByteArrayView data);
    int pending();
};
