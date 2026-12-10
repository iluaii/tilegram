#include <QRegularExpression>
#include <QSet>
#include "tilegram/shell.h"
#include "tilegram/workspace.h"

#include <QtWidgets>

using Tilegram::Shell;
using Tilegram::Workspace;

namespace {

struct Demo {
	QString name;
	int folder = 0;
	int unread = 0;
	bool pinned = false;
	QStringList messages;
};

const QList<Demo> &Chats() {
	static const QList<Demo> chats{
		{ "Tilegram", 1, 0, true, { "Splits work", "Alt+Q closes a pane" } },
		{ "Mira", 2, 3, true, { "Hi!", "Have you seen the new tray?", "Send a screenshot" } },
		{ "References", 1, 0, true, { "hyprland.org", "quickshell.org" } },
		{ "Team", 1, 12, false, { "Call at 18:00", "Who takes QML?" } },
		{ "Alex", 2, 0, false, { "Ok, will check tonight" } },
		{ "Design", 1, 1, false, { "New folder icons", "Keep the tray bevel?" } },
		{ "Void news", 0, 40, false, { "qt6 6.11.2", "tomlplusplus 3.4.0" } },
		{ "Mom", 2, 0, false, { "Call me when you are free" } },
		{ "Music", 0, 0, false, { "The new album is out" } },
		{ "Movies", 2, 2, false, { "Saturday?" } },
		{ "Linux chat", 0, 99, false, { "Who is on Wayland?", "Everyone" } },
		{ "Notes", 0, 0, false, { "Buy coffee" } },
		{ "Weather bot", 0, 1, false, { "+3°, rain" } },
	};
	return chats;
}

std::optional<QColor> ThemeColor(const QString &name) {
	static const QHash<QString, QColor> colors{
		{ "windowBg", QColor("#17212b") },
		{ "windowBgOver", QColor("#232e3c") },
		{ "windowBgActive", QColor("#5288c1") },
		{ "windowFg", QColor("#f5f5f5") },
		{ "windowSubTextFg", QColor("#708499") },
		{ "windowActiveTextFg", QColor("#6ab3f3") },
		{ "activeButtonBg", QColor("#5288c1") },
		{ "activeButtonFg", QColor("#ffffff") },
		{ "dialogsBg", QColor("#17212b") },
		{ "dialogsBgActive", QColor("#2b5278") },
		{ "dialogsUnreadBg", QColor("#3e6a99") },
		{ "dialogsUnreadBgMuted", QColor("#3b4754") },
		{ "historyComposeAreaBg", QColor("#17212b") },
		{ "shadowFg", QColor(0, 0, 0, 40) },
		{ "attentionButtonFg", QColor("#ec3942") },
		{ "boxBg", QColor("#17212b") },
		{ "menuBg", QColor("#232e3c") },
	};
	if (const auto i = colors.find(name); i != colors.end()) {
		return *i;
	}
	// Any other color Telegram's theme has: the preview only knows the
	// names (from lib_ui's colors.palette next to this folder), so it shows
	// a neutral gray instead of rejecting what the client accepts.
	static const auto names = [] {
		auto result = QSet<QString>();
		auto file = QFile(QStringLiteral(TILEGRAM_PALETTE_FILE));
		if (file.open(QIODevice::ReadOnly)) {
			static const auto line = QRegularExpression("^([A-Za-z][A-Za-z0-9_]*):");
			while (!file.atEnd()) {
				const auto match = line.match(QString::fromUtf8(file.readLine()));
				if (match.hasMatch()) {
					result.insert(match.captured(1));
				}
			}
		}
		return result;
	}();
	if (names.contains(name)) {
		return QColor("#7f7f7f");
	}
	return std::nullopt;
}

QImage Avatar(int id, int size) {
	auto image = QImage(size, size, QImage::Format_ARGB32_Premultiplied);
	image.fill(Qt::transparent);
	const auto &chat = Chats().at(id - 1);
	auto painter = QPainter(&image);
	painter.setRenderHint(QPainter::Antialiasing);
	painter.setPen(Qt::NoPen);
	painter.setBrush(QColor::fromHsv((id * 47) % 360, 120, 200));
	painter.drawEllipse(image.rect());
	painter.setPen(Qt::white);
	auto font = painter.font();
	font.setPixelSize(size / 2);
	font.setBold(true);
	painter.setFont(font);
	painter.drawText(image.rect(), Qt::AlignCenter, chat.name.left(1));
	return image;
}

class Preview final : public QWidget {
public:
	Preview(const QString &config, const QString &bundled)
	: _config(config)
	, _shell(new Shell(this, config, bundled))
	, _editor(new QPlainTextEdit(this))
	, _workspace(new Workspace(this, _editor)) {
		setAttribute(Qt::WA_TranslucentBackground);
		setWindowTitle("Tilegram · preview");
		resize(1000, 640);
		_editor->setFrameShape(QFrame::NoFrame);
		_editor->hide();
		_workspace->hide();

		_shell->theme = ThemeColor;
		_shell->avatar = [](const QString &id, int size) {
			const auto value = id.toInt();
			return (value > 0 && value <= Chats().size()) ? Avatar(value, size) : QImage();
		};
		_shell->setSelf({
			{ "id", "1" },
			{ "name", "You" },
			{ "avatar", "image://tilegram/1/self" },
		});
		_messages.setInterval(4000);
		connect(&_messages, &QTimer::timeout, this, [this] {
			const auto index = 1 + (_messageIndex++ % (Chats().size() - 1));
			const auto &chat = Chats().at(index);
			_shell->pushMessage({
				{ "chat", QString::number(index + 1) },
				{ "name", chat.name },
				{ "from", chat.name },
				{ "text", chat.messages.value(_messageIndex % chat.messages.size()) },
				{ "time", QDateTime::currentDateTime() },
				{ "muted", false },
				{ "kind", "user" },
			});
			// A toast like one from a real notification: the style shows at once.
			const auto key = QString::number(_messageIndex);
			(void)_shell->pushToast({
				{ "key", key },
				{ "chat", QString::number(index + 1) },
				{ "title", chat.name },
				{ "text", chat.messages.value(_messageIndex % chat.messages.size()) },
				{ "avatar", QString("image://tilegram/%1/t%2").arg(index + 1).arg(key) },
				{ "canReply", true },
				{ "canRead", true },
				{ "reactions", QStringList{ "👍", "❤", "🔥" } },
			});
		});
		_messages.start(800);
		connect(&_messages, &QTimer::timeout, this, [this] { _messages.setInterval(4000); });
		_workspace->open = [this](quint64 id) {
			if (Tilegram::Workspace::IsWidget(id)) {
				_workspace->focusWidget(id);
			} else if (id && int(id) == _active) {
				_workspace->focusWidget(0);
			} else {
				open(int(id));
			}
		};
		_workspace->focusChat = [this] { if (_active) _editor->setFocus(); };
		_workspace->createChat = [this](quint64 id, QWidget *parent) -> QWidget* {
			if (Tilegram::Workspace::IsWidget(id)) {
				return _shell->createWidget(_widgets.value(id), parent);
			}
			const auto &chat = Chats().at(int(id) - 1);
			const auto label = new QLabel(chat.name + "\n\n" + chat.messages.join("\n"), parent);
			label->setAlignment(Qt::AlignLeft | Qt::AlignBottom);
			label->setMargin(12);
			label->setWordWrap(true);
			label->setStyleSheet("color: #f1e7d9;");
			return label;
		};
		_workspace->placeEditor = [this](QRect rect) { _editor->setGeometry(rect); };
		_workspace->pendingChanged = [this](const QString &mode) { _shell->setPendingOpen(mode); };
		_workspace->changed = [this] {
			auto tiles = _workspace->tiles();
			for (auto &tile : tiles) {
				auto map = tile.toMap();
				const auto id = map["id"].toString().toULongLong();
				map["name"] = Tilegram::Workspace::IsWidget(id)
					? _widgets.value(id)
					: Chats().at(int(id) - 1).name;
				tile = map;
			}
			_shell->setTiles(tiles);
		};

		connect(_shell, &Shell::configChanged, this, [this] { apply(); });
		connect(_shell, &Shell::workspaceChanged, this, [this] {
			_workspace->setGeometry(_shell->workspace());
		});
		connect(_shell, &Shell::command, this, [this](const QString &name, const QStringList &args) {
			handle(name, args);
		});
		publish();
	}

protected:
	void resizeEvent(QResizeEvent *) override {
		_shell->setGeometry(rect());
	}

private:
	void apply() {
		const auto config = _shell->config();
		_workspace->configure(config);
		const auto chat = config["chat"].toMap();
		const auto palette = config["palette"].toMap();
		_editor->setStyleSheet(QString("QPlainTextEdit { background: %1; color: %2; padding: 8px; }")
			.arg(QColor(chat["background"].toString()).name(QColor::HexArgb),
				palette["text"].toString()));
		_workspace->setGeometry(_shell->workspace());
		_workspace->lower();
		_shell->lower();
		if (!_active) {
			open(1);
		}
	}

	void handle(const QString &name, const QStringList &args) {
		if (name == "open") {
			const auto id = args.front().toInt();
			if (id <= 0 || id > Chats().size()) return;
			if (args.size() > 1 && _active) _workspace->openNext(args[1] == "split");
			open(id);
		} else if (name == "folder") {
			_folder = args.front().toInt();
			publish();
		} else if (name == "settings") {
			QDesktopServices::openUrl(QUrl::fromLocalFile(_config));
		} else if (name == "widget") {
			const auto id = Tilegram::Workspace::WidgetId(args.front());
			_widgets.insert(id, args.front());
			if (_workspace->focusedWidget() == id) {
				_workspace->closeActive();
			} else {
				_workspace->openWidget(id);
			}
			_workspace->setVisible(_active || _workspace->hasWidgets());
		} else if (name == "chat_list") {
			QMessageBox::information(this, "Tilegram", "In the client this opens the full chat list and search.");
		} else if (name == "desk" || name == "move_to_desk") {
			// As in the client: leaving an empty desk must work too.
			_workspace->command(name, args);
		} else if (_workspace->isVisible()) {
			_workspace->command(name, args);
		}
	}

	void open(int id) {
		if (_active) {
			_drafts[_active] = _editor->toPlainText();
		}
		_active = id;
		_editor->setVisible(id != 0);
		_workspace->setVisible(id != 0 || _workspace->hasWidgets());
		_workspace->select(id);
		if (id) {
			_editor->setPlainText(_drafts.value(id));
			_editor->setPlaceholderText("Draft for \"" + Chats().at(id - 1).name + "\"…");
			_editor->setFocus();
		}
		publish();
	}

	void publish() {
		QVariantList rows;
		const auto add = [&](bool pinned) {
			for (auto i = 0; i != Chats().size(); ++i) {
				const auto &chat = Chats()[i];
				if (chat.pinned != pinned || (_folder && chat.folder != _folder)) continue;
				const auto id = QString::number(i + 1);
				rows.push_back(QVariantMap{
					{ "id", id },
					{ "name", chat.name },
					{ "avatar", "image://tilegram/" + id + "/0" },
					{ "unread", (i + 1 == _active) ? 0 : chat.unread },
					{ "active", i + 1 == _active },
					{ "pinned", pinned },
					{ "last", chat.messages.last() },
					{ "time", QDateTime::currentDateTime().addSecs(-i * 1700) },
					{ "muted", chat.unread > 30 },
					{ "kind", chat.unread > 30 ? "channel" : "user" },
					{ "online", i % 3 == 1 },
				});
			}
		};
		add(true);
		add(false);
		_shell->setChats(rows);
		QVariantList folders;
		const QStringList names{ "All chats", "Work", "Personal" };
		for (auto i = 0; i != names.size(); ++i) {
			folders.push_back(QVariantMap{
				{ "id", i }, { "name", names[i] }, { "active", i == _folder },
			});
		}
		_shell->setFolders(folders);
	}

	QString _config;
	Shell *_shell = nullptr;
	QPlainTextEdit *_editor = nullptr;
	Workspace *_workspace = nullptr;
	QHash<int, QString> _drafts;
	int _active = 0;
	QHash<quint64, QString> _widgets;
	int _folder = 0;
	QTimer _messages;
	int _messageIndex = 0;
};

} // namespace

int main(int argc, char **argv) {
	QApplication app(argc, argv);
	const auto bundled = QFileInfo(QString::fromLocal8Bit(argv[0])).absolutePath();
	const auto directory = argc > 1
		? QFileInfo(QString::fromLocal8Bit(argv[1])).absoluteFilePath()
		: QDir(qEnvironmentVariable("XDG_CONFIG_HOME", QDir::homePath() + "/.config")).filePath("tilegram");
	QDir().mkpath(directory);
	const auto customization = qEnvironmentVariable("TILEGRAM_CUSTOMIZATION", bundled);
	Preview window(directory, customization);
	window.show();
	if (qEnvironmentVariableIsSet("TILEGRAM_PREVIEW_POS")) {
		const auto xy = qEnvironmentVariable("TILEGRAM_PREVIEW_POS").split(",");
		window.move(xy.value(0).toInt(), xy.value(1).toInt());
	}
	if (const auto shot = qEnvironmentVariable("TILEGRAM_PREVIEW_SCREENSHOT"); !shot.isEmpty()) {
		const auto commands = qEnvironmentVariable("TILEGRAM_PREVIEW_COMMANDS").split(';', Qt::SkipEmptyParts);
		// "wait 300" between commands is a pause so animations finish.
		auto wait = qEnvironmentVariableIntValue("TILEGRAM_PREVIEW_DELAY") + 500;
		for (const auto &command : commands) {
			const auto parts = command.simplified().split(' ');
			if (parts.size() == 2 && parts[0] == "wait") {
				wait += parts[1].toInt();
				continue;
			}
			QTimer::singleShot(wait, &window, [&window, command, parts] {
				// "wheel X Y DELTA": a mouse wheel step at a window point.
				if (parts.size() == 4 && parts[0] == "wheel") {
					const auto point = QPoint(parts[1].toInt(), parts[2].toInt());
					auto target = window.childAt(point);
					if (!target) {
						target = &window;
					}
					const auto local = QPointF(target->mapFrom(&window, point));
					auto event = QWheelEvent(
						local,
						QPointF(window.mapToGlobal(point)),
						QPoint(),
						QPoint(0, parts[3].toInt()),
						Qt::NoButton,
						Qt::NoModifier,
						Qt::NoScrollPhase,
						false);
					QCoreApplication::sendEvent(target, &event);
					return;
				}
				window.findChild<Shell*>()->dispatch(command);
			});
		}
		// TILEGRAM_PREVIEW_SETTLE: how long to wait after the commands, e.g. until
		// a widget gathers data for its graphs.
		const auto settle = qEnvironmentVariableIsSet("TILEGRAM_PREVIEW_SETTLE")
			? qEnvironmentVariableIntValue("TILEGRAM_PREVIEW_SETTLE")
			: 1000;
		QTimer::singleShot(wait + settle, &window, [&window, shot] {
			window.grab().save(shot);
			QApplication::quit();
		});
	}
	return app.exec();
}
