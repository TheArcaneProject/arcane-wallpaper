#pragma once
#include <QObject>
#include <QColor>
#include <QPalette>
#include <QGuiApplication>
#include <QEvent>
#include <QSettings>
#include <QStandardPaths>
#include <QDir>
#include <QRegularExpression>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QDBusMetaType>
#include <QMap>
#include <QVariantMap>
#include <cmath>

class Appearance : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap colors READ colors NOTIFY colorsChanged)
    Q_PROPERTY(QString mode READ mode NOTIFY settingsChanged)
    Q_PROPERTY(QString customAccent READ customAccent NOTIFY settingsChanged)
    Q_PROPERTY(QString coreStatus READ coreStatus NOTIFY coreStatusChanged)
public:
    using CorePalette = QMap<QString, QString>;
    explicit Appearance(QObject *parent=nullptr):QObject(parent),
        settings(QDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation))
                     .filePath("arcane/wallpaper-appearance.ini"), QSettings::IniFormat) {
        qDBusRegisterMetaType<CorePalette>();
        chosenMode=settings.value("mode","custom").toString();
        if(chosenMode!="core"&&chosenMode!="system"&&chosenMode!="custom")chosenMode="custom";
        const QString stored=settings.value("accent","#b486e6").toString();
        chosenAccent=validAccent(stored)?stored.toLower():QString("#b486e6");
        explicitSettings=settings.contains("mode");
        if(qGuiApp)qGuiApp->installEventFilter(this);
        auto bus=QDBusConnection::sessionBus();
        watcher=new QDBusServiceWatcher("org.arcane.Core",bus,QDBusServiceWatcher::WatchForOwnerChange,this);
        connect(watcher,&QDBusServiceWatcher::serviceOwnerChanged,this,[this](const QString&,const QString&,const QString&){if(chosenMode=="core")refreshCore();});
        bus.connect("org.arcane.Core","/org/arcane/Core","org.arcane.Core","AccentChanged",this,SLOT(coreChanged(QString)));
        bus.connect("org.arcane.Core","/org/arcane/Core","org.arcane.Core","ThemeChanged",this,SLOT(coreChanged(QString)));
        rebuild();
        if(chosenMode=="core")refreshCore();
    }
    QVariantMap colors()const{return palette;}
    QString mode()const{return chosenMode;}
    QString customAccent()const{return chosenAccent;}
    QString coreStatus()const{return status;}
    // A draft palette is calculated without touching settings, service state or live bindings.
    Q_INVOKABLE QVariantMap previewCustom(const QString &accent)const {
        return validAccent(accent)?buildPalette("custom",accent.toLower()):QVariantMap();
    }
    Q_INVOKABLE bool configure(const QString &mode,const QString &accent){
        if((mode!="core"&&mode!="system"&&mode!="custom")||!validAccent(accent))return false;
        settings.setValue("mode",mode);settings.setValue("accent",accent.toLower());settings.sync();
        if(settings.status()!=QSettings::NoError)return false;
        explicitSettings=true;chosenMode=mode;chosenAccent=accent.toLower();
        ++requestGeneration;core.clear();setStatus("inactive");rebuild();emit settingsChanged();
        if(chosenMode=="core")refreshCore();
        return true;
    }
    Q_INVOKABLE void setLegacyTheme(bool nightshade){
        if(explicitSettings)return;
        QString next=nightshade?"#d45b73":"#b486e6";
        if(next==chosenAccent)return;
        chosenAccent=next;rebuild();emit settingsChanged();
    }
    Q_INVOKABLE void refreshCore(){
        if(chosenMode!="core")return;
        auto bus=QDBusConnection::sessionBus();
        if(!bus.isConnected()){core.clear();setStatus("unavailable");rebuild();return;}
        const auto generation=++requestGeneration;
        setStatus("connecting");
        auto msg=QDBusMessage::createMethodCall("org.arcane.Core","/org/arcane/Core","org.arcane.Core","GetPalette");
        auto *pending=new QDBusPendingCallWatcher(bus.asyncCall(msg,2500),this);
        connect(pending,&QDBusPendingCallWatcher::finished,this,[this,generation](QDBusPendingCallWatcher *w){
            QDBusPendingReply<CorePalette> result=*w;
            w->deleteLater();
            if(generation!=requestGeneration||chosenMode!="core")return;
            const auto values=result.isError()?CorePalette():result.value();
            if(!validAccent(values.value("accent"))){core.clear();setStatus("unavailable");}
            else {core=values;setStatus("connected");}
            rebuild();
        });
    }
signals:
    void colorsChanged();
    void settingsChanged();
    void coreStatusChanged();
protected:
    bool eventFilter(QObject *obj,QEvent *event)override{
        if(event->type()==QEvent::ApplicationPaletteChange&&chosenMode=="system")rebuild();
        return QObject::eventFilter(obj,event);
    }
private slots:
    void coreChanged(const QString &){if(chosenMode=="core")refreshCore();}
private:
    QSettings settings;
    QString chosenMode="custom",chosenAccent="#b486e6",status="inactive";
    bool explicitSettings=false;
    quint64 requestGeneration=0;
    CorePalette core;
    QVariantMap palette;
    QDBusServiceWatcher *watcher=nullptr;
    static bool validAccent(const QString &value){return QRegularExpression("^#[0-9a-fA-F]{6}$").match(value).hasMatch();}
    static QColor mix(const QColor &a,const QColor &b,double t){
        return QColor::fromRgbF(a.redF()*(1-t)+b.redF()*t,a.greenF()*(1-t)+b.greenF()*t,a.blueF()*(1-t)+b.blueF()*t);
    }
    static double luminance(const QColor &c){
        auto linear=[](double v){return v<=0.04045?v/12.92:std::pow((v+0.055)/1.055,2.4);};
        return 0.2126*linear(c.redF())+0.7152*linear(c.greenF())+0.0722*linear(c.blueF());
    }
    static double contrast(const QColor &a,const QColor &b){
        auto x=luminance(a),y=luminance(b);
        return (qMax(x,y)+0.05)/(qMin(x,y)+0.05);
    }
    static QColor readable(QColor c,const QColor &bg,double ratio=4.5){
        const QColor target=contrast(Qt::white,bg)>contrast(Qt::black,bg)?QColor(Qt::white):QColor(Qt::black);
        for(int i=0;i<20&&contrast(c,bg)<ratio;++i)c=mix(c,target,0.12);
        return c;
    }
    void setStatus(const QString &next){if(status!=next){status=next;emit coreStatusChanged();}}
    QVariantMap buildPalette(const QString &mode,const QString &customAccent)const{
        const bool system=mode=="system";
        const bool connected=mode=="core"&&!core.isEmpty();
        const QPalette sys=QGuiApplication::palette();
        const QColor raw=system?sys.color(QPalette::Highlight):QColor(connected?core.value("accent"):customAccent);
        auto coreColor=[this,connected](const char *key,QColor fallback){const QColor c(core.value(QString::fromLatin1(key)));return connected&&c.isValid()?c:fallback;};
        QColor bg=system?sys.color(QPalette::Window):coreColor("surface_primary",mix(QColor("#15131a"),raw,0.045));
        QColor panel=system?sys.color(QPalette::Base):coreColor("surface_secondary",mix(bg,raw,0.075));
        QColor selected=system?mix(bg,raw,0.24):coreColor("surface_selected",mix(bg,raw,0.17));
        QColor hover=system?mix(bg,raw,0.12):coreColor("surface_hover",mix(bg,raw,0.105));
        QColor border=system?mix(bg,sys.color(QPalette::WindowText),0.24):coreColor("border",mix(bg,raw,0.28));
        QColor fg=readable(system?sys.color(QPalette::WindowText):coreColor("text_primary",QColor("#f5e8ef")),bg);
        QColor muted=readable(system?sys.color(QPalette::Text):coreColor("text_secondary",QColor("#c9bfd2")),bg);
        QColor accent=readable(raw,bg,3.0);
        QColor primary=system?mix(bg,raw,0.55):mix(bg,raw,0.42);
        QColor onPrimary=readable(fg,primary);
        // Preserve the established default Arcane visual identity exactly.
        if(!system&&!connected&&customAccent=="#b486e6"){
            bg=QColor("#19151f");panel=QColor("#211c29");selected=QColor("#30253b");hover=QColor("#272130");border=QColor("#44394f");fg=QColor("#f5e8ef");muted=QColor("#c9bfd2");accent=QColor("#b486e6");primary=QColor("#50366b");onPrimary=QColor("#eee7f2");
        }
        QVariantMap next;
        auto add=[&](const char *key,const QColor &value){next.insert(QString::fromLatin1(key),value);};
        add("background",bg);add("panel",panel);add("input",mix(bg,panel,0.6));add("hover",hover);add("selection",selected);add("border",border);
        add("text",fg);add("muted",muted);add("accent",accent);add("accentText",readable(accent,bg));add("primary",primary);add("onPrimary",onPrimary);
        add("pressed",mix(primary,accent,0.20));add("disabled",readable(mix(fg,bg,0.42),bg,3.0));
        add("success",readable(coreColor("success",QColor("#a4d8aa")),bg));add("warning",readable(coreColor("warning",QColor("#f0cc83")),bg));add("danger",readable(coreColor("danger",QColor("#ffaaaa")),bg));
        return next;
    }
    void rebuild(){
        const auto next=buildPalette(chosenMode,chosenAccent);
        if(next!=palette){palette=next;emit colorsChanged();}
    }
};
