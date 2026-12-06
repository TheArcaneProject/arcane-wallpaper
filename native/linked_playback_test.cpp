#include "linkedplayback.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QDebug>

int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    QTemporaryDir dir, other;
    if (!dir.isValid() || !other.isValid()) return 1;
    const auto folder = QUrl::fromLocalFile(dir.path());
    LinkedPlayback a,b,c;
    const QVariantMap main{{"one","main1"},{"two","main2"},{"three","main3"},{"solo","solo-main"}};
    const QVariantMap side{{"one","side1"},{"two","side2"},{"three","side3"},{"other","solo-side"}};
    auto url = [](LinkedPlayback &p) { return p.state().value("url").toString(); };
    auto ready = [](LinkedPlayback &p) { return p.state().value("ready").toBool(); };
    auto count = [](LinkedPlayback &p) { return p.state().value("count").toInt(); };
    a.configure(folder,"21x9","16x9",main,60000,false,"main1");
    if (ready(a)) return 2;
    b.configure(folder,"16x9","21x9",side,60000,false,"side2");
    if (!ready(a) || !ready(b) || count(a)!=3 || url(a)!="main1" || url(b)!="side1") return 3;
    a.next();
    const QString nextA=url(a), nextB=url(b);
    if (nextA=="main1" || nextA.right(1)!=nextB.right(1)) return 4;
    b.previous();
    if (url(a)!="main1" || url(b)!="side1") return 5;
    b.next();
    if (url(a)!=nextA || url(b)!=nextB) return 6;
    a.select("main3");
    if (url(a)!="main3" || url(b)!="side3") return 7;
    b.setPaused(true);
    if (!a.state().value("paused").toBool() || !b.state().value("paused").toBool()) return 8;
    a.setPaused(false);
    if (a.state().value("paused").toBool() || b.state().value("paused").toBool()) return 9;
    auto reduced=side; reduced.remove("three");
    b.configure(folder,"16x9","21x9",reduced,60000,false,"side3");
    if (count(a)!=2 || url(a)=="main3" || url(a).right(1)!=url(b).right(1)) return 10;
    c.configure(QUrl::fromLocalFile(other.path()),"16x9","21x9",side,60000,false,"");
    if (ready(c) || !ready(a)) return 11;
    c.configure(folder,"16x9","21x9",side,60000,false,"");
    if (ready(a) || ready(b) || ready(c)) return 12;
    c.leave();
    if (!ready(a) || !ready(b)) return 13;
    b.leave();
    if (ready(a)) return 14;
    b.configure(folder,"16x9","21x9",QVariantMap{},60000,false,"");
    if (!ready(a) || count(a)!=0 || !url(a).isEmpty() || a.state().value("status").toString()!="empty") return 15;
    b.configure(folder,"16x9","21x9",side,60000,false,"");
    if (count(a)!=3 || url(a).right(1)!=url(b).right(1)) return 16;
    qInfo() << "Linked playback checks passed";
    return 0;
}
