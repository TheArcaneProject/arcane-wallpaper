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
    return 0;
}
#include "appearance_test.moc"
