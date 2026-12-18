#include "output.h"
#ifdef Q_OS_WIN
#include <windows.h>
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <ks.h>
#include <ksmedia.h>
#include <initguid.h>
#include <functiondiscoverykeys_devpkey.h>
#else
#include <alsa/asoundlib.h>
#endif
static void require(bool ok,const char *error="Dispositivo indisponível. Selecione outra saída.") {
    if(!ok) throw std::runtime_error(error);
}
#ifdef Q_OS_WIN
namespace {
struct Com {
    HRESULT hr=CoInitializeEx(nullptr,COINIT_MULTITHREADED);
    ~Com(){if(SUCCEEDED(hr)) CoUninitialize();}
};
template<class T> struct Handle {
    T *ptr=nullptr;
    T *operator->() const {return ptr;}
    ~Handle(){if(ptr) ptr->Release();}
};
void check(HRESULT h) {require(SUCCEEDED(h),"WASAPI exclusivo indisponível. Verifique o formato e o uso do dispositivo.");}
}
struct Output::Native {
    Com com;
    Handle<IMMDeviceEnumerator> devices;
    Handle<IMMDevice> device;
    Handle<IAudioClient> client;
    Handle<IAudioRenderClient> renderer;
    UINT32 capacity=0;
    bool started=false;
    void open(QString id,Format f,int validBits) {
        check(CoCreateInstance(__uuidof(MMDeviceEnumerator),nullptr,CLSCTX_ALL,IID_PPV_ARGS(&devices.ptr)));
        check(devices->GetDevice(id.toStdWString().c_str(),&device.ptr));
        check(device->Activate(__uuidof(IAudioClient),CLSCTX_ALL,nullptr,reinterpret_cast<void**>(&client.ptr)));
        WAVEFORMATEXTENSIBLE fmt{};
        auto &w=fmt.Format;
        w.wFormatTag=WAVE_FORMAT_EXTENSIBLE;
        w.nChannels=f.channels;
        w.nSamplesPerSec=f.rate;
        w.wBitsPerSample=f.bits;
        w.nBlockAlign=f.frameSize();
        w.nAvgBytesPerSec=w.nSamplesPerSec*w.nBlockAlign;
        w.cbSize=sizeof(fmt)-sizeof(w);
        fmt.dwChannelMask=f.channels==2?3:4;
        fmt.SubFormat=KSDATAFORMAT_SUBTYPE_PCM;
        fmt.Samples.wValidBitsPerSample=f.bits;
        if(client->IsFormatSupported(AUDCLNT_SHAREMODE_EXCLUSIVE,&w,nullptr)!=S_OK && f.bits==32 && validBits==24)
            fmt.Samples.wValidBitsPerSample=24;
        check(client->IsFormatSupported(AUDCLNT_SHAREMODE_EXCLUSIVE,&w,nullptr));
        check(client->Initialize(AUDCLNT_SHAREMODE_EXCLUSIVE,0,1000000,0,&w,nullptr));
        check(client->GetBufferSize(&capacity));
        check(client->GetService(IID_PPV_ARGS(&renderer.ptr)));
    }
    int pending() {UINT32 n; check(client->GetCurrentPadding(&n)); return int(n);}
    int write(QByteArrayView b,int frame) {
        int n=qMin(int(capacity)-pending(),int(b.size())/frame);
        if(n<=0) return 0;
        BYTE *dest;
        check(renderer->GetBuffer(n,&dest));
        memcpy(dest,b.data(),n*frame);
        check(renderer->ReleaseBuffer(n,0));
        if(!started){check(client->Start());started=true;}
        return n*frame;
    }
    ~Native(){if(started) client->Stop();}
};
static void addDirect(QVariantList &result) {
    Com com;
    Handle<IMMDeviceEnumerator> e;
    Handle<IMMDeviceCollection> collection;
    if(FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator),nullptr,CLSCTX_ALL,IID_PPV_ARGS(&e.ptr))) ||
       FAILED(e->EnumAudioEndpoints(eRender,DEVICE_STATE_ACTIVE,&collection.ptr))) return;
    UINT count=0;
    collection->GetCount(&count);
    for(UINT i=0;i<count;++i) {
        Handle<IMMDevice> device;
        LPWSTR key=nullptr;
        if(FAILED(collection->Item(i,&device.ptr)) || FAILED(device->GetId(&key))) continue;
        auto id=QString::fromWCharArray(key);
        CoTaskMemFree(key);
        Handle<IPropertyStore> props;
        PROPVARIANT v{};
        QString name=id;
        if(SUCCEEDED(device->OpenPropertyStore(STGM_READ,&props.ptr)) &&
           SUCCEEDED(props->GetValue(PKEY_Device_FriendlyName,&v)) && v.vt==VT_LPWSTR)
            name=QString::fromWCharArray(v.pwszVal);
        PropVariantClear(&v);
        result<<Row{{"id","raw:"+id},{"name","WASAPI exclusivo · "+name}};
    }
}
#else
struct Output::Native {
    snd_pcm_t *dev=nullptr;
    ~Native(){if(dev){snd_pcm_drop(dev);snd_pcm_close(dev);}}
    void open(QString id,Format f,int) {
        require(snd_pcm_open(&dev,id.toUtf8(),SND_PCM_STREAM_PLAYBACK,SND_PCM_NONBLOCK)>=0,
                "ALSA ocupado ou indisponível. Feche outros apps ou escolha a saída compartilhada.");
        auto fmt=f.bits==16?SND_PCM_FORMAT_S16_LE:SND_PCM_FORMAT_S32_LE;
        require(snd_pcm_set_params(dev,fmt,SND_PCM_ACCESS_RW_INTERLEAVED,f.channels,f.rate,0,150000)>=0,
                "Formato incompatível com esta saída ALSA.");
        snd_pcm_hw_params_t *params;
        snd_pcm_hw_params_alloca(&params);
        unsigned int actual=0;
        require(snd_pcm_hw_params_current(dev,params)==0 &&
                snd_pcm_hw_params_get_rate(params,&actual,nullptr)==0 && actual==unsigned(f.rate));
    }
    int pending(){
        snd_pcm_sframes_t delay=0;
        if(snd_pcm_state(dev)==SND_PCM_STATE_PREPARED) snd_pcm_start(dev);
        return snd_pcm_delay(dev,&delay)<0?0:qMax(0,int(delay));
    }
    int write(QByteArrayView b,int frame) {
        auto n=snd_pcm_writei(dev,b.data(),b.size()/frame);
        if(n==-EAGAIN) return 0;
        if(n<0) {require(snd_pcm_recover(dev,n,1)>=0); return 0;}
        return n*frame;
    }
};
static void addDirect(QVariantList &result) {
    void **hints=nullptr;
    if(snd_device_name_hint(-1,"pcm",&hints)<0) return;
    for(auto **p=hints;*p;++p) {
        char *name=snd_device_name_get_hint(*p,"NAME"),*io=snd_device_name_get_hint(*p,"IOID");
        auto key=QString::fromUtf8(name);
        if(key.startsWith("hw:") && QString::fromUtf8(io)!="Input")
            result<<Row{{"id","raw:"+key},{"name","ALSA · "+key}};
        free(name); free(io);
    }
    snd_device_name_free_hint(hints);
}
#endif
QVariantList devices() {
    QVariantList list;
    list<<Row{{"id",""},{"name","Padrão do sistema"}};
    for(auto dev:QMediaDevices::audioOutputs())
        list<<Row{{"id",QString::fromLatin1(dev.id().toBase64())},{"name",dev.description()}};
    addDirect(list);
    return list;
}
Output::~Output() { if(shared) shared->reset(); }
Output::Output(const QString &id,const Decoder &d,float volume) {
    if(id.startsWith("raw:")) {
        require(d.source.channels<=2,"A saída direta requer uma faixa mono ou estéreo.");
        format={d.source.rate,d.source.channels,d.source.bits==16?16:32};
        direct=std::make_unique<Native>();
        direct->open(id.mid(4),format,d.source.bits);
        name=id.mid(4);
#ifdef Q_OS_WIN
        backend="WASAPI exclusivo";
#else
        backend="ALSA direto";
#endif
        exact=d.lossless && (d.source.bits==16 || d.source.bits==24) &&
            (d.codec->sample_fmt==AV_SAMPLE_FMT_S16 || d.codec->sample_fmt==AV_SAMPLE_FMT_S16P ||
             d.codec->sample_fmt==AV_SAMPLE_FMT_S32 || d.codec->sample_fmt==AV_SAMPLE_FMT_S32P);
        return;
    }
    auto device=QMediaDevices::defaultAudioOutput();
    if(!id.isEmpty()) {
        device=QAudioDevice();
        for(auto dev:QMediaDevices::audioOutputs()) if(dev.id().toBase64()==id.toLatin1()) device=dev;
    }
    require(!device.isNull(),"Nenhuma saída de áudio disponível.");
    name=device.description(); backend="Compartilhada";
    auto fmt=device.preferredFormat();
    fmt.setChannelCount(qMin(2,fmt.channelCount()));
    if(!device.isFormatSupported(fmt)) fmt=device.preferredFormat();
    floating=fmt.sampleFormat()==QAudioFormat::Float;
    require(floating || fmt.sampleFormat()==QAudioFormat::Int16 || fmt.sampleFormat()==QAudioFormat::Int32);
    format={fmt.sampleRate(),fmt.channelCount(),fmt.bytesPerSample()*8};
    shared=std::make_unique<QAudioSink>(device,fmt);
    shared->setBufferSize(fmt.bytesForDuration(250000));
    setVolume(volume);
    io=shared->start();
    require(io);
}
int Output::write(QByteArrayView data) {
    int frame=format.frameSize();
    if(direct) return direct->write(data,frame);
    require(shared->state()!=QAudio::StoppedState);
    int n=int(qMin<qsizetype>(shared->bytesFree(),data.size()))/frame*frame;
    if(n<=0) return 0;
    if(floating) {
        conversion.resize(n);
        for(int i=0;i<n;i+=4) {
            int32_t s;
            memcpy(&s,data.data()+i,4);
            float v=float(s/2147483648.);
            memcpy(conversion.data()+i,&v,4);
        }
        data=conversion;
    }
    int wrote=int(io->write(data.data(),n));
    require(wrote>=0);
    return wrote;
}
int Output::pending() {
    if(direct) return direct->pending();
    if(shared->state()==QAudio::IdleState || shared->state()==QAudio::StoppedState) return 0;
    return (shared->bufferSize()-shared->bytesFree())/format.frameSize();
}
