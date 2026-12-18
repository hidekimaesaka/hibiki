#pragma once
#include "database.h"
extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libswresample/swresample.h>
}
struct Format {
    int rate=0, channels=0, bits=0;
    bool operator==(const Format &) const = default;
    int frameSize() const {return channels*(bits<=16?2:4);}
};
struct Decoder {
    AVFormatContext *ctx=nullptr;
    AVCodecContext *codec=nullptr;
    AVPacket *pkt=av_packet_alloc();
    AVFrame *frame=av_frame_alloc();
    SwrContext *swr=nullptr;
    int stream=-1;
    bool eof=false;
    qint64 skipUntil=-1;
    Format source,target;
    bool lossless=false;
    bool copyPcm=false;
    ~Decoder();
    void open(const QString &path, bool scan=false);
    void configure(Format output, int ms);
    QByteArray next();
    AVStream *audio() const {return ctx->streams[stream];}
};
