#include "appearance.h"
#include <QTemporaryDir>
#include <QElapsedTimer>
#include <QThread>
#include <QDebug>
#include <functional>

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

int main(int argc,char **argv){
    QTemporaryDir temp;
    if(!temp.isValid())return 1;
    qputenv("XDG_CONFIG_HOME",temp.path().toUtf8());
    QGuiApplication app(argc,argv);
    Appearance first;
    if(!first.configure("custom","#68c99a"))return 2;
    Appearance restored;
    if(restored.mode()!="custom"||restored.customAccent()!="#68c99a"||
       restored.colors().value("accent").value<QColor>()!=QColor("#68c99a"))return 3;
    auto bus=QDBusConnection::sessionBus();
    if(!bus.isConnected())return 4;
    MockCore mock;
    if(!bus.registerObject("/org/arcane/Core",&mock,QDBusConnection::ExportAllSlots|QDBusConnection::ExportAllSignals)
       ||!bus.registerService("org.arcane.Core"))return 5;
    if(!restored.configure("core","#68c99a")||!waitFor([&]{return restored.coreStatus()=="connected";}))return 6;
    if(restored.colors().value("accent").value<QColor>()!=QColor("#649fe8"))return 7;
    mock.accent="#e6a36b";emit mock.AccentChanged(mock.accent);
    if(!waitFor([&]{return restored.colors().value("accent").value<QColor>()==QColor("#e6a36b");}))return 8;
    bus.unregisterService("org.arcane.Core");
    if(!waitFor([&]{return restored.coreStatus()=="unavailable";}))return 9;
    if(restored.colors().value("accent").value<QColor>()!=QColor("#68c99a"))return 10;
    if(!restored.configure("system","#68c99a"))return 11;
    const auto dim=restored.previewStyle("custom","#b486e6",0,0);
    const auto rich=restored.previewStyle("custom","#b486e6",75,85);
    if(dim.isEmpty()||rich.isEmpty()||dim.value("background")==rich.value("background")||
       rich.value("header")==rich.value("background")||rich.value("raised")==rich.value("panel")||
       rich.value("selectionGlow")==rich.value("selection"))return 12;
    if(restored.surfaceBrightness()!=55||restored.accentIntensity()!=50)return 13;
    if(restored.configureStyle("custom","#b486e6",-1,50)||restored.configureStyle("custom","#b486e6",50,101))return 14;
    if(!restored.configureStyle("custom","#b486e6",75,85)||restored.colors()!=rich)return 15;
    Appearance lightingRestored;
    if(lightingRestored.surfaceBrightness()!=75||lightingRestored.accentIntensity()!=85||lightingRestored.colors()!=rich)return 16;
    if(!lightingRestored.configure("custom","#649fe8")||lightingRestored.surfaceBrightness()!=75||
       lightingRestored.accentIntensity()!=85)return 17;
    auto linear=[](double v){return v<=0.04045?v/12.92:std::pow((v+0.055)/1.055,2.4);};
    auto lum=[&](const QColor &c){return 0.2126*linear(c.redF())+0.7152*linear(c.greenF())+0.0722*linear(c.blueF());};
    auto contrast=[&](const QColor &a,const QColor &b){const double x=lum(a),y=lum(b);return (qMax(x,y)+0.05)/(qMin(x,y)+0.05);};
    for(const auto &accent:{"#b486e6","#f0cc83","#ffffff","#101010","#649fe8"}){
        const auto p=restored.previewStyle("custom",accent,100,100);
        for(const auto &surface:{"background","panel","raised","header","selectionGlow"}){
            for(const auto &role:{"text","muted","accentText"}){
                if(contrast(p.value(role).value<QColor>(),p.value(surface).value<QColor>())<4.49){
                    qWarning()<<"Insufficient contrast"<<accent<<surface<<role;
                    return 18;
                }
            }
        }
    }
    return 0;
}
#include "appearance_test.moc"
