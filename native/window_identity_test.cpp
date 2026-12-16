#include "windowidentity.h"
#include <QGuiApplication>
#include <QTemporaryDir>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QIcon>
#include <QDebug>

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    QTemporaryDir dir;
    if (!dir.isValid()) return 1;
    QDir root(dir.path());
    if (!root.mkpath("stale/32x32/apps")) return 2;
    QFile theme(root.filePath("stale/index.theme"));
    if (!theme.open(QIODevice::WriteOnly)) return 3;
    theme.write("[Icon Theme]\nName=Stale\nDirectories=32x32/apps\n\n[32x32/apps]\nSize=32\nType=Fixed\nContext=Applications\n");
    theme.close();
    QImage stale(32,32,QImage::Format_ARGB32);
    stale.fill(Qt::red);
    if (!stale.save(root.filePath("stale/32x32/apps/org.arcane.wallpaper.png"))) return 4;
    QImage approved(32,32,QImage::Format_ARGB32);
    approved.fill(Qt::blue);
    const auto approvedPath=root.filePath("approved.png");
    if (!approved.save(approvedPath)) return 5;
    QIcon::setThemeSearchPaths({dir.path()});
    QIcon::setThemeName("stale");
    const QIcon themed=QIcon::fromTheme("org.arcane.wallpaper");
    if (themed.isNull() || themed.pixmap(32,32).toImage().pixelColor(16,16)!=QColor(Qt::red)) {
        qCritical()<<"Stale icon fixture failed"; return 6;
    }
    WindowIdentity identity;
    QWindow window;
    if (!identity.apply(&window,QUrl::fromLocalFile(approvedPath))) return 7;
    if (window.icon().pixmap(32,32).toImage().pixelColor(16,16)!=QColor(Qt::blue)) {
        qCritical()<<"Window icon must use bundled artwork instead of stale theme"; return 8;
    }
    if (identity.apply(&window,QUrl::fromLocalFile(root.filePath("missing.png")))) return 9;
    if (window.icon().pixmap(32,32).toImage().pixelColor(16,16)!=QColor(Qt::blue)) return 10;
    return 0;
}
