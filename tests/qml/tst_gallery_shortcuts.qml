import QtQuick
import QtQuick.Controls as QQC
import QtTest
import "../../contents/ui" as UI

Item {
    id:host
    width:640;height:400
    property int selectedCount:0
    UI.GallerySelectionShortcuts {
        id:shortcuts
        active:true
        hasSelection:host.selectedCount>0
        onSelectAllRequested:host.selectedCount=8
        onClearRequested:host.selectedCount=0
    }
    QQC.Button {id:other;x:10;y:10;text:"Unrelated control"}
    QQC.TextField {id:search;x:10;y:70;text:"Nightshade"}
    QQC.Dialog {id:modal;modal:true;focus:true;title:"Test dialog";anchors.centerIn:parent;standardButtons:QQC.Dialog.Cancel}
    TestCase {
        name:"GalleryShortcuts"
        when:windowShown
        function test_windowFocusAndTextInput(){
            host.selectedCount=0
            other.forceActiveFocus()
            keyClick(Qt.Key_A,Qt.ControlModifier)
            tryCompare(host,"selectedCount",8)
            search.forceActiveFocus()
            keyClick(Qt.Key_A,Qt.ControlModifier)
            compare(search.selectedText,"Nightshade")
            keyClick(Qt.Key_Escape)
            tryCompare(host,"selectedCount",0)
            other.forceActiveFocus()
            keyClick(Qt.Key_A,Qt.ControlModifier)
            tryCompare(host,"selectedCount",8)
            modal.open()
            tryCompare(modal,"opened",true)
            keyClick(Qt.Key_Escape)
            tryCompare(modal,"opened",false)
            compare(host.selectedCount,8)
            other.forceActiveFocus()
            keyClick(Qt.Key_Escape)
            tryCompare(host,"selectedCount",0)
        }
    }
}
