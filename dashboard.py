#!/usr/bin/python3 -I
"""AltGlide shortcut dashboard. Runs as the current desktop user."""
from pathlib import Path
import sys

from PyQt6.QtCore import QPoint, Qt
from PyQt6.QtGui import QColor, QLinearGradient, QPainter, QPainterPath, QPen, QPolygon
from PyQt6.QtWidgets import (QApplication, QButtonGroup, QComboBox, QDialog,
                             QFileDialog, QFrame, QGridLayout, QHBoxLayout, QLabel,
                             QLineEdit, QMessageBox, QPushButton, QSizePolicy,
                             QStackedWidget, QVBoxLayout, QWidget)

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shortcuts import ACTIONS, CONFIG, DEFAULTS, buttons_for, editable, read_config, save_buttons, validate


STYLE = """
#editor QLabel, #editor QPushButton, #editor QComboBox, #editor QLineEdit { font-size: 13px; }
#editor QLabel { background: transparent; color: #57575e; }
#editor QLabel#title { color: #202023; font-size: 25px; font-weight: bold; }
#editor QLabel#heading { color: #202023; font-size: 17px; font-weight: 600; }
#editor QLabel#hint { font-size: 12px; }
#editor QFrame#tray {
    background: rgba(255,255,255,132); border: 1px solid rgba(255,255,255,220);
    border-radius: 24px;
}
#editor QFrame#divider { background: rgba(35,35,40,32); }
#editor QPushButton {
    color: #505057; font-weight: 500; background: transparent;
    border: 1px solid transparent; border-radius: 17px; padding: 0 13px; min-height: 32px;
}
#editor QPushButton[slot="true"] {
    min-height: 70px; max-height: 70px; padding: 0; border: none;
}
#editor QPushButton[pill="true"] {
    background: rgba(255,255,255,155); border-color: white; color: #202023;
}
#editor QPushButton:hover { background: white; color: #202023; }
#editor QPushButton:pressed { background: #dedee5; }
#editor QPushButton:focus { border-color: #53535c; }
#editor QPushButton#save { background: #212124; color: white; font-weight: 600; padding: 0 19px; }
#editor QPushButton#save:hover { background: #39393e; }
#editor QPushButton#save:pressed { background: #111113; }
#editor QPushButton#save:focus { border: 2px solid #85858e; min-height: 30px; }
#editor QLineEdit, #editor QComboBox {
    min-height: 32px; padding: 0 10px; color: #202023; background: rgba(255,255,255,210);
    border: 1px solid rgba(35,35,40,42); border-radius: 9px;
    selection-color: white; selection-background-color: #414148;
}
#editor QComboBox { background: rgba(35,35,40,16); border-radius: 16px; }
#editor QComboBox::drop-down { width: 28px; border: none; background: transparent; }
#editor QComboBox::down-arrow { image: none; width: 0; height: 0; }
#editor QLineEdit:focus, #editor QComboBox:focus { border-color: #53535c; }
#editor QComboBox QAbstractItemView {
    color: #202023; background: #fafafd; selection-color: white; selection-background-color: #35353b;
}
"""


def draw_icon(painter, kind, color):
    """Draw the slot glyph on a 24-unit grid without a desktop icon theme."""
    painter.setPen(QPen(color, 1.8, Qt.PenStyle.SolidLine,
                        Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
    if kind == 'Folder':
        path = QPainterPath()
        path.moveTo(2, 8)
        path.lineTo(2, 6)
        path.quadTo(2, 4, 4, 4)
        path.lineTo(9, 4)
        path.lineTo(12, 7)
        path.lineTo(20, 7)
        path.quadTo(22, 7, 22, 9)
        path.lineTo(22, 18)
        path.quadTo(22, 20, 20, 20)
        path.lineTo(4, 20)
        path.quadTo(2, 20, 2, 18)
        path.closeSubpath()
        painter.drawPath(path)
        painter.drawLine(5, 10, 19, 10)
    elif kind == 'App':
        for x in (3, 14):
            for y in (3, 14):
                painter.drawRoundedRect(x, y, 7, 7, 1.4, 1.4)
    elif kind == 'Web':
        painter.drawEllipse(2, 2, 20, 20)
        painter.drawEllipse(8, 2, 8, 20)
        painter.drawLine(2, 12, 22, 12)
    elif kind == 'PlayPause':
        painter.setBrush(color)
        painter.drawPolygon(QPolygon([QPoint(1, 5), QPoint(11, 12), QPoint(1, 19)]))
        for x in (15, 21):
            painter.drawRoundedRect(x, 5, 2, 14, 1, 1)
    elif kind == 'Mute':
        painter.setBrush(color)
        painter.drawPolygon(QPolygon([QPoint(2, 9), QPoint(6, 9), QPoint(11, 5),
                                      QPoint(11, 19), QPoint(6, 15), QPoint(2, 15)]))
        painter.drawLine(16, 9, 22, 15)
        painter.drawLine(16, 15, 22, 9)
    else:
        painter.drawLine(5, 12, 19, 12)
        painter.drawLine(12, 5, 12, 19)


class ActionPicker(QComboBox):
    def paintEvent(self, event):
        super().paintEvent(event)
        # Custom drop-down styling hides the native arrow on some Qt styles.
        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        painter.setPen(QPen(QColor('#333337'), 1.7, Qt.PenStyle.SolidLine,
                            Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
        painter.translate(16 if self.isRightToLeft() else self.width() - 16, self.height() / 2)
        painter.drawPolyline(QPolygon([QPoint(-4, -1), QPoint(0, -5), QPoint(4, -1)]))
        painter.drawPolyline(QPolygon([QPoint(-4, 2), QPoint(0, 6), QPoint(4, 2)]))


class SlotButton(QPushButton):
    kind = None

    def __init__(self):
        super().__init__()
        self.setCheckable(True)
        self.setAutoDefault(False)
        self.setProperty('slot', True)
        self.setSizePolicy(QSizePolicy.Policy.Ignored, QSizePolicy.Policy.Fixed)

    def paintEvent(self, event):
        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        painter.setPen(Qt.PenStyle.NoPen)
        area = self.rect().adjusted(1, 1, -1, -1)
        if self.isChecked() or self.isDown():
            gradient = QLinearGradient(0, 0, 0, self.height())
            gradient.setColorAt(0, QColor('#434346'))
            gradient.setColorAt(1, QColor('#202022'))
            painter.setBrush(gradient)
            ink = QColor('white')
        else:
            if self.underMouse():
                painter.setBrush(QColor(255, 255, 255, 175))
            ink = QColor('#202023' if self.kind else '#64646b')
        if self.hasFocus() and self.window().testAttribute(Qt.WidgetAttribute.WA_KeyboardFocusChange):
            painter.setPen(QPen(QColor('#81818a'), 2))
        painter.drawRoundedRect(area, 17, 17)
        painter.save()
        painter.translate(self.width() / 2 - 10, 13)
        painter.scale(20 / 24, 20 / 24)
        draw_icon(painter, self.kind, ink)
        painter.restore()
        painter.setPen(ink)
        label = self.fontMetrics().elidedText(self.text().replace('&&', '&'),
                                             Qt.TextElideMode.ElideRight, self.width() - 12)
        painter.drawText(0, 37, self.width(), 21, Qt.AlignmentFlag.AlignCenter, label)


def button(text, callback=None, pill=False):
    control = QPushButton(text)
    control.setAutoDefault(False)
    control.setProperty('pill', pill)
    if callback:
        control.clicked.connect(callback)
    return control


class Dashboard(QDialog):
    def __init__(self, path=CONFIG):
        super().__init__()
        self.path = path
        self.items = buttons_for(read_config(path))
        self.original = self.items.copy()
        self.setWindowTitle('AltGlide Dashboard')
        self.setMinimumWidth(590)
        if QApplication.platformName().startswith('wayland'):
            self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground)
        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        editor = QWidget()
        editor.setObjectName('editor')
        editor.setStyleSheet(STYLE)
        layout.addWidget(editor)
        body = QVBoxLayout(editor)
        body.setContentsMargins(30, 22, 30, 18)
        body.setSpacing(0)

        header = QHBoxLayout()
        header.addWidget(QLabel('AltGlide', objectName='title'), 1)
        header.addWidget(button('Reset strip', self.reset))
        body.addLayout(header)
        body.addSpacing(5)
        body.addWidget(QLabel('Hold Alt and slide along the top edge of your touchpad.'))
        body.addSpacing(20)

        tray = QFrame(objectName='tray')
        row = QHBoxLayout(tray)
        row.setContentsMargins(6, 6, 6, 6)
        row.setSpacing(3)
        self.group = QButtonGroup(self)
        for i in range(5):
            slot = SlotButton()
            self.group.addButton(slot, i)
            row.addWidget(slot, 1)
        self.group.idClicked.connect(self.select)
        body.addWidget(tray)
        body.addSpacing(19)

        heading = QHBoxLayout()
        self.heading = QLabel(objectName='heading')
        self.heading.setMinimumHeight(34)
        heading.addWidget(self.heading, 1)
        self.clear = button('Clear slot', self.clear_slot)
        heading.addWidget(self.clear)
        body.addLayout(heading)
        body.addSpacing(10)
        self.pages = QStackedWidget()
        body.addWidget(self.pages, 1)
        self.empty = QWidget()
        self.pages.addWidget(self.empty)
        prompt = QVBoxLayout(self.empty)
        prompt.setContentsMargins(0, 0, 0, 0)
        prompt.setSpacing(18)
        prompt.addWidget(QLabel('Choose what happens when you lift your finger.'))
        choices = QHBoxLayout()
        choices.setSpacing(9)
        self.choices = QButtonGroup(self)
        for i, label in enumerate(ACTIONS.values()):
            option = button(label, pill=True)
            self.choices.addButton(option, i)
            choices.addWidget(option, 1)
        self.choices.idClicked.connect(self.add_action)
        prompt.addLayout(choices)
        prompt.addStretch()

        self.details = QWidget()
        self.pages.addWidget(self.details)
        fields = QGridLayout(self.details)
        fields.setContentsMargins(0, 0, 0, 0)
        fields.setHorizontalSpacing(12)
        fields.setVerticalSpacing(6)
        self.action = ActionPicker()
        self.action.setPlaceholderText('Choose an action')
        self.action.setAccessibleName('Action')
        for kind, label in ACTIONS.items():
            self.action.addItem(label, kind)
        self.name = QLineEdit()
        self.name.setMaxLength(18)
        self.name.setAccessibleName('Button name')
        fields.addWidget(QLabel('Action'), 0, 0)
        fields.addWidget(QLabel('Button name'), 0, 1)
        fields.addWidget(self.action, 1, 0)
        fields.addWidget(self.name, 1, 1)
        self.destination = QLabel()
        self.target = QLineEdit()
        self.target.setAccessibleName('Destination')
        self.browse = button('Browse…', self.pick, pill=True)
        fields.addWidget(self.destination, 2, 0, 1, 2)
        destination = QHBoxLayout()
        destination.setSpacing(10)
        destination.addWidget(self.target, 1)
        destination.addWidget(self.browse)
        fields.addLayout(destination, 3, 0, 1, 2)
        fields.setColumnStretch(0, 1)
        fields.setColumnStretch(1, 1)
        self.hint = QLabel(objectName='hint')
        fields.addWidget(self.hint, 4, 0, 1, 2)
        fields.setRowStretch(5, 1)
        body.addSpacing(14)
        line = QFrame(objectName='divider')
        line.setFixedHeight(1)
        body.addWidget(line)
        body.addSpacing(15)
        footer = QHBoxLayout()
        footer.setSpacing(12)
        footer.addStretch(1)
        footer.addWidget(button('Cancel', self.reject))
        save = button('Save changes', self.save)
        save.setObjectName('save')
        save.setDefault(True)
        footer.addWidget(save)
        body.addLayout(footer)
        self.resize(690, 470)
        self.action.activated.connect(self.choose)
        self.name.textEdited.connect(self.edit)
        self.target.textEdited.connect(self.edit)
        self.select(0)
        self.group.button(0).setFocus()

    def paintEvent(self, event):
        # Tint only the surface. Keep text and controls opaque over busy desktops.
        alpha = 232 if self.testAttribute(Qt.WidgetAttribute.WA_TranslucentBackground) else 255
        pearl = QLinearGradient(0, self.height(), self.width(), 0)
        pearl.setColorAt(0, QColor(221, 232, 250, alpha))
        pearl.setColorAt(.6, QColor(239, 239, 248, alpha))
        pearl.setColorAt(1, QColor(250, 247, 245, alpha))
        painter = QPainter(self)
        painter.fillRect(self.rect(), pearl)

    def add_action(self, index):
        self.choose(index)
        field = self.name if self.target.isHidden() else self.target
        field.setFocus()
        field.selectAll()

    def labels(self):
        for i, item in enumerate(self.items):
            values = editable(item)
            label = values.get('label') or ACTIONS.get(values.get('kind'), 'Empty')
            slot = self.group.button(i)
            slot.kind = values.get('kind')
            slot.setText(label.replace('&', '&&'))
            slot.setToolTip(label)
            slot.setAccessibleName(f'Slot {i+1}, {label}')
            slot.update()

    def select(self, index):
        self.index = index
        self.group.button(index).setChecked(True)
        item = editable(self.items[index])
        kind = item.get('kind')
        self.action.setCurrentIndex(self.action.findData(kind) if kind else -1)
        self.name.setText(item.get('label', ''))
        self.name.setEnabled(bool(item))
        self.pages.setCurrentWidget(self.details if kind else self.empty)
        self.heading.setText(f'Edit slot {index+1}' if kind else f'Add a shortcut to slot {index+1}')
        self.clear.setVisible(bool(item))
        self.destination.setText('Website address' if kind == 'Web' else 'Destination')
        self.target.setText(item.get('target', ''))
        self.target.setPlaceholderText('https://example.org' if kind == 'Web' else 'Choose a full path')
        self.browse.setVisible(kind in ('Folder', 'App'))
        self.destination.setVisible(kind in ('Folder', 'App', 'Web'))
        self.target.setVisible(kind in ('Folder', 'App', 'Web'))
        self.hint.setText({
            None: '',
            'App': 'Choose an executable or trusted .desktop launcher.',
            'Folder': 'Choose a folder to open in the file manager.',
            'Web': 'Use a full https:// or http:// address.',
            'Mute': 'Toggle system audio.',
            'PlayPause': 'Play or pause the current media session.'
        }[kind])
        self.labels()

    def choose(self, index):
        kind = self.action.itemData(index)
        old = editable(self.items[self.index])
        if not kind or kind == old.get('kind'):
            return
        label = old.get('label')
        if not label or label in ACTIONS.values():
            label = ACTIONS[kind]
        self.items[self.index] = dict(kind=kind, label=label, target='')
        self.select(self.index)

    def edit(self):
        kind = self.action.currentData()
        if not kind:
            return
        previous = editable(self.items[self.index])
        item = dict(kind=kind, label=self.name.text().strip(), target=self.target.text().strip())
        if previous.get('args') and item['target'] == previous['target']:
            item['args'] = previous['args']
        self.items[self.index] = item
        self.labels()

    def pick(self):
        folder = self.action.currentData() == 'Folder'
        if folder:
            path = QFileDialog.getExistingDirectory(self, 'Choose a folder', self.target.text())
        else:
            path, _ = QFileDialog.getOpenFileName(self, 'Choose an app', '/usr/share/applications',
                                                  'Application launchers (*.desktop);;Executables (*)')
        if path:
            self.target.setText(path)
            if self.name.text() in ('App', 'Folder'):
                label = Path(path).stem if path.endswith('.desktop') and not folder else Path(path).name
                if label:
                    self.name.setText(label[:18])
            self.edit()

    def clear_slot(self):
        self.items[self.index] = None
        self.select(self.index)

    def reset(self):
        self.items = list(DEFAULTS)
        self.select(0)

    def save(self):
        for i, item in enumerate(self.items):
            if item != self.original[i] and (error := validate(item)):
                self.select(i)
                QMessageBox.warning(self, f'Check slot {i+1}', error)
                return
        try:
            save_buttons(self.path, self.items)
        except (OSError, ValueError) as exc:
            QMessageBox.warning(self, 'Could not save shortcuts', str(exc))
            return
        self.accept()


if __name__ == '__main__':
    app = QApplication(sys.argv)
    app.setApplicationDisplayName('AltGlide Dashboard')
    try:
        window = Dashboard()
    except (OSError, ValueError) as exc:
        QMessageBox.warning(None, 'Cannot read shortcuts', f'{CONFIG}\n{exc}\nYour settings were left unchanged.')
        sys.exit(1)
    window.show()
    sys.exit(app.exec())
