#include "setrotation.h"
#include <QCoreApplication>
#include <QDebug>

static QVariantMap row(const QString &id) {
    return {{"a",id+"-a"},{"b",id+"-b"},{"c",id+"-c"}};
}
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    SetRotation group,other;
    const QStringList members{"c","a","b"};
    const QVariantMap sets{{"one",row("one")},{"two",row("two")},{"three",row("three")},
        {"partial",QVariantMap{{"a","x"},{"b","y"}}},
        {"foreign",QVariantMap{{"a","x"},{"b","y"},{"d","z"}}}};
    auto current=[&]{return group.state().value("current").toString();};
    auto running=[&]{return group.state().value("timerRunning").toBool();};
    if(group.configure({"a","a"},sets,60000)||group.configure(members,sets,0))return 1;
    if(!group.configure(members,sets,60000)||group.state().value("count").toInt()!=3||!running())return 2;
    group.setOnline({"a","b","foreign"});
    const auto first=current();
    if(first.isEmpty()||group.imageFor("a")!=first+"-a"||!group.imageFor("c").isEmpty())return 3;
    group.next();const auto second=current();
    group.next();const auto third=current();
    if(QSet<QString>{first,second,third}.size()!=3)return 4;
    group.next();if(current()==third)return 5;
    const auto forwardTarget=current();
    group.previous();if(current()!=third)return 6;
    const auto upcoming=group.state().value("upcoming").toStringList();
    if(upcoming.isEmpty()||upcoming.first()!=forwardTarget||
        upcoming.contains(third)||!group.state().value("history").toStringList().contains(second))return 23;
    if(!group.seekRemaining(15000)||group.remaining()>15000||group.state().value("interval").toInt()!=60000)return 71;
    group.setPaused(true);if(running())return 7;
    if(!group.seekRemaining(12000)||group.remaining()!=12000||running())return 72;
    group.setPaused(false);if(!running()||group.remaining()>12000)return 73;
    group.setPaused(true);
    if(group.seekRemaining(-1)||group.seekRemaining(60001))return 74;
    group.next(true);if(current()!=third)return 8;
    group.next();if(current()==third)return 9;
    group.setOnline({"a"});
    const auto before=current();
    group.next();if(current()==before||!group.imageFor("b").isEmpty())return 10;
    const auto offlineCurrent=current();
    group.setOnline({"a","b","c"});
    if(current()!=offlineCurrent||group.imageFor("b")!=offlineCurrent+"-b"||group.imageFor("c")!=offlineCurrent+"-c")return 11;
    group.setPaused(false);if(!running())return 12;
    if(!group.select("one")||current()!="one"||group.select("partial"))return 13;
    group.reshuffle();if(current()!="one")return 14;
    if(!other.configure({"d","e"},{{"soloGroup",QVariantMap{{"d","x"},{"e","y"}}}},60000))return 15;
    other.setOnline({"d","e"});
    group.next();if(other.imageFor("d")!="x"||other.state().value("current").toString()!="soloGroup")return 16;
    auto reduced=sets;reduced.remove(current());
    if(!group.configure(members,reduced,60000)||!reduced.contains(current()))return 17;
    if(!group.configure(members,{},60000)||!current().isEmpty()||running())return 18;
    if(!group.configure(members,{{"one",row("one")}},60000)||current()!="one"||running())return 19;
    group.setOnline({});group.configure(members,sets,60000);
    if(!running())return 20;
    const auto allOffline=current();group.next(true);
    if(current()==allOffline)return 21;
    group.setOnline({"c"});if(group.imageFor("c")!=current()+"-c")return 22;
    const auto beforeDuration=group.state();
    if(group.configure(members,sets,4999)||group.configure(members,sets,86400001))return 24;
    if(!group.configure(members,sets,5000)||group.state().value("interval").toInt()!=5000||
        group.state().value("current")!=beforeDuration.value("current")||
        group.state().value("queue")!=beforeDuration.value("queue")||
        group.state().value("history")!=beforeDuration.value("history"))return 25;
    if(!group.configure(members,sets,86400000)||group.state().value("interval").toInt()!=86400000)return 26;
    SetRotation restored;
    group.setPaused(true);
    group.next();group.next();group.previous();
    const auto session=group.session(),snapshot=group.state();
    if(!restored.configure(members,sets,5000)||!restored.restoreSession(session)||
        restored.session()!=session||restored.state().value("upcoming")!=snapshot.value("upcoming")||
        restored.state().value("timerRunning").toBool())return 27;
    group.next();restored.next();
    if(group.state().value("current")!=restored.state().value("current"))return 28;
    auto changedSets=sets;const auto removed=restored.state().value("current").toString();
    changedSets.remove(removed);changedSets.insert("new",row("new"));
    if(!restored.configure(members,changedSets,5000)||!restored.restoreSession(group.session()))return 29;
    const auto reconciled=restored.session();
    if(reconciled.value("current").toString()==removed||
        reconciled.value("queue").toStringList().contains(removed)||
        reconciled.value("back").toStringList().contains(removed)||
        reconciled.value("forward").toStringList().contains(removed)||
        !reconciled.value("paused").toBool())return 30;
    if(!restored.configure(members,{},5000)||!restored.restoreSession(session)||
        !restored.state().value("current").toString().isEmpty()||restored.state().value("timerRunning").toBool())return 31;
    if(restored.remaining()!=-1)return 32;
    if(!restored.configure(members,sets,5000))return 33;
    restored.setPaused(false);
    if(restored.remaining()<=0||restored.remaining()>5000)return 34;
    restored.next();
    if(restored.remaining()<=0||restored.remaining()>5000)return 35;
    restored.setPaused(true);
    if(restored.remaining()!=-1)return 36;
    SetRotation editable;
    QVariantMap many{{"one",row("one")},{"two",row("two")},{"three",row("three")},{"four",row("four")},{"five",row("five")}};
    if(!editable.configure(members,many,60000))return 37;
    editable.setPaused(true);
    editable.next();editable.previous();
    const auto original=editable.session();
    const auto order=editable.upcomingOrder();
    const auto currentId=editable.state().value("current").toString();
    if(order.size()<3)return 38;
    const auto item=order.last();
    if(!editable.editQueue("playNext",item,"",order,currentId).isEmpty()||editable.upcomingOrder().first()!=item||
        !editable.state().value("canUndoQueue").toBool())return 39;
    if(editable.editQueue("skip",item,"",order,currentId).isEmpty())return 40;
    if(!editable.editQueue("undo","","",editable.upcomingOrder(),currentId).isEmpty()||editable.session()!=original)return 41;
    if(!editable.editQueue("moveBefore",item,order.first(),order,currentId).isEmpty()||editable.upcomingOrder().first()!=item)return 42;
    auto reordered=editable.upcomingOrder();
    if(!editable.editQueue("moveAfter",item,reordered.last(),reordered,currentId).isEmpty()||editable.upcomingOrder().last()!=item)return 43;
    if(!editable.editQueue("skip",item,"",editable.upcomingOrder(),currentId).isEmpty()||
        editable.upcomingOrder().contains(item)||!editable.session().value("seen").toStringList().contains(item))return 44;
    SetRotation editedRestored;
    if(!editedRestored.configure(members,many,60000)||!editedRestored.restoreSession(editable.session())||
        editedRestored.upcomingOrder()!=editable.upcomingOrder()||editedRestored.state().value("canUndoQueue").toBool())return 45;
    auto nextOrder=editable.upcomingOrder();
    if(!editable.editQueue("playNow",nextOrder.last(),"",nextOrder,currentId).isEmpty()||
        editable.state().value("current").toString()!=nextOrder.last()||editable.state().value("canUndoQueue").toBool()||
        !editable.state().value("paused").toBool())return 46;
    SetRotation ordered;
    const QStringList narrative{"three","one","two"};
    if(!ordered.configure(members,sets,60000,"custom",narrative))return 47;
    ordered.setPaused(true);
    for(const auto &id:QStringList{"three","one","two","three","one","two","three"}){
        if(ordered.state().value("current").toString()!=id)return 48;
        if(ordered.state().value("sequencePosition").toInt()!=narrative.indexOf(id)+1||
           ordered.state().value("sequenceCount").toInt()!=3)return 75;
        ordered.next();
    }
    if(ordered.state().value("current").toString()!="one")return 49;
    ordered.previous();
    if(ordered.state().value("current").toString()!="three"||ordered.upcomingOrder()!=QStringList{"one","two"})return 50;
    SetRotation orderedRestored;
    if(!orderedRestored.configure(members,sets,60000,"custom",narrative)||
       !orderedRestored.restoreSession(ordered.session())||orderedRestored.session()!=ordered.session())return 51;
    orderedRestored.next();orderedRestored.next();orderedRestored.next();
    if(orderedRestored.state().value("current").toString()!="three")return 52;
    if(!orderedRestored.editQueue("playNext","two","",{"one","two"},"three").isEmpty())return 53;
    if(orderedRestored.state().value("sequencePosition").toInt()!=1||
       orderedRestored.state().value("sequenceCount").toInt()!=3)return 76;
    orderedRestored.reshuffle();
    if(orderedRestored.upcomingOrder()!=QStringList{"two","one"})return 54;
    if(!orderedRestored.configure(members,sets,60000,"custom",narrative)||
       orderedRestored.upcomingOrder()!=QStringList{"two","one"})return 55;
    orderedRestored.next();orderedRestored.next();orderedRestored.next();
    if(orderedRestored.state().value("current").toString()!="three"||orderedRestored.upcomingOrder()!=QStringList{"one","two"})return 56;
    if(!orderedRestored.configure(members,sets,60000,"custom",{"one","three","two"})||
       orderedRestored.state().value("current").toString()!="three"||orderedRestored.upcomingOrder()!=QStringList{"two"})return 57;
    if(!orderedRestored.select("one")||orderedRestored.upcomingOrder()!=QStringList{"three","two"})return 58;
    if(!orderedRestored.configure(members,sets,60000)||!orderedRestored.state().value("canShuffle").toBool()||
       !orderedRestored.state().value("paused").toBool())return 59;
    if(orderedRestored.state().value("sequencePosition").toInt()!=0||
       orderedRestored.state().value("sequenceCount").toInt()!=0)return 77;
    qInfo()<<"Set rotation checks passed";return 0;
}
