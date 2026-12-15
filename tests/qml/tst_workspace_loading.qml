import QtQuick
import QtTest

Item {
    TestCase {
        name:"WorkspaceComponentLoading"
        function test_pages_data(){
            return ["LibraryWindow","LibraryGalleryViewport","LibraryTilePreview","CollectionsPage","WallpaperSetsPage","PlaybackPage","DisplayDiscoveryPage","LibraryFoldersPage","SetupWizard","MonitorMatrix","DesktopLayoutPreview","WorkspaceNavigation","ArcaneWizardButton","ArcaneGlyph","ImagePreviewCanvas","ArcaneButton","ArcaneToolButton","ArcaneComboBox","ArcaneTextField","ArcaneSlider","ArcaneSelectionSurface","ArcaneAppearanceButton","ArcaneAmbient","ArcaneSidebarPanel","ArcaneSidebarToggle","ArcaneLibraryFilter","GalleryZoomBar","GalleryZoomWheel","ArcaneCheckBox"].map(function(name){return {tag:name,file:name+".qml"}})
        }
        function test_pages(data){
            var component=Qt.createComponent(Qt.resolvedUrl("../../contents/ui/"+data.file),Component.PreferSynchronous)
            compare(component.status,Component.Ready,component.errorString())
            component.destroy()
        }
    }
}
