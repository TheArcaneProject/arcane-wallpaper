#include "menubridge.h"
#include <QTemporaryDir>
#include <QPixmap>

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QAction parent("Arcane Wallpaper");
    QAction child("Next Wallpaper");
    QObject notAnAction;
    QTemporaryDir dir;
    QPixmap pixmap(24,24);pixmap.fill(Qt::red);
    const auto iconPath=dir.filePath("icon.png");
    if(!dir.isValid()||!pixmap.save(iconPath))return 10;
    int triggered = 0;
    QObject::connect(&child, &QAction::triggered, [&] { ++triggered; });
    {
        MenuBridge bridge;
        if (bridge.attach(&notAnAction) || !bridge.attach(&parent) || !parent.menu()) return 1;
        if(!bridge.setParentIcon(QUrl::fromLocalFile(iconPath))||parent.icon().isNull()||
            bridge.setParentIcon(QUrl("https://example.org/icon.png")))return 11;
        if (!bridge.addAction(&child) || bridge.addAction(&child) || bridge.addAction(&parent)) return 2;
        if (parent.menu()->actions().size() != 1 || parent.menu()->actions().first() != &child) return 3;
        child.setEnabled(false);
        if (parent.menu()->actions().first()->isEnabled()) return 4;
        child.setEnabled(true);
        parent.menu()->actions().first()->trigger();
        if (triggered != 1) return 5;
        child.setText("Previous Wallpaper");
        if (parent.menu()->actions().first()->text() != "Previous Wallpaper") return 6;
    }
    if (parent.menu()||!parent.icon().isNull()) return 7;
    child.trigger();
    if (triggered != 2) return 8;
    // Verify destruction is safe if the parent action disappears first.
    MenuBridge bridge;
    auto temporary = std::make_unique<QAction>("Temporary");
    if (!bridge.attach(temporary.get())) return 9;
    temporary.reset();
    return 0;
}
