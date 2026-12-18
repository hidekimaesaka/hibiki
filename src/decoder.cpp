#include "decoder.h"
static void check(int code) {
    if (code>=0) return;
    char err[AV_ERROR_MAX_STRING_SIZE];
    av_strerror(code,err,sizeof err);
    throw std::runtime_error(err);
}
Decoder::~Decoder() {
    av_packet_free(&pkt);
    av_frame_free(&frame);
    swr_free(&swr);
    avcodec_free_context(&codec);
    avformat_close_input(&ctx);
}
void Decoder::open(const QString &path, bool scan) {
    if(!QFileInfo(path).isFile()) throw std::runtime_error("Arquivo não encontrado");
    AVDictionary *options=nullptr;
    av_dict_set(&options,"protocol_whitelist","file",0);
    av_dict_set(&options,"format_whitelist","mp3,flac,wav,aiff,mov,mp4,m4a,3gp,3g2,mj2,ogg,aac",0);
    int rc=avformat_open_input(&ctx,path.toUtf8(),nullptr,&options);
    av_dict_free(&options);
    check(rc);
    check(avformat_find_stream_info(ctx,nullptr));
    const AVCodec *decoder=nullptr;
    stream=av_find_best_stream(ctx,AVMEDIA_TYPE_AUDIO,-1,-1,&decoder,0);
    check(stream);
    auto *p=audio()->codecpar;
    const auto *d=avcodec_descriptor_get(p->codec_id);
    lossless=d && (d->props & AV_CODEC_PROP_LOSSLESS);
    source={p->sample_rate,p->ch_layout.nb_channels,p->bits_per_raw_sample?p->bits_per_raw_sample:av_get_bits_per_sample(p->codec_id)};
    if(source.rate<=0 || source.rate>768000 || source.channels<1 || source.channels>32)
        throw std::runtime_error("Formato de áudio inválido");
    if(scan) return;
    codec=avcodec_alloc_context3(decoder);
    if(!codec) throw std::bad_alloc();
    check(avcodec_parameters_to_context(codec,p));
    codec->pkt_timebase=audio()->time_base;
    check(avcodec_open2(codec,decoder,nullptr));
}
void Decoder::configure(Format output, int ms) {
    target=output;
    copyPcm=target.rate==source.rate && target.channels==source.channels &&
         ((target.bits==16 && av_get_packed_sample_fmt(codec->sample_fmt)==AV_SAMPLE_FMT_S16) ||
          (target.bits==32 && av_get_packed_sample_fmt(codec->sample_fmt)==AV_SAMPLE_FMT_S32));
    AVChannelLayout layout{};
    av_channel_layout_default(&layout,output.channels);
    const auto fmt=output.bits==16?AV_SAMPLE_FMT_S16:AV_SAMPLE_FMT_S32;
    int rc=swr_alloc_set_opts2(&swr,&layout,fmt,output.rate,&codec->ch_layout,codec->sample_fmt,source.rate,0,nullptr);
    av_channel_layout_uninit(&layout);
    check(rc);
    check(swr_init(swr));
    if(ms>0) {
        auto *s=audio();
        auto start=s->start_time==AV_NOPTS_VALUE?0:s->start_time;
        skipUntil=start+av_rescale_q(ms,{1,1000},s->time_base);
        check(av_seek_frame(ctx,stream,skipUntil,AVSEEK_FLAG_BACKWARD));
        avcodec_flush_buffers(codec);
    }
}
QByteArray Decoder::next() {
    for(;;) {
        int rc=avcodec_receive_frame(codec,frame);
        if(rc==AVERROR(EAGAIN)) {
            if(eof) return {};
            do {
                av_packet_unref(pkt);
                rc=av_read_frame(ctx,pkt);
            } while(rc>=0 && pkt->stream_index!=stream);
            if(rc==AVERROR_EOF) eof=true;
            else check(rc);
            check(avcodec_send_packet(codec,eof?nullptr:pkt));
            continue;
        }
        bool flush=rc==AVERROR_EOF;
        if(!flush) check(rc);
        int input=flush?0:frame->nb_samples;
        int count=input;
        QByteArray data;
        if(copyPcm) {
            if(flush) return {};
            if(frame->format!=codec->sample_fmt || frame->ch_layout.nb_channels!=source.channels ||
               frame->sample_rate!=source.rate) throw std::runtime_error("Formato PCM mudou durante a faixa.");
            int size=target.bits/8;
            data.resize(count*target.frameSize());
            if(av_sample_fmt_is_planar(codec->sample_fmt)) {
                for(int i=0;i<count;++i) for(int ch=0;ch<source.channels;++ch)
                    memcpy(data.data()+size*(i*source.channels+ch),frame->extended_data[ch]+size*i,size);
            } else memcpy(data.data(),frame->extended_data[0],data.size());
        } else {
            int capacity=swr_get_out_samples(swr,input);
            check(capacity);
            data.resize(capacity*target.frameSize());
            auto *dest=reinterpret_cast<uint8_t*>(data.data());
            count=swr_convert(swr,&dest,capacity,flush?nullptr:const_cast<const uint8_t**>(frame->extended_data),input);
            check(count);
            data.resize(count*target.frameSize());
        }
        if(flush) return data;
        if(skipUntil>=0 && frame->best_effort_timestamp!=AV_NOPTS_VALUE) {
            qint64 drop=av_rescale_q(skipUntil-frame->best_effort_timestamp,audio()->time_base,{1,target.rate});
            if(drop>=count) continue;
            if(drop>0) data.remove(0,drop*target.frameSize());
            skipUntil=-1;
        }
        if(!data.isEmpty()) return data;
    }
}
