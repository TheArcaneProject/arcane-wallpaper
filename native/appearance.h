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
#include <QList>
#include <QVariantMap>
#include <cmath>

class Appearance : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap colors READ colors NOTIFY colorsChanged)
    Q_PROPERTY(QString mode READ mode NOTIFY settingsChanged)
    Q_PROPERTY(QString customAccent READ customAccent NOTIFY settingsChanged)
    Q_PROPERTY(QString coreStatus READ coreStatus NOTIFY coreStatusChanged)
    Q_PROPERTY(int surfaceBrightness READ surfaceBrightness NOTIFY settingsChanged)
    Q_PROPERTY(int accentIntensity READ accentIntensity NOTIFY settingsChanged)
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
        chosenBrightness=qBound(0,settings.value("surfaceBrightness",55).toInt(),100);
        chosenIntensity=qBound(0,settings.value("accentIntensity",50).toInt(),100);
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
    int surfaceBrightness()const{return chosenBrightness;}
    int accentIntensity()const{return chosenIntensity;}
    // A draft palette is calculated without touching settings, service state or live bindings.
    Q_INVOKABLE QVariantMap previewCustom(const QString &accent)const {
        return validAccent(accent)?buildPalette("custom",accent.toLower(),chosenBrightness,chosenIntensity):QVariantMap();
    }
    Q_INVOKABLE QVariantMap previewStyle(const QString &mode,const QString &accent,int brightness,int intensity)const {
        if(!validStyle(mode,accent,brightness,intensity))return {};
        return buildPalette(mode,accent.toLower(),brightness,intensity);
    }
    // A live preview is owned by its popup and never writes settings.
    Q_INVOKABLE bool setLivePreview(QObject *owner,const QString &mode,const QString &accent,int brightness,int intensity){
        if(!owner||!validStyle(mode,accent,brightness,intensity))return false;
        if(previewOwner!=owner){
            QObject::disconnect(previewDestroyed);
            previewOwner=owner;
            previewDestroyed=connect(owner,&QObject::destroyed,this,[this,owner]{clearLivePreview(owner);});
        }
        previewMode=mode;previewAccent=accent.toLower();previewBrightness=brightness;previewIntensity=intensity;
        rebuild();
        return true;
    }
    Q_INVOKABLE void clearLivePreview(QObject *owner){
        if(!owner||previewOwner!=owner)return;
        QObject::disconnect(previewDestroyed);
        previewOwner=nullptr;
        rebuild();
    }
    Q_INVOKABLE bool configure(const QString &mode,const QString &accent){
        return configureStyle(mode,accent,chosenBrightness,chosenIntensity);
    }
    Q_INVOKABLE bool configureStyle(const QString &mode,const QString &accent,int brightness,int intensity){
        if(!validStyle(mode,accent,brightness,intensity))return false;
        settings.setValue("mode",mode);settings.setValue("accent",accent.toLower());
        settings.setValue("surfaceBrightness",brightness);settings.setValue("accentIntensity",intensity);settings.sync();
        if(settings.status()!=QSettings::NoError)return false;
        QObject::disconnect(previewDestroyed);previewOwner=nullptr;
        explicitSettings=true;chosenMode=mode;chosenAccent=accent.toLower();
        chosenBrightness=brightness;chosenIntensity=intensity;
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
        if(event->type()==QEvent::ApplicationPaletteChange&&(chosenMode=="system"||(previewOwner&&previewMode=="system")))rebuild();
        return QObject::eventFilter(obj,event);
    }
private slots:
    void coreChanged(const QString &){if(chosenMode=="core")refreshCore();}
private:
    QSettings settings;
    QString chosenMode="custom",chosenAccent="#b486e6",status="inactive";
    bool explicitSettings=false;
    int chosenBrightness=55,chosenIntensity=50;
    quint64 requestGeneration=0;
    CorePalette core;
    QVariantMap palette;
    QObject *previewOwner=nullptr;
    QMetaObject::Connection previewDestroyed;
    QString previewMode,previewAccent;
    int previewBrightness=55,previewIntensity=50;
    QDBusServiceWatcher *watcher=nullptr;
    static bool validAccent(const QString &value){return QRegularExpression("^#[0-9a-fA-F]{6}$").match(value).hasMatch();}
    static bool validStyle(const QString &mode,const QString &accent,int brightness,int intensity){
        return (mode=="core"||mode=="system"||mode=="custom")&&validAccent(accent)&&brightness>=0&&brightness<=100&&intensity>=0&&intensity<=100;
    }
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
    QVariantMap buildPalette(const QString &mode,const QString &customAccent,int brightness,int intensity)const{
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
        // Retain the established Arcane base palette before applying visual depth.
        if(!system&&!connected&&customAccent=="#b486e6"){
            bg=QColor("#19151f");panel=QColor("#211c29");selected=QColor("#30253b");hover=QColor("#272130");border=QColor("#44394f");fg=QColor("#f5e8ef");muted=QColor("#c9bfd2");accent=QColor("#b486e6");primary=QColor("#50366b");onPrimary=QColor("#eee7f2");
        }
        // Brightness modifies surfaces, not the user-selected hue. Light system
        // palettes remain light; dark palettes gain a restrained neutral lift.
        const double lift=brightness/100.0, energy=intensity/100.0;
        const bool dark=contrast(Qt::white,bg)>=contrast(Qt::black,bg);
        const QColor neutral=dark?QColor("#d9d5e0"):QColor("#ffffff");
        bg=mix(bg,neutral,lift*(dark?0.085:0.06));
        panel=mix(panel,neutral,lift*(dark?0.13:0.09));
        // Keep each layer distinguishable even with very dark Core palettes.
        panel=mix(panel,raw,energy*(dark?0.055:0.035));
        QColor raised=mix(panel,neutral,lift*(dark?0.075:0.04));
        QColor ambient=mix(bg,raw,energy*(dark?0.12:0.065));
        QColor header=mix(ambient,neutral,lift*(dark?0.045:0.025));
        selected=mix(mix(selected,bg,0.20),raw,energy*0.19);
        hover=mix(mix(hover,bg,0.28),raw,energy*0.085);
        border=mix(border,raw,energy*0.14);
        primary=mix(primary,raw,energy*0.20);
        QColor selectionGlow=mix(selected,raw,energy*0.16);
        QColor primaryGlow=mix(primary,raw,energy*0.10);
        QColor buttonTop=mix(panel,neutral,lift*0.045);
        // Bright accents (including white) must not push shared surfaces
        // across the contrast boundary for the base palette's text polarity.
        const QColor textTarget=dark?QColor(Qt::white):QColor(Qt::black);
        const QColor surfaceTarget=dark?QColor(Qt::black):QColor(Qt::white);
        auto constrainSurface=[&](QColor &surface){
            if(contrast(textTarget,surface)>=4.65)return;
            double lo=0.0,hi=1.0;
            for(int i=0;i<20;++i){
                const double mid=(lo+hi)/2;
                if(contrast(textTarget,mix(surface,surfaceTarget,mid))>=4.65)hi=mid;
                else lo=mid;
            }
            surface=mix(surface,surfaceTarget,hi);
        };
        for(auto *surface:{&bg,&panel,&raised,&ambient,&header,&selected,&hover,&selectionGlow,&buttonTop})
            constrainSurface(*surface);
        // Evaluate text against the least favourable of the shared surfaces.
        const QList<QColor> surfaces{bg,panel,raised,ambient,header,selected,hover,selectionGlow,buttonTop};
        auto worst=[&](QColor text){QColor result=bg;for(const auto &surface:surfaces)
            if(contrast(text,surface)<contrast(text,result))result=surface;return result;};
        auto safeText=[&](QColor text){
            for(int i=0;i<30&&contrast(text,worst(text))<4.5;++i)text=mix(text,textTarget,0.15);
            return contrast(text,worst(text))>=4.5?text:textTarget;
        };
        fg=safeText(fg);muted=safeText(muted);
        const QColor primaryWorst=contrast(fg,primary)<contrast(fg,primaryGlow)?primary:primaryGlow;
        onPrimary=readable(fg,primaryWorst);
        // Accent is the exact selected colour if already legible; intensity
        // affects illumination only. Text uses the accessible variant.
        accent=readable(raw,bg,3.0);
        QVariantMap next;
        auto add=[&](const char *key,const QColor &value){next.insert(QString::fromLatin1(key),value);};
        add("background",bg);add("ambient",ambient);add("header",header);add("panel",panel);add("raised",raised);add("buttonTop",buttonTop);add("selectionGlow",selectionGlow);add("primaryGlow",primaryGlow);add("input",mix(bg,panel,0.6));add("hover",hover);add("selection",selected);add("border",border);
        add("text",fg);add("muted",muted);add("accent",accent);add("accentText",safeText(accent));add("primary",primary);add("onPrimary",onPrimary);
        add("pressed",mix(primary,accent,0.20));add("disabled",readable(mix(fg,bg,0.42),bg,3.0));
        add("success",safeText(coreColor("success",QColor("#a4d8aa"))));add("warning",safeText(coreColor("warning",QColor("#f0cc83"))));add("danger",safeText(coreColor("danger",QColor("#ffaaaa"))));
        return next;
    }
    void rebuild(){
        const auto next=previewOwner?buildPalette(previewMode,previewAccent,previewBrightness,previewIntensity):buildPalette(chosenMode,chosenAccent,chosenBrightness,chosenIntensity);
        if(next!=palette){palette=next;emit colorsChanged();}
    }
};
