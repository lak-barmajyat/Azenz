import os
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

ROOT = Path(__file__).resolve().parents[1]


class IconAlignmentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.app = QGuiApplication.instance() or QGuiApplication([])

    def test_shared_icon_and_button_content_are_centered(self) -> None:
        engine = QQmlEngine()
        engine.addImportPath(str(ROOT / "qml"))
        component = QQmlComponent(engine)
        component.setData(
            b"""
import QtQuick
import "../qml/controls"

Item {
    width: 240
    height: 100

    AzenzButton {
        id: iconOnly
        width: 32
        height: 32
        variant: "icon"
        iconName: "save"
    }
    AzenzButton {
        id: iconAndText
        y: 40
        width: 140
        height: 32
        iconName: "save"
        text: "Enregistrer"
    }
    Icon {
        id: rectangularIcon
        x: 180
        width: 30
        height: 18
        name: "search"
    }

    readonly property var iconOnlyRow: iconOnly.contentItem.children[0]
    readonly property var iconOnlyGlyph: iconOnlyRow.children[0]
    readonly property var textRow: iconAndText.contentItem.children[0]
    readonly property var iconImage: rectangularIcon.children[0]
    property bool iconOnlyCentered:
        Math.abs(iconOnly.contentItem.x + iconOnlyRow.x + iconOnlyGlyph.x
                 + iconOnlyGlyph.width / 2 - iconOnly.width / 2) < 0.01
        && Math.abs(iconOnly.contentItem.y + iconOnlyRow.y + iconOnlyGlyph.y
                    + iconOnlyGlyph.height / 2 - iconOnly.height / 2) < 0.01
    property bool textContentCentered:
        Math.abs(iconAndText.contentItem.x + textRow.x + textRow.width / 2
                 - iconAndText.width / 2) < 0.01
        && Math.abs(iconAndText.contentItem.y + textRow.y + textRow.height / 2
                    - iconAndText.height / 2) < 0.01
    property bool imagePreservesAndCenters:
        iconImage.fillMode === Image.PreserveAspectFit
        && iconImage.horizontalAlignment === Image.AlignHCenter
        && iconImage.verticalAlignment === Image.AlignVCenter
}
""",
            QUrl.fromLocalFile(str(ROOT / "tests" / "IconAlignmentHarness.qml")),
        )
        root = component.create()
        self.addCleanup(engine.deleteLater)
        self.assertIsNotNone(root, [error.toString() for error in component.errors()])
        self.app.processEvents()

        self.assertTrue(root.property("iconOnlyCentered"))
        self.assertTrue(root.property("textContentCentered"))
        self.assertTrue(root.property("imagePreservesAndCenters"))


if __name__ == "__main__":
    unittest.main()
