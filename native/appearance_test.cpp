#include "appearance.h"
#include <QTemporaryDir>
#include <QElapsedTimer>
#include <QThread>
#include <QDebug>
#include <functional>
#include <cstdio>

class MockCore : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface","org.arcane.Core")
public:
    QString accent="#649fe8";
public slots:
    QMap<QString,QString> GetPalette()const {
        return {{"accent",accent},{"surface_primary","#121820"},{"surface_secondary","#1b2530"},{"text_primary","#f4f4f4"},{"text_secondary","#bec8d2"}};
    }
signals:
    void AccentChanged(const QString &accent);
};

static bool waitFor(const std::function<bool()> &condition){
    QElapsedTimer timer;timer.start();
    while(!condition()&&timer.elapsed()<6000){QCoreApplication::processEvents();QThread::msleep(10);}
    return condition();
}

static bool samePalette(const QVariantMap &actual,const QVariantMap &expected){
    if(actual.keys()!=expected.keys()){
        qWarning()<<"Palette role names differ"<<actual.keys()<<expected.keys();
        return false;
    }
    for(auto it=expected.cbegin();it!=expected.cend();++it){
        const auto a=actual.value(it.key()).value<QColor>();
        const auto b=it.value().value<QColor>();
        if(!a.isValid()||!b.isValid()||a!=b){
            qWarning()<<"Palette mismatch"<<it.key()<<a<<b;
            return false;
        }
    }
    return true;
}
static int failed(int code,const char *description){
    std::fprintf(stderr,"Appearance test failed at check %d: %s\n",code,description);
    std::fflush(stderr);
    return code;
}

int main(int argc,char **argv){
    QTemporaryDir temp;
    if(!temp.isValid())return failed(1,"temporary config directory");
    qputenv("XDG_CONFIG_HOME",temp.path().toUtf8());
    QGuiApplication app(argc,argv);
    Appearance first;
    if(!first.configure("custom","#68c99a"))return failed(2,"initial custom configuration");
    Appearance restored;
    if(restored.mode()!="custom"||restored.customAccent()!="#68c99a"||
       restored.colors().value("accent").value<QColor>()!=QColor("#68c99a"))return failed(3,"custom settings restored");
    auto bus=QDBusConnection::sessionBus();
    if(!bus.isConnected())return failed(4,"D-Bus available");
    MockCore mock;
    if(!bus.registerObject("/org/arcane/Core",&mock,QDBusConnection::ExportAllSlots|QDBusConnection::ExportAllSignals)
       ||!bus.registerService("org.arcane.Core"))return failed(5,"mock Core registration");
    if(!restored.configure("core","#68c99a")||!waitFor([&]{return restored.coreStatus()=="connected";}))return failed(6,"Core connection");
    if(restored.colors().value("accent").value<QColor>()!=QColor("#649fe8"))return failed(7,"Core accent");
    mock.accent="#e6a36b";emit mock.AccentChanged(mock.accent);
    if(!waitFor([&]{return restored.colors().value("accent").value<QColor>()==QColor("#e6a36b");}))return failed(8,"Core accent update");
    bus.unregisterService("org.arcane.Core");
    if(!waitFor([&]{return restored.coreStatus()=="unavailable";}))return failed(9,"Core fallback");
    if(restored.colors().value("accent").value<QColor>()!=QColor("#68c99a"))return failed(10,"fallback accent");
    if(!restored.configure("system","#68c99a"))return failed(11,"system mode");
    const auto dim=restored.previewStyle("custom","#b486e6",0,0);
    const auto rich=restored.previewStyle("custom","#b486e6",75,85);
    if(dim.isEmpty()||rich.isEmpty()||dim.value("background").value<QColor>()==rich.value("background").value<QColor>()||
       rich.value("header").value<QColor>()==rich.value("background").value<QColor>()||rich.value("raised").value<QColor>()==rich.value("panel").value<QColor>()||
       rich.value("selectionGlow").value<QColor>()==rich.value("selection").value<QColor>())return failed(12,"lighting surface differences");
    if(restored.surfaceBrightness()!=55||restored.accentIntensity()!=50)return failed(13,"draft leaves saved controls unchanged");
    if(restored.configureStyle("custom","#b486e6",-1,50)||restored.configureStyle("custom","#b486e6",50,101))return failed(14,"invalid lighting values rejected");
    if(!restored.configureStyle("custom","#b486e6",75,85)||!samePalette(restored.colors(),rich))return failed(15,"applied palette matches draft");
    Appearance lightingRestored;
    if(lightingRestored.surfaceBrightness()!=75||lightingRestored.accentIntensity()!=85||!samePalette(lightingRestored.colors(),rich))return failed(16,"lighting persistence and restored palette");
    if(!lightingRestored.configure("custom","#649fe8")||lightingRestored.surfaceBrightness()!=75||
       lightingRestored.accentIntensity()!=85)return failed(17,"legacy configure retains lighting");
    // A live preview must never alter persisted configuration. Owner destruction
    // and explicit cancellation both restore the committed palette.
    const auto committed=lightingRestored.colors();
    const auto draft=lightingRestored.previewStyle("custom","#d45b73",25,90);
    {
        QObject owner;
        if(!lightingRestored.setLivePreview(&owner,"custom","#d45b73",25,90)||
           !samePalette(lightingRestored.colors(),draft))return failed(19,"live palette update");
        if(lightingRestored.customAccent()!="#649fe8"||lightingRestored.surfaceBrightness()!=75||
           lightingRestored.accentIntensity()!=85)return failed(20,"live preview preserves saved settings");
        Appearance duringPreview;
        if(!samePalette(duringPreview.colors(),committed))return failed(21,"live preview not persisted");
        lightingRestored.clearLivePreview(&owner);
        if(!samePalette(lightingRestored.colors(),committed))return failed(22,"explicit cancellation restores committed palette");
        lightingRestored.setLivePreview(&owner,"custom","#d45b73",25,90);
    }
    if(!samePalette(lightingRestored.colors(),committed))return failed(23,"destroyed preview owner restores committed palette");
    auto linear=[](double v){return v<=0.04045?v/12.92:std::pow((v+0.055)/1.055,2.4);};
    auto lum=[&](const QColor &c){return 0.2126*linear(c.redF())+0.7152*linear(c.greenF())+0.0722*linear(c.blueF());};
    auto contrast=[&](const QColor &a,const QColor &b){const double x=lum(a),y=lum(b);return (qMax(x,y)+0.05)/(qMin(x,y)+0.05);};
    for(const auto &accent:{"#b486e6","#f0cc83","#ffffff","#101010","#649fe8"}){
        const auto p=restored.previewStyle("custom",accent,100,100);
        for(const auto &surface:{"background","panel","raised","header","selectionGlow"}){
            for(const auto &role:{"text","muted","accentText"}){
                if(contrast(p.value(role).value<QColor>(),p.value(surface).value<QColor>())<4.49){
                    std::fprintf(stderr,"Insufficient contrast: %s / %s / %s\n",accent,surface,role);
                    std::fflush(stderr);
                    return failed(18,"text contrast");
                }
            }
        }
    }
    return 0;
}
#include "appearance_test.moc"
