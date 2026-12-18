#include "audio.h"
#include <QtConcurrent>
Engine::Engine():clock(new QTimer(this)) {
    clock->setTimerType(Qt::PreciseTimer);
    connect(clock,&QTimer::timeout,this,[this] {
        if(!processing) dispatch([this] {pump();});
    });
}
// An audio backend may run a nested event loop while releasing a device.
// Process commands in order, even when pause, seek and play arrive together.
void Engine::dispatch(std::function<void()> command) {
    commands.enqueue(std::move(command));
    if(processing) return;
    QScopedValueRollback<bool> guard(processing,true);
    while(!commands.empty()) {
        try {commands.dequeue()();}
        catch(const std::exception &e) {fail(QString::fromUtf8(e.what()));}
        catch(...) {fail("Não foi possível decodificar a próxima faixa.");}
    }
}
void Engine::fail(QString why) {
    clock->stop();
    out.reset();
    decoder.reset();
    prepare({});
    emit finished(serial,why);
}
void Engine::start(int token,QString path,int position,QString output,float vol) {
    clock->stop();
    out.reset();
    decoder.reset();
    prepare({});
    serial=token;
    if(path.isEmpty()) return;
    device=output;
    volume=vol;
    try {
        auto d=std::make_shared<Decoder>();
        d->open(path);
        begin(d,position);
        clock->start(4);
    } catch(const std::exception &e) {fail(QString::fromUtf8(e.what()));}
}
void Engine::prepare(QString path) {
    if(path==next) return;
    next=path;
    upcoming={};
    if(!path.isEmpty()) upcoming=QtConcurrent::run([path] {
        auto d=std::make_shared<Decoder>();
        d->open(path);
        return d;
    });
}
void Engine::level(float v) {
    volume=v;
    if(out) out->setVolume(volume);
}
void Engine::begin(std::shared_ptr<Decoder> d,int start) {
    decoder=std::move(d);
    if(!out) out=std::make_unique<Output>(device,*decoder,volume);
    decoder->configure(out->format,start);
    block.clear();
    frames=0;
    base=start;
    draining=false;
    updates.start();
    auto f=out->format;
    emit info(serial,{{"name",out->name},{"backend",out->backend},{"rate",f.rate},{"bits",f.bits},
                      {"channels",f.channels},{"exact",out->exact && decoder->lossless && decoder->copyPcm},
                      {"resampled",f.rate!=decoder->source.rate}});
}
void Engine::pump() {
    // A timeout can already be queued while the output is closing.
    if(!clock->isActive() || !decoder || !out) return;
    for(int i=0;i<48;++i) {
        if(!draining && block.isEmpty()) {
            block=decoder->next();
            draining=block.isEmpty();
        }
        if(draining) {
            if(next.isEmpty()) {
                if(out->pending()<=0) fail({});
                return;
            }
            if(!upcoming.isFinished()) return;
            auto d=upcoming.result();
            if(device.startsWith("raw:") &&
               (!(decoder->source==d->source) || decoder->codec->sample_fmt!=d->codec->sample_fmt ||
                decoder->lossless!=d->lossless)) {
                if(out->pending()>0) return;
                out.reset();
            }
            prepare({});
            emit advanced(serial);
            begin(d,0);
            continue;
        }
        int n=out->write(block);
        if(!n) break;
        frames+=n/out->format.frameSize();
        block.remove(0,n);
    }
    if(updates.elapsed()>=120) {
        int buffered=device.startsWith("raw:")?0:out->pending();
        emit progress(serial,base+int(qMax<qint64>(0,frames-buffered)*1000/out->format.rate));
        updates.restart();
    }
}
Player::Player(Library &lib):library(lib.table),db(lib.db),engine(new Engine) {
    gain=prefs.value("volume",.7).toFloat();
    device=prefs.value("device").toString();
    loop=prefs.value("loop").toInt();
    random=prefs.value("shuffle").toBool();
    queue.assign(db.query("SELECT m.* FROM queue q JOIN music m ON m.id=q.track ORDER BY q.pos"));
    cursor=qMin(queue.count()-1,prefs.value("index",0).toInt());
    ms=prefs.value("position",0).toInt();
    engine->moveToThread(&thread);
    connect(&thread,&QThread::finished,engine,&QObject::deleteLater);
    connect(engine,&Engine::info,this,[this](int t,Row r){if(t==token){signalPath=r;emit pathChanged();}});
    connect(engine,&Engine::progress,this,[this](int t,int pos){
        if(t!=token) return;
        ms=pos;
        emit tick();
    });
    connect(engine,&Engine::advanced,this,[this](int t){
        if(t!=token) return;
        cursor=prepared; ms=0;
        record(); prepare();
        emit changed(); emit tick();
    });
    connect(engine,&Engine::finished,this,[this](int t,QString why){
        if(t!=token) return;
        active=false; ms=0;
        if(!why.isEmpty()) emit notice(why);
        else cursor=queue.count()?0:-1;
        signalPath.clear();
        emit pathChanged(); emit changed(); emit tick();
    });
    connect(&monitor,&QMediaDevices::audioOutputsChanged,this,&Player::rescanDevices);
    connect(&lib,&Library::changed,this,&Player::synchronize);
    thread.start();
    rescanDevices();
}
Player::~Player() {
    QMetaObject::invokeMethod(engine,[e=engine]{e->dispatch([e]{e->start(-1,{},{},{},0);});},Qt::BlockingQueuedConnection);
    thread.quit(); thread.wait();
    prefs.setValue("index",cursor);
    prefs.setValue("position",ms);
    prefs.setValue("volume",gain);
    prefs.setValue("device",device);
    prefs.setValue("loop",loop);
    prefs.setValue("shuffle",random);
}
void Player::rescanDevices() {
    sinks=devices();
    emit outputsChanged();
    if(!device.isEmpty() && std::none_of(sinks.begin(),sinks.end(),[this](auto v){return v.toMap()["id"]==device;})) {
        if(active) launch(false);
        emit notice("Saída desconectada. Escolha um dispositivo.");
    }
}
void Player::setOutput(QString id) {
    if(device==id) return;
    device=id;
    launch(false);
}
void Player::setVolume(float v) {
    if(device.startsWith("raw:")) return;
    gain=std::clamp(v,0.f,1.f);
    QMetaObject::invokeMethod(engine,[e=engine,v=gain]{e->dispatch([e,v]{e->level(v);});});
    emit volumeChanged();
}
void Player::synchronize() {
    if(queue.rows.empty()) return;
    queue.assign(db.query("SELECT m.* FROM queue q JOIN music m ON m.id=q.track ORDER BY q.pos"));
    if(active) prepare();
    emit changed();
}
void Player::storeQueue() {
    db.query("BEGIN IMMEDIATE");
    db.query("DELETE FROM queue");
    int i=0;
    for(auto &r:std::as_const(queue.rows)) db.query("INSERT INTO queue VALUES(?,?)",{i++,r["id"]});
    db.query("COMMIT");
}
void Player::record() {
    if(cursor>=0) db.query("INSERT INTO history(track) VALUES(?)",{current()["id"]});
}
void Player::prepare() {
    prepared=-1;
    int n=queue.count();
    if(loop==2) prepared=cursor;
    else if(random && n>1) prepared=(cursor+1+QRandomGenerator::global()->bounded(n-1))%n;
    else for(int i=1;i<=n;++i) {
        if(loop==0 && cursor+i>=n) break;
        int k=(cursor+i)%n;
        if(queue.rows.at(k).value("available").toBool()) {prepared=k;break;}
    }
    auto path=queue.at(prepared)["path"].toString();
    QMetaObject::invokeMethod(engine,[e=engine,path]{e->dispatch([e,path]{e->prepare(path);});});
}
void Player::launch(bool play,bool addHistory) {
    active=play && cursor>=0 && cursor<queue.count();
    auto path=active?current()["path"].toString():QString();
    ++token;
    QMetaObject::invokeMethod(engine,[e=engine,t=token,path,pos=ms,out=device,vol=gain]{
        e->dispatch([=]{e->start(t,path,pos,out,vol);});
    });
    signalPath.clear();
    if(active) {if(addHistory) record(); prepare();}
    emit changed(); emit tick(); emit pathChanged();
}
void Player::select(int i) {
    if(i<0 || i>=queue.count()) return;
    cursor=i; ms=0; launch(true);
}
void Player::play(int row) {
    if(row<0 || row>=library.count() || !library.at(row).contains("path")) return;
    queue.assign(library.rows);
    storeQueue();
    select(row);
}
void Player::toggle(){
    if(cursor<0) play(0);
    else launch(!active,ms==0);
}
void Player::seek(int pos) {
    ms=qBound(0,pos,qMax(0,current()["duration"].toInt()-1));
    if(active) launch(true,false);
    else emit tick();
}
void Player::step(int delta) {
    if(!queue.count()) return;
    if(delta<0 && ms>3000){seek(0);return;}
    if(random && delta>0 && prepared>=0 && prepared<queue.count()) select(prepared);
    else select((cursor+delta+queue.count())%queue.count());
}
void Player::cycle(bool sh) {
    if(sh) random=!random;
    else loop=(loop+1)%3;
    if(active) prepare();
    emit changed();
}
void Player::append(int row) {
    auto items=queue.rows;
    if(row<0) items.append(library.rows);
    else items.append(library.at(row));
    queue.assign(items);
    storeQueue();
    if(cursor<0 && queue.count()) cursor=0;
    if(active) prepare();
    emit changed();emit notice("Adicionado à fila.");
}
void Player::remove(int row) {
    if(row<0 || row>=queue.count()) return;
    bool same=cursor==row;
    auto items=queue.rows;
    items.removeAt(row);
    queue.assign(items);
    storeQueue();
    if(cursor>row || cursor>=queue.count()) --cursor;
    if(same){ms=0;launch(active);}
    else {if(active) prepare();emit changed();}
}
void Player::move(int from,int to) {
    if(from==to || from<0 || to<0 || from>=queue.count() || to>=queue.count()) return;
    auto items=queue.rows;
    items.move(from,to);
    if(cursor==from) cursor=to;
    else if(from<cursor && to>=cursor) --cursor;
    else if(from>cursor && to<=cursor) ++cursor;
    queue.assign(items);
    storeQueue();
    if(active) prepare();
    emit changed();
}
