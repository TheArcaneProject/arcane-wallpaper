import QtQuick
import Arcane.Wallpaper.Native 1.0 as Native

Rectangle {
    gradient:Gradient {
        GradientStop {position:0;color:Native.Appearance.colors.header}
        GradientStop {position:0.26;color:Native.Appearance.colors.ambient}
        GradientStop {position:0.72;color:Native.Appearance.colors.background}
        GradientStop {position:1;color:Native.Appearance.colors.background}
    }
}
