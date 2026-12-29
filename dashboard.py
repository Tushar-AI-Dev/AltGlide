#!/usr/bin/python3 -I
"""AltGlide shortcut dashboard. Runs as the current desktop user."""
from pathlib import Path
import sys

from PyQt6.QtCore import Qt
from PyQt6.QtWidgets import (QApplication, QButtonGroup, QComboBox, QDialog,
                             QFileDialog, QGridLayout, QHBoxLayout, QLabel,
                             QLineEdit, QMessageBox, QPushButton, QVBoxLayout)

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shortcuts import ACTIONS, CONFIG, DEFAULTS, buttons_for, editable, read_config, save_buttons, validate


class Dashboard(QDialog):
    def __init__(self, path=CONFIG):
        super().__init__()
        self.path = path
        self.items = buttons_for(read_config(path))
        self.original = self.items.copy()
        self.setWindowTitle('AltGlide Dashboard')
        self.setMinimumWidth(650)
        layout = QVBoxLayout(self)
        layout.setContentsMargins(24, 20, 24, 20)
        layout.setSpacing(14)

        header = QHBoxLayout()
        title = QLabel('Customize your strip')
        title.setStyleSheet('font-size: 21px; font-weight: bold;')
        header.addWidget(title, 1)
        reset = QPushButton('Reset strip')
        reset.clicked.connect(self.reset)
        header.addWidget(reset)
        layout.addLayout(header)
        layout.addWidget(QLabel('Select a slot and choose its action. Empty slots do nothing.'))

        row = QHBoxLayout()
        self.group = QButtonGroup(self)
        for i in range(5):
            button = QPushButton()
            button.setCheckable(True)
            button.setMinimumHeight(68)
            button.setStyleSheet("""
                QPushButton { border-radius: 10px; background: #273043; color: white; padding: 6px; }
                QPushButton:hover { background: #41526f; }
                QPushButton:checked { background: #0066bc; }
                QPushButton:focus { border: 2px solid #7bc4ff; }
            """)
            self.group.addButton(button, i)
            row.addWidget(button, 1)
        self.group.idClicked.connect(self.select)
        layout.addLayout(row)

        fields = QGridLayout()
        fields.setHorizontalSpacing(12)
        fields.setVerticalSpacing(7)
        self.action = QComboBox()
        self.action.setPlaceholderText('Choose an action')
        self.action.setAccessibleName('Action')
        for kind, label in ACTIONS.items():
            self.action.addItem(label, kind)
        self.name = QLineEdit()
        self.name.setMaxLength(18)
        self.name.setAccessibleName('Button name')
        fields.addWidget(QLabel('Action'), 0, 0)
        fields.addWidget(QLabel('Button name'), 0, 1, 1, 2)
        fields.addWidget(self.action, 1, 0)
        fields.addWidget(self.name, 1, 1, 1, 2)
        self.destination = QLabel()
        self.target = QLineEdit()
        self.target.setAccessibleName('Destination')
        self.browse = QPushButton('Browse…')
        fields.addWidget(self.destination, 2, 0, 1, 3)
        fields.addWidget(self.target, 3, 0, 1, 2)
        fields.addWidget(self.browse, 3, 2)
        fields.setColumnStretch(0, 5)
        fields.setColumnStretch(1, 4)
        layout.addLayout(fields)
        self.hint = QLabel()
        self.hint.setWordWrap(True)
        self.hint.setMinimumHeight(34)
        layout.addWidget(self.hint)
        layout.addStretch(1)

        footer = QHBoxLayout()
        self.clear = QPushButton('Clear slot')
        self.clear.clicked.connect(self.clear_slot)
        footer.addWidget(self.clear)
        footer.addStretch(1)
        cancel = QPushButton('Cancel')
        cancel.clicked.connect(self.reject)
        footer.addWidget(cancel)
        save = QPushButton('Save changes')
        save.setDefault(True)
        save.clicked.connect(self.save)
        footer.addWidget(save)
        layout.addLayout(footer)
        self.resize(710, 420)
        self.action.activated.connect(self.choose)
        self.name.textEdited.connect(self.edit)
        self.target.textEdited.connect(self.edit)
        self.browse.clicked.connect(self.pick)
        self.select(0)

    def labels(self):
        for i, item in enumerate(self.items):
            label = editable(item).get('label') or 'Empty'
            button = self.group.button(i)
            text = button.fontMetrics().elidedText(label, Qt.TextElideMode.ElideRight, 100)
            button.setText(f'{i+1}\n' + text.replace('&', '&&'))
            button.setAccessibleName(f'Slot {i+1}, {label}')

    def select(self, index):
        self.index = index
        self.group.button(index).setChecked(True)
        item = editable(self.items[index])
        kind = item.get('kind')
        self.action.setCurrentIndex(self.action.findData(kind) if kind else -1)
        self.name.setText(item.get('label', ''))
        self.name.setEnabled(bool(item))
        self.clear.setEnabled(bool(item))
        self.destination.setText('Website address' if kind == 'Web' else 'Destination')
        self.target.setText(item.get('target', ''))
        self.target.setPlaceholderText('https://example.org' if kind == 'Web' else 'Choose a full path')
        self.browse.setVisible(kind in ('Folder', 'App'))
        self.destination.setVisible(kind in ('Folder', 'App', 'Web'))
        self.target.setVisible(kind in ('Folder', 'App', 'Web'))
        self.hint.setText({
            None: 'Choose an action to set up this slot, or leave it empty.',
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
