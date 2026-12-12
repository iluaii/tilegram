#include "tilegram/shell.h"
#include "tilegram/workspace.h"
#include "tilegram/system_stats.h"
#include "tilegram/widget_types.h"
#include "tilegram/recolor.h"

#include <QAbstractItemModel>
#include <QDir>
#include <QFile>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWidget>
#include <QApplication>
#include <QKeyEvent>
#include <QLabel>
#include <QLineEdit>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QCryptographicHash>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QTcpServer>
#include <QTcpSocket>
#ifdef Q_OS_LINUX
#include <QDBusConnection>
#endif

namespace {

QVariantMap Chat(int i, int unread = 0, int revision = 0) {
	const auto id = QString::number(i + 1);
	return {
		{ "id", id },
		{ "name", id },
		{ "unread", unread },
		{ "avatar", QString("image://tilegram/%1/%2").arg(id).arg(revision) },
		{ "pinned", i < 3 },
		{ "active", i == 0 },
	};
}

} // namespace

class ShellTest final : public QObject {
	Q_OBJECT

private Q_SLOTS:
	void modularTray() {
		QTemporaryDir config;
		QFile theme(QDir::current().filePath("themes/modular-sidebar.toml"));
		QVERIFY(theme.open(QIODevice::ReadOnly));
		QFile file(config.filePath("config.toml"));
		QVERIFY(file.open(QIODevice::WriteOnly));
		auto initialTheme = theme.readAll();
		initialTheme.replace("size = 240", "size = 120");
		initialTheme.replace("[tray.blocks.status]", "[tray.blocks.status]\nmin_width = 300");
		initialTheme.replace("[tray.blocks.controls]", "[tray.blocks.controls]\nmargin = 3");
		file.write(initialTheme);
		file.write("\n[background]\nwidgets = []\n");
		file.close();
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		auto avatarRequests = 0;
		shell.avatar = [&](const QString &, int size) {
			++avatarRequests;
			QImage image(size, size, QImage::Format_ARGB32);
			image.fill(Qt::green);
			return image;
		};
		shell.resize(900, 400);
		shell.show();
		QTRY_VERIFY(shell.ready());
		QVariantList chats;
		for (auto i = 0; i != 2000; ++i) {
			auto chat = Chat(i);
			chat["avatar"] = QString("image://tilegram/%1/modular").arg(i + 1);
			chats.push_back(chat);
		}
		shell.setChats(chats);
		shell.setFolders({ QVariantMap{ { "id", 0 }, { "name", "All" } },
			QVariantMap{ { "id", 1 }, { "name", "Work" } } });
		const auto view = shell.findChild<QQuickWidget*>();
		QVERIFY(view);
		const auto api = view->rootContext()->contextProperty("tilegram").value<QObject*>();
		QVERIFY(api);
		QAbstractItemModel *chatModel = nullptr;
		QVERIFY(QMetaObject::invokeMethod(api, "trayBlockModel", Q_RETURN_ARG(QAbstractItemModel*, chatModel),
			Q_ARG(QString, QString("chats"))));
		QVERIFY(chatModel);
		QCOMPARE(chatModel->rowCount(), 1997);
		QSignalSpy changed(chatModel, &QAbstractItemModel::dataChanged);
		shell.updateChats({ { 20, Chat(20, 7) } });
		QCOMPARE(changed.size(), 1);
		QAbstractItemModel *folderModel = nullptr;
		QVERIFY(QMetaObject::invokeMethod(api, "trayBlockModel", Q_RETURN_ARG(QAbstractItemModel*, folderModel),
			Q_ARG(QString, QString("folders"))));
		QCOMPARE(folderModel->rowCount(), 2);
		QSignalSpy commands(&shell, &Tilegram::Shell::command);
		shell.dispatch("folder 1");
		QVERIFY(!api->property("folderMode").toBool());
		QCOMPARE(commands.size(), 1);
		QCOMPARE(commands.front().front().toString(), QString("folder"));
		const auto root = view->rootObject();
		const auto descendants = [](QQuickItem *parent, const QString &name) {
			QList<QQuickItem*> found, pending{ parent };
			while (!pending.isEmpty()) {
				const auto item = pending.takeFirst();
				if (item->objectName() == name) found.push_back(item);
				pending.append(item->childItems());
			}
			return found;
		};
		QTRY_VERIFY(!descendants(root, "trayBlock_controls").isEmpty());
		const auto controls = descendants(root, "trayBlock_controls").front();
		const auto list = descendants(root, "trayBlock_chats").value(0);
		const auto folders = descendants(root, "trayBlock_folders").value(0);
		QVERIFY(list);
		QVERIFY(folders);
		QTRY_VERIFY(controls->height() > 0);
		const auto scrollList = descendants(list, "trayBlockList").value(0);
		QVERIFY(scrollList);
		QTRY_VERIFY(scrollList->property("contentHeight").toReal() > scrollList->height());
		QVERIFY(controls->mapToItem(root, QPointF()).y() + controls->height() <= root->height());
		QTRY_VERIFY(list->mapToItem(root, QPointF()).y() + list->height()
			<= controls->mapToItem(root, QPointF()).y());
		const auto narrowTray = root->findChild<QQuickItem*>("tray");
		QVERIFY(narrowTray);
		QTRY_COMPARE(narrowTray->width(), 120.0);
		for (const auto &name : { "folders", "pinned", "chats", "status", "controls" }) {
			const auto block = descendants(narrowTray, QString("trayBlock_") + name).value(0);
			QVERIFY(block);
			QTRY_VERIFY(block->mapToItem(narrowTray, QPointF()).x() >= 0
				&& block->mapToItem(narrowTray, QPointF()).x() + block->width() <= narrowTray->width() + 0.5);
		}
		const auto cells = descendants(controls, "trayCell");
		QCOMPARE(cells.size(), 4);
		for (const auto cell : cells) {
			QTRY_VERIFY(cell->mapToItem(controls, QPointF()).x() >= controls->property("padding").toReal() - 0.5
				&& cell->mapToItem(controls, QPointF()).x() + cell->width()
					<= controls->width() - controls->property("padding").toReal() + 0.5);
		}
		QVERIFY(qAbs(cells[0]->mapToItem(controls, QPointF()).y() - cells[3]->mapToItem(controls, QPointF()).y()) < 1);
		const auto visibleCells = descendants(list, "trayCell");
		QVERIFY(visibleCells.size() < 50);
		QVERIFY(avatarRequests < 50);
		QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
		QVERIFY(theme.seek(0));
		auto updated = theme.readAll();
		updated.replace("start = [\"folders\", \"pinned\"]", "start = [\"pinned\", \"folders\"]");
		updated.replace("items = [\"list\", \"theme\", \"settings\", \"mode\"]\norientation = \"row\"",
			"items = [\"list\", \"theme\", \"settings\", \"mode\"]\norientation = \"grid\"\ncolumns = 2");
		file.write(updated);
		file.write("\n[tray.autohide]\nenabled = true\nanimation = \"none\"\n"
			"[background]\nwidgets = []\n");
		file.close();
		shell.reload();
		QTRY_COMPARE(api->property("config").toMap()["tray"].toMap()["layout"].toMap()["start"].toStringList().front(), QString("pinned"));
		QAbstractItemModel *sameModel = nullptr;
		QVERIFY(QMetaObject::invokeMethod(api, "trayBlockModel", Q_RETURN_ARG(QAbstractItemModel*, sameModel),
			Q_ARG(QString, QString("chats"))));
		QCOMPARE(sameModel, chatModel);
		shell.dispatch("tray_toggle");
		const auto layer = root->findChild<QQuickItem*>("autohideTrayLayer");
		QVERIFY(layer);
		QTRY_VERIFY(layer->isVisible());
		const auto trayItem = root->findChild<QQuickItem*>("tray");
		QVERIFY(trayItem);
		QTRY_VERIFY(!descendants(trayItem, "trayBlock_controls").isEmpty());
		const auto gridControls = descendants(trayItem, "trayBlock_controls").front();
		QTRY_COMPARE(descendants(gridControls, "trayCell").size(), 4);
		const auto gridCells = descendants(gridControls, "trayCell");
		QTRY_VERIFY(gridCells[2]->mapToItem(gridControls, QPointF()).y()
			> gridCells[0]->mapToItem(gridControls, QPointF()).y());
	}

	void trayUpdates() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		{
			// The background monitor's red graph would confuse the dot search.
			QFile file(QDir(config.path()).filePath("config.toml"));
			QVERIFY(file.open(QIODevice::WriteOnly));
			file.write("[background]\nwidgets = []\n");
		}
		QStringList avatarRequests;
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		shell.avatar = [&](const QString &id, int size) {
			avatarRequests.push_back(id);
			QImage image(size, size, QImage::Format_ARGB32);
			image.fill(Qt::green);
			return image;
		};
		QSignalSpy configured(&shell, &Tilegram::Shell::configChanged);
		QTRY_COMPARE(configured.size(), 1);
		QVERIFY(shell.ready());

		QVariantList chats;
		for (auto i = 0; i < 2000; ++i) {
			chats.push_back(Chat(i));
		}
		shell.setChats(chats);
		shell.resize(900, 300);
		shell.show();
		QTRY_COMPARE(avatarRequests.size(), 10);
		avatarRequests.clear();

		const auto view = shell.findChild<QQuickWidget*>();
		QVERIFY(view);
		const auto api = view->rootContext()->contextProperty("tilegram").value<QObject*>();
		QVERIFY(api);
		const auto tray = api->property("trayModel").value<QAbstractItemModel*>();
		QVERIFY(tray);
		QSignalSpy resets(tray, &QAbstractItemModel::modelReset);
		QSignalSpy changed(tray, &QAbstractItemModel::dataChanged);

		const auto changeUnread = [&](int index) {
			for (int count = 1; count <= 100; ++count) {
				shell.updateChats({ { index, Chat(index, count) } });
				QCoreApplication::processEvents();
			}
		};
		changeUnread(42);
		QCOMPARE(changed.size(), 0);
		changeUnread(2);
		QCOMPARE(changed.size(), 100);
		QCOMPARE(resets.size(), 0);
		QVERIFY(avatarRequests.isEmpty());

		const auto hasUnreadDot = [&] {
			const auto image = view->grabFramebuffer();
			const QColor red("#f7768e");
			for (auto y = 0; y < image.height(); ++y) {
				for (auto x = 0; x < image.width(); ++x) {
					if (image.pixelColor(x, y) == red) return true;
				}
			}
			return false;
		};
		QTRY_VERIFY(hasUnreadDot());
		shell.updateChats({ { 2, Chat(2, 0) } });
		QTRY_VERIFY(!hasUnreadDot());

		shell.updateChats({ { 2, Chat(2, 0, 1) } });
		QTRY_COMPARE(avatarRequests, QStringList{ "3" });

		QSignalSpy commands(&shell, &Tilegram::Shell::command);
		shell.dispatch("tray_slot 3");
		QCOMPARE(commands.size(), 1);
		QCOMPARE(commands[0][0].toString(), QString("open"));
		QCOMPARE(commands[0][1].toStringList(), (QStringList{ "3", "toggle" }));
		shell.dispatch("focus l");
		QCOMPARE(commands.size(), 2);
		shell.dispatch("focus nowhere");
		QCOMPARE(commands.size(), 2);

		// The first press only shows the selection ring, the rest move it.
		shell.dispatch("tray_next");
		for (auto i = 0; i < 12; ++i) {
			shell.dispatch("tray_next");
		}
		const auto firstOf = [&](const QString &kind) {
			for (auto i = 0; i != tray->rowCount(); ++i) {
				const auto entry = tray->data(tray->index(i, 0), Qt::UserRole).toMap();
				if (entry.value("kind").toString() == kind) return entry;
			}
			return QVariantMap();
		};
		auto first = firstOf("chat");
		QCOMPARE(first.value("item").toMap().value("id").toString(), QString("6"));
		QCOMPARE(first.value("item").toMap().value("slot").toInt(), 1);

		// tray_scroll moves the catch zone, the selection stays inside.
		shell.dispatch("tray_scroll prev");
		shell.dispatch("tray_scroll prev");
		first = firstOf("chat");
		QCOMPARE(first.value("item").toMap().value("id").toString(), QString("4"));
		QCOMPARE(first.value("item").toMap().value("slot").toInt(), 1);
		shell.dispatch("tray_scroll next");
		shell.dispatch("tray_scroll next");
		QCOMPARE(firstOf("chat").value("item").toMap().value("id").toString(), QString("6"));
		shell.dispatch("tray_scroll sideways");
		QCOMPARE(firstOf("chat").value("item").toMap().value("id").toString(), QString("6"));
		// Stops at the end of the list: the last ten of 2000 chats (ids 1991…2000).
		for (auto i = 0; i < 2100; ++i) {
			shell.dispatch("tray_scroll next");
		}
		QCOMPARE(firstOf("chat").value("item").toMap().value("id").toString(), QString("1991"));
		for (auto i = 0; i < 2100; ++i) {
			shell.dispatch("tray_scroll prev");
		}

		QVariantList folders;
		for (auto i = 0; i < 12; ++i) {
			folders.push_back(QVariantMap{
				{ "id", i }, { "name", QString::number(i) }, { "active", i == 0 },
			});
		}
		shell.setFolders(folders);
		shell.dispatch("tray_mode");
		QVERIFY(api->property("folderMode").toBool());
		for (auto i = 0; i < 11; ++i) {
			shell.dispatch("tray_next");
		}
		first = firstOf("folder");
		QVERIFY(!first.isEmpty());
		QCOMPARE(first.value("item").toMap().value("id").toInt(), 2);
		shell.dispatch("tray_slot 0");
		QCOMPARE(commands.last()[0].toString(), QString("folder"));
		QCOMPARE(commands.last()[1].toStringList(), QStringList{ "11" });
		QVERIFY(!api->property("folderMode").toBool());
	}

	void trayBlockKeepsWidgets() {
		QTemporaryDir config;
		QFile file(config.filePath("config.toml"));
		QVERIFY(file.open(QIODevice::WriteOnly));
		file.write("[tray]\nedge = \"left\"\nsidebar = true\ncompact = false\n"
			"[tray.layout]\nstart = [\"mixed\"]\n"
			"[tray.blocks.mixed]\nitems = [\"pinned\", \"widget:clock\", \"chats\"]\n"
			"orientation = \"column\"\n[background]\nwidgets = []\n");
		file.close();
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		shell.resize(800, 500);
		shell.show();
		QTRY_VERIFY(shell.ready());
		shell.setChats({ Chat(0), Chat(1), Chat(3), Chat(4) });
		const auto view = shell.findChild<QQuickWidget*>();
		QVERIFY(view && view->rootObject());
		const auto findWidget = [view] {
			QList<QQuickItem*> pending{ view->rootObject() };
			while (!pending.isEmpty()) {
				const auto item = pending.takeFirst();
				if (item->objectName() == "trayWidget_clock") return item;
				pending.append(item->childItems());
			}
			return static_cast<QQuickItem*>(nullptr);
		};
		QTRY_VERIFY(findWidget());
		QPointer<QQuickItem> widget = findWidget();
		shell.setChats({ Chat(2), Chat(5), Chat(6), Chat(7), Chat(8) });
		QTRY_VERIFY(findWidget());
		QVERIFY(widget);
		QCOMPARE(findWidget(), widget.data());
	}

	void trayAutohideFadeReversal() {
		QTemporaryDir config;
		QFile file(config.filePath("config.toml"));
		QVERIFY(file.open(QIODevice::WriteOnly));
		file.write("[tray]\nedge = \"left\"\n"
			"[tray.autohide]\nenabled = true\nanimation = \"slide_fade\"\n"
			"curve = \"linear\"\nduration_ms = 400\nreveal_delay_ms = 0\nhide_delay_ms = 10000\n"
			"[background]\nwidgets = []\n");
		file.close();
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		shell.resize(800, 500);
		shell.show();
		QTRY_VERIFY(shell.ready());
		const auto view = shell.findChild<QQuickWidget*>();
		QVERIFY(view && view->rootObject());
		const auto root = view->rootObject();
		const auto layer = root->findChild<QQuickItem*>("autohideTrayLayer");
		QVERIFY(layer);
		QQuickWidget *overlay = nullptr;
		for (const auto widget : shell.findChildren<QQuickWidget*>()) {
			if (widget->testAttribute(Qt::WA_AlwaysStackOnTop)) overlay = widget;
		}
		QVERIFY(overlay);
		shell.dispatch("tray_toggle");
		QTRY_VERIFY(root->property("revealProgress").toReal() > 0.99);
		QTest::mouseMove(overlay, QPoint(400, 250));
		shell.dispatch("tray_toggle");
		QTRY_VERIFY(root->property("revealProgress").toReal() < 0.8);
		const auto before = root->property("revealProgress").toReal();
		QVERIFY(before > 0);
		QVERIFY(qAbs(layer->opacity() - before) < 0.03);
		QTest::mouseMove(overlay, QPoint(1, 250));
		QTRY_VERIFY(root->property("revealed").toBool());
		const auto after = root->property("revealProgress").toReal();
		QVERIFY(qAbs(after - before) < 0.3);
		QTRY_VERIFY(root->property("revealProgress").toReal() > 0.99);
		QVERIFY(qAbs(layer->opacity() - 1.) < 0.01);
	}

	void trayAutohide() {
		for (const auto &edge : { QByteArray("top"), QByteArray("bottom"), QByteArray("left"), QByteArray("right") }) {
			for (const auto &mode : { QByteArray("overlay"), QByteArray("reserve") }) {
				QTemporaryDir config;
				QFile file(QDir(config.path()).filePath("config.toml"));
				QVERIFY(file.open(QIODevice::WriteOnly));
				file.write("[tray]\nedge = \"" + edge + "\"\ncompact = true\nlanes = 2\n"
					"[tray.autohide]\nenabled = true\nmode = \"" + mode + "\"\n"
					"animation = \"none\"\nhide_delay_ms = 10000\n[background]\nwidgets = []\n");
				file.close();
				Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
				shell.resize(800, 500);
				shell.show();
				QSignalSpy configured(&shell, &Tilegram::Shell::configChanged);
				QTRY_VERIFY(shell.ready());
				const auto view = shell.findChild<QQuickWidget*>();
				QVERIFY(view);
				QTRY_VERIFY(view->rootObject());
				const auto root = view->rootObject();
				const auto area = root->findChild<QQuickItem*>("shellWorkspace");
				const auto layer = root->findChild<QQuickItem*>("autohideTrayLayer");
				const auto trigger = root->findChild<QQuickItem*>("autohideTrigger");
				QVERIFY(area && layer && trigger);
				QVERIFY(trigger->isVisible());
				QVERIFY(!root->property("revealed").toBool());
				const auto before = area->boundingRect();
				if (mode == "overlay") QCOMPARE(before, QRectF(0, 0, 800, 500));
				shell.dispatch("tray_toggle");
				QTRY_VERIFY(root->property("revealed").toBool());
				QTRY_VERIFY(layer->isVisible());
				QCOMPARE(area->boundingRect(), before);
				shell.dispatch("tray_toggle");
				QTRY_VERIFY(!root->property("revealed").toBool());
				shell.dispatch("tray_next");
				QTRY_VERIFY(root->property("revealed").toBool());
				QCOMPARE(area->boundingRect(), before);
				if (edge == "top" && mode == "overlay") {
					shell.dispatch("tray_toggle");
					QVERIFY(!root->property("revealed").toBool());
					QQuickWidget *overlay = nullptr;
					for (const auto widget : shell.findChildren<QQuickWidget*>()) {
						if (widget->testAttribute(Qt::WA_AlwaysStackOnTop)) overlay = widget;
					}
					QVERIFY(overlay);
					QTest::mouseMove(overlay, QPoint(400, 1));
					QTRY_VERIFY_WITH_TIMEOUT(root->property("revealed").toBool(), 2000);
					QTest::mouseMove(overlay, QPoint(400, 250));
					QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
					file.write("[tray.autohide]\nenabled = false\n[background]\nwidgets = []\n");
					file.close();
					shell.reload();
					QTRY_VERIFY(!trigger->isVisible());
					QVERIFY(area->height() < 500);
					QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
					file.write("[tray.autohide]\nenabled = true\nanimation = \"none\"\nhide_delay_ms = 40\n[background]\nwidgets = []\n");
					file.close();
					shell.reload();
					QTRY_VERIFY(trigger->isVisible());
					QCOMPARE(area->height(), 500.0);
					shell.dispatch("tray_toggle");
					QTRY_VERIFY(root->property("revealed").toBool());
					QTRY_VERIFY_WITH_TIMEOUT(!root->property("revealed").toBool(), 1000);
					shell.dispatch("drawer clock");
					QTRY_VERIFY(root->property("revealed").toBool());
					QTest::qWait(100);
					QVERIFY(root->property("revealed").toBool());
					shell.dispatch("drawer clock");
					QTRY_VERIFY_WITH_TIMEOUT(!root->property("revealed").toBool(), 1000);
				}
			}
		}
	}

	void traySidebar() {
		QTemporaryDir config;
		QFile file(QDir(config.path()).filePath("config.toml"));
		QVERIFY(file.open(QIODevice::WriteOnly));
		file.write("[tray]\nedge = \"left\"\nsidebar = true\nresizable = true\ncompact = false\n"
			"[tray.autohide]\nenabled = true\nanimation = \"none\"\nhide_delay_ms = 10000\n"
			"[tray.style]\nsize = 240\nname_max_width = 0\ncontent_spacing = 8\n"
			"[tray.tab]\nlayout = \"row\"\nchildren = [\"avatar\", \"name\", { item = \"badge\", when = \"unread\" }]\n"
			"[background]\nwidgets = []\n");
		file.close();
		{
			Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
			shell.resize(800, 500);
			shell.show();
			QTRY_VERIFY(shell.ready());
			auto first = Chat(0, 5);
			first["name"] = QString(100, QChar('W'));
			auto second = Chat(1, 0);
			second["name"] = "Short";
			shell.setChats({ first, second });
			shell.dispatch("tray_toggle");
			const auto view = shell.findChild<QQuickWidget*>();
			QVERIFY(view && view->rootObject());
			const auto root = view->rootObject();
			const auto layer = root->findChild<QQuickItem*>("autohideTrayLayer");
			const auto area = root->findChild<QQuickItem*>("shellWorkspace");
			const auto handle = root->findChild<QQuickItem*>("trayResizeHandle");
			QVERIFY(layer && area && handle);
			QTRY_COMPARE(layer->width(), 240.0);
			QCOMPARE(area->boundingRect(), QRectF(0, 0, 800, 500));
			const auto content = root->findChild<QQuickItem*>("trayContent");
			QVERIFY(content);
			const auto descendants = [content](const QString &name) {
				QList<QQuickItem*> found;
				QList<QQuickItem*> pending{content};
				while (!pending.isEmpty()) {
					const auto item = pending.takeFirst();
					if (item->objectName() == name) found.push_back(item);
					pending.append(item->childItems());
				}
				return found;
			};
			QTRY_VERIFY(descendants("trayChatName").size() >= 2);
			const auto names = descendants("trayChatName");
			const auto found = std::find_if(names.begin(), names.end(), [](QQuickItem *item) {
				return item->property("text").toString().size() == 100;
			});
			QVERIFY(found != names.end());
			const auto longName = *found;
			QVERIFY(longName->width() > 0);
			QTRY_VERIFY_WITH_TIMEOUT(longName->width() < longName->implicitWidth(), 2000);
			const auto cells = descendants("trayCell");
			QList<qreal> widths;
			for (const auto cell : cells) if (cell->property("kind").toString() == "chat") widths.push_back(cell->width());
			QCOMPARE(widths.size(), 2);
			QCOMPARE(widths[0], widths[1]);
			const auto badges = descendants("trayUnreadBadge");
			const auto badge = std::find_if(badges.begin(), badges.end(), [](QQuickItem *item) {
				return item->isVisible();
			});
			QVERIFY(badge != badges.end());
			auto badgeCell = (*badge)->parentItem();
			while (badgeCell && badgeCell->objectName() != "trayCell") badgeCell = badgeCell->parentItem();
			QVERIFY(badgeCell);
			const auto badgeRight = (*badge)->mapToItem(badgeCell, QPointF((*badge)->width(), 0)).x();
			QVERIFY(badgeRight <= badgeCell->width());
			QVERIFY(badgeCell->width() - badgeRight <= 6);
			QQuickWidget *overlay = nullptr;
			for (const auto widget : shell.findChildren<QQuickWidget*>())
				if (widget->testAttribute(Qt::WA_AlwaysStackOnTop)) overlay = widget;
			QVERIFY(overlay);
			QTRY_COMPARE(layer->height(), 500.0);
			QTest::mousePress(overlay, Qt::LeftButton, Qt::NoModifier, QPoint(237, 250));
			QVERIFY(handle->property("pressed").toBool());
			QTest::mouseMove(overlay, QPoint(287, 250), 20);
			QTest::mouseRelease(overlay, Qt::LeftButton, Qt::NoModifier, QPoint(287, 250));
			QTRY_COMPARE(layer->width(), 290.0);
			QCOMPARE(area->boundingRect(), QRectF(0, 0, 800, 500));
			// The inner edge reverses direction on a right-hand sidebar.
			shell.setSetting("tray.edge", "right");
			QTRY_COMPARE(layer->x(), 510.0);
			QTest::mousePress(overlay, Qt::LeftButton, Qt::NoModifier, QPoint(513, 250));
			QVERIFY(handle->property("pressed").toBool());
			QTest::mouseMove(overlay, QPoint(473, 250), 20);
			QTest::mouseRelease(overlay, Qt::LeftButton, Qt::NoModifier, QPoint(473, 250));
			QTRY_COMPARE(layer->width(), 330.0);
			QCOMPARE(area->boundingRect(), QRectF(0, 0, 800, 500));
		}
		Tilegram::Shell restored(nullptr, config.path(), QDir::currentPath());
		QTRY_VERIFY(restored.ready());
		QCOMPARE(restored.value("tray.style.size").toInt(), 330);
		const auto settings = QFile(QDir(config.path()).filePath("settings.toml"));
		QVERIFY(settings.exists());
		QFile saved(settings.fileName());
		QVERIFY(saved.open(QIODevice::ReadOnly));
		QVERIFY(saved.readAll().contains("330"));
	}

	// [tray] visible_chats: more items than the ten keyboard slots.
	void trayVisibleChats() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		const auto write = [&](const QByteArray &text) {
			QFile file(QDir(config.path()).filePath("config.toml"));
			if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) return false;
			file.write(text);
			return true;
		};
		QVERIFY(write("[tray]\nvisible_chats = 16\n[background]\nwidgets = []\n"));

		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		shell.resize(900, 400);
		shell.show();
		QSignalSpy configured(&shell, &Tilegram::Shell::configChanged);
		QTRY_COMPARE(configured.size(), 1);
		QVERIFY(shell.ready());

		QVariantList chats;
		for (auto i = 0; i < 40; ++i) {
			chats.push_back(Chat(i));
		}
		shell.setChats(chats);

		const auto view = shell.findChild<QQuickWidget*>();
		QVERIFY(view);
		const auto api = view->rootContext()->contextProperty("tilegram").value<QObject*>();
		QVERIFY(api);
		const auto tray = api->property("trayModel").value<QAbstractItemModel*>();
		QVERIFY(tray);

		const auto chatItems = [&] {
			auto result = QVector<QVariantMap>();
			for (auto i = 0; i != tray->rowCount(); ++i) {
				const auto entry = tray->data(
					tray->index(i, 0),
					Qt::UserRole).toMap();
				if (entry.value("kind").toString() == "chat") {
					result.push_back(entry.value("item").toMap());
				}
			}
			return result;
		};
		QCOMPARE(chatItems().size(), 16);
		// The ten keys cover the first ten shown, the rest have no slot.
		QCOMPARE(chatItems()[0].value("slot").toInt(), 1);
		QCOMPARE(chatItems()[9].value("slot").toInt(), 0);
		QCOMPARE(chatItems()[10].value("slot").toInt(), -1);
		QCOMPARE(chatItems().last().value("id").toString(), QString("16"));

		// Folder buttons may coexist with chats and stay independent of the chat window.
		QVERIFY(write("[tray]\nvisible_chats = 16\nchats = [\"folders\", \"pinned\", \"chats\"]\n[background]\nwidgets = []\n"));
		shell.reload();
		QVariantList folders;
		for (auto i = 0; i < 20; ++i) {
			folders.push_back(QVariantMap{ { "id", i }, { "name", QString::number(i) } });
		}
		shell.setFolders(folders);
		const auto folderCount = [&] {
			auto count = 0;
			for (auto i = 0; i != tray->rowCount(); ++i) {
				const auto entry = tray->data(tray->index(i, 0), Qt::UserRole).toMap();
				if (entry.value("kind").toString() == "folder") ++count;
			}
			return count;
		};
		QCOMPARE(folderCount(), 20);
		QCOMPARE(chatItems().size(), 16);
		folders.removeLast();
		shell.setFolders(folders);
		QCOMPARE(folderCount(), 19);

		// The window moves through the list and stops on the last 16.
		for (auto i = 0; i < 100; ++i) {
			shell.dispatch("tray_scroll next");
		}
		QCOMPARE(chatItems().size(), 16);
		QCOMPARE(folderCount(), 19);
		QCOMPARE(chatItems().first().value("id").toString(), QString("25"));
		QCOMPARE(chatItems().last().value("id").toString(), QString("40"));

		// A key still picks the chat it names in the shown window.
		QSignalSpy commands(&shell, &Tilegram::Shell::command);
		shell.dispatch("tray_slot 1");
		QCOMPARE(commands.size(), 1);
		QCOMPARE(commands[0][1].toStringList(), (QStringList{ "31", "toggle" }));

		// Hot reload: the shown window follows visible_chats at once.
		QVERIFY(write("[tray]\nvisible_chats = 12\n[background]\nwidgets = []\n"));
		shell.reload();
		QCOMPARE(chatItems().size(), 12);
		QVERIFY(tray->rowCount() > 0);
		for (const auto size : { 8, 10, 16, 24, 32, 80 }) {
			QVERIFY(write(QByteArray("[tray]\nvisible_chats = ")
				+ QByteArray::number(size) + "\n[background]\nwidgets = []\n"));
			shell.reload();
			QCOMPARE(chatItems().size(), std::min(size, 40));
			QVERIFY(api->property("firstSlot").toInt() <= 30);
		}
	}

	// The tray's items stay inside it in every orientation, and an item
	// that does not fit scrolls instead of spilling out.
	void trayLayout() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		const auto put = [&](const QByteArray &name, const QByteArray &text) {
			QFile file(QDir(config.path()).filePath(name));
			QVERIFY(file.open(QIODevice::WriteOnly));
			file.write(text);
		};
		put("shell.qml",
			"import QtQuick\n"
			"import Tilegram.Ui\n"
			"Item {\n"
			"    id: root\n"
			"    Tray { id: tray; objectName: \"tray\"; edge: tilegram.config.tray.edge }\n"
			"}\n");
		put("config.toml", "[tray]\nedge = \"left\"\navatar_size = 40\nvisible_chats = 16\n"
			"[background]\nwidgets = []\n");

		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		shell.resize(400, 300);
		shell.show();
		QSignalSpy configured(&shell, &Tilegram::Shell::configChanged);
		QTRY_COMPARE(configured.size(), 1);
		QVERIFY(shell.ready());

		QVariantList chats;
		for (auto i = 0; i < 30; ++i) {
			chats.push_back(Chat(i));
		}
		shell.setChats(chats);

		const auto view = shell.findChild<QQuickWidget*>();
		QVERIFY(view);
		QTRY_VERIFY(view->rootObject() != nullptr);
		const auto tray = view->rootObject()->findChild<QQuickItem*>("tray");
		QVERIFY(tray);
		QTRY_COMPARE(tray->property("edge").toString(), QString("left"));
		QTRY_VERIFY(tray->height() > 0);

		// The background is inside the tray and clips its items.
		const auto background = tray->childItems().value(0);
		QVERIFY(background);
		QVERIFY(background->clip());
		QCOMPARE(background->width(), tray->width() - 2 * tray->property("inset").toInt());
		QCOMPARE(background->height(), tray->height() - 2 * tray->property("inset").toInt());

		// The content is wider than the avatar's cell: the tray grew for it.
		QVERIFY(tray->width() >= 40 + 8 + 2 * tray->property("inset").toInt());

		// 16 items do not fit into 300 px: the tray scrolls them.
		QQuickItem *viewport = nullptr;
		for (const auto item : tray->findChildren<QQuickItem*>()) {
			if (QString(item->metaObject()->className()).contains("Flickable")) {
				viewport = item;
			}
		}
		QVERIFY(viewport);
		QTRY_VERIFY(viewport->property("contentHeight").toReal() > viewport->height());
		QVERIFY(viewport->clip());

		// One island per run of items, with tray.style.island_gap between
		// them. The background clips the ones scrolled out of the tray.
		QTRY_VERIFY(tray->property("islandRects").toList().size() >= 3);
		const auto islands = tray->property("islandRects").toList();
		auto previousEnd = -1.0;
		for (const auto &island : islands) {
			const auto rect = island.toMap();
			QCOMPARE(rect.value("x").toReal(), 0.0);
			QCOMPARE(rect.value("w").toReal(), double(background->width()));
			QVERIFY(rect.value("h").toReal() > 0);
			const auto y = rect.value("y").toReal();
			if (previousEnd < 0) {
				QCOMPARE(y, 0.0);
			} else {
				QVERIFY(qAbs(y - previousEnd - 8) <= 0.5);
			}
			previousEnd = y + rect.value("h").toReal();
		}

		// Multiple lanes stay inside their content for every edge and after resize.
		for (const auto edge : { "left", "right", "top", "bottom" }) {
			put("config.toml", QByteArray("[tray]\nedge = \"") + edge
				+ "\"\nvisible_chats = 16\nlanes = 3\n"
				  "[background]\nwidgets = []\n");
			shell.reload();
			shell.resize(350, 240);
			QTRY_COMPARE(tray->property("edge").toString(), QString::fromLatin1(edge));
			const auto content = tray->findChild<QQuickItem*>("trayContent");
			QVERIFY(content);
			QTRY_VERIFY(content->width() > 0 && content->height() > 0);
			QTest::qWait(50);
			auto count = 0;
			for (const auto cell : content->childItems()) {
				if (cell->property("kind").toString() != "chat") continue;
				++count;
				QVERIFY(cell->x() >= 0 && cell->y() >= 0);
				QVERIFY(cell->x() + cell->width() <= content->width() + 0.5);
				QVERIFY(cell->y() + cell->height() <= content->height() + 0.5);
			}
			QCOMPARE(count, 16);
		}
	}

	void themeMenuAndShellSwitchFromQml() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		const auto put = [&](const QString &name, const QByteArray &text) {
			QDir(config.path()).mkpath(QFileInfo(config.filePath(name)).path());
			QFile file(config.filePath(name));
			QVERIFY(file.open(QIODevice::WriteOnly));
			file.write(text);
		};
		// A shell without a single Overlay of its own: the theme menu must
		// appear by itself, with no chats open.
		put("shell.qml",
			"import QtQuick\n"
			"Item {\n"
			"    objectName: \"first\"\n"
			"    Connections {\n"
			"        target: tilegram\n"
			"        function onShellCommand(name, args) {\n"
			"            if (name === \"switch\") tilegram.setTheme(args[0])\n"
			"        }\n"
			"    }\n"
			"}\n");
		put("t/config.toml", "[general]\nshell = \"other.qml\"\n");
		put("t/other.qml", "import QtQuick\nItem { objectName: \"other\" }\n");

		QWidget host;
		host.resize(400, 300);
		Tilegram::Shell shell(&host, config.path(), QDir::currentPath());
		shell.setGeometry(host.rect());
		host.show();
		QTRY_VERIFY(shell.ready());

		shell.dispatch("theme_menu");
		const auto overlayOn = [&] {
			for (const auto widget : host.findChildren<QQuickWidget*>(
					Qt::FindDirectChildrenOnly)) {
				if (widget->isVisible() && widget->geometry() == host.rect()) {
					return true;
				}
			}
			return false;
		};
		QTRY_VERIFY(overlayOn());

		// A reload from the old engine's JS must not delete it mid-call.
		shell.dispatch("shell switch " + config.filePath("t/config.toml"));
		QTRY_VERIFY([&] {
			const auto view = shell.findChild<QQuickWidget*>();
			return view && view->rootObject()
				&& view->rootObject()->objectName() == "other";
		}());
		QTRY_VERIFY(overlayOn());
		QTRY_COMPARE(shell.findChildren<QQuickWidget*>().size(), 1);
		shell.dispatch("theme_menu");
	}

	void overlayEventsAndProcess() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		QFile file(config.filePath("shell.qml"));
		QVERIFY(file.open(QIODevice::WriteOnly));
		file.write(
			"import QtQuick\n"
			"import Tilegram\n"
			"Item {\n"
			"    id: root\n"
			"    objectName: \"root\"\n"
			"    property bool open: false\n"
			"    property string output\n"
			"    Connections {\n"
			"        target: tilegram\n"
			"        function onShellCommand(name, args) {\n"
			"            if (name === \"toggle\") root.open = !root.open\n"
			"            if (name === \"run\") proc.running = true\n"
			"        }\n"
			"    }\n"
			"    Workspace { anchors.fill: parent; anchors.topMargin: 40 }\n"
			"    Overlay { x: 10; y: 20; width: 100; height: 50; visible: root.open }\n"
			"    Process {\n"
			"        id: proc\n"
			"        command: [\"sh\", \"-c\", \"echo hi\"]\n"
			"        onExited: (code, output) => root.output = output\n"
			"    }\n"
			"}\n");
		file.close();

		QWidget host;
		host.resize(400, 300);
		Tilegram::Shell shell(&host, config.path(), QDir::currentPath());
		shell.setGeometry(host.rect());
		host.show();
		QTRY_VERIFY(shell.ready());
		QQuickWidget *overlay = nullptr;
		for (const auto widget : host.findChildren<QQuickWidget*>(Qt::FindDirectChildrenOnly)) {
			overlay = widget;
		}
		QVERIFY(overlay);
		QVERIFY(overlay->isHidden());

		shell.dispatch("shell toggle");
		QTRY_VERIFY(overlay->isVisible());
		QCOMPARE(overlay->mask(), QRegion(10, 20, 100, 50));
		shell.dispatch("shell toggle");
		QTRY_VERIFY(overlay->isHidden());

		QWidget red(&host);
		red.setGeometry(0, 0, 50, 50);
		red.setAutoFillBackground(true);
		red.setPalette(QPalette(Qt::red));
		red.show();
		shell.dispatch("shell toggle");
		QTRY_VERIFY(overlay->isVisible());
		const auto backdrop = shell.grabBackdrop();
		QCOMPARE(backdrop.size(), host.size() * host.devicePixelRatioF());
		QCOMPARE(backdrop.pixelColor(10, 10), QColor(Qt::red));
		shell.dispatch("shell toggle");

		const auto view = shell.findChild<QQuickWidget*>();
		QVERIFY(view && view != overlay);
		shell.dispatch("shell run");
		QTRY_COMPARE(view->rootObject()->property("output").toString(), QString("hi\n"));
	}

	void themes() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		QTRY_VERIFY(shell.ready());
		QCOMPARE(shell.config()["tray"].toMap()["edge"].toString(), QString("top"));

		shell.dispatch("theme dock");
		QCOMPARE(shell.config()["tray"].toMap()["edge"].toString(), QString("bottom"));
		QVERIFY(QFile::exists(config.filePath("theme")));

		// Phosphor changes Telegram's font: that waits for a restart.
		const auto view = shell.findChild<QQuickWidget*>();
		QVERIFY(view);
		const auto api = view->rootContext()->contextProperty("tilegram").value<QObject*>();
		QVERIFY(api);
		QVERIFY(!api->property("restartNeeded").toBool());
		shell.dispatch("theme phosphor");
		QVERIFY(api->property("restartNeeded").toBool());
		QVERIFY(!api->property("canRestart").toBool());
		shell.dispatch("theme dock");
		QVERIFY(!api->property("restartNeeded").toBool());

		shell.dispatch("theme_menu");
		shell.dispatch("theme glass");
		QCOMPARE(shell.config()["tray"].toMap()["edge"].toString(), QString("top"));
		shell.setThemeMenu(false, false);
		QCOMPARE(shell.config()["tray"].toMap()["edge"].toString(), QString("bottom"));

		{
			QFile user(config.filePath("config.toml"));
			QVERIFY(user.open(QIODevice::WriteOnly));
			user.write("[tray]\nedge = \"right\"\n");
		}
		shell.reload();
		QCOMPARE(shell.config()["tray"].toMap()["edge"].toString(), QString("right"));
		QFile::remove(config.filePath("config.toml"));

		shell.dispatch("theme none");
		QVERIFY(!QFile::exists(config.filePath("theme")));
		QCOMPARE(shell.config()["tray"].toMap()["edge"].toString(), QString("top"));
		shell.dispatch("theme next");
		QCOMPARE(shell.config()["tray"].toMap()["edge"].toString(), QString("bottom"));
		shell.dispatch("theme prev");
		QVERIFY(!QFile::exists(config.filePath("theme")));
	}

	void openSplitsAndReplaces() {
		QWidget parent;
		QWidget editor(&parent);
		Tilegram::Workspace workspace(&parent, &editor);
		workspace.open = [&](quint64 id) { workspace.select(id); };
		workspace.resize(1600, 900);
		const auto ids = [&] {
			QStringList result;
			for (const auto &tile : workspace.tiles()) {
				result.push_back(tile.toMap().value("id").toString());
			}
			result.sort();
			return result;
		};
		QString pending;
		workspace.pendingChanged = [&](const QString &value) { pending = value; };

		workspace.select(1);
		workspace.select(0);
		workspace.select(2);
		QCOMPARE(ids(), (QStringList{ "1", "2" }));

		workspace.openNext(false);
		QCOMPARE(pending, QString("replace"));
		workspace.select(0);
		workspace.select(3);
		QCOMPARE(pending, QString());
		QCOMPARE(ids(), (QStringList{ "1", "3" }));

		workspace.command("replace", {});
		QCOMPARE(pending, QString("replace"));
		workspace.command("replace", {});
		QCOMPARE(pending, QString());

		for (auto id = 4; id != 30; ++id) {
			workspace.select(id);
		}
		const auto tiles = workspace.tiles();
		QVERIFY(tiles.size() < 8);
		for (const auto &tile : tiles) {
			QVERIFY(tile.toMap().value("width").toInt() >= 300);
			QVERIFY(tile.toMap().value("height").toInt() >= 200);
		}
	}

	void controlSocket() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		QWidget host;
		Tilegram::Shell shell(&host, config.path(), QDir::currentPath());
		QTRY_VERIFY(shell.ready());
		shell.query = [](const QString &name, const QStringList &args) -> std::optional<QByteArray> {
			if (name == "state" && args.isEmpty()) return QByteArray("{\"desk\":3}");
			return std::nullopt;
		};
		const auto path = config.filePath("ctl.sock");
		QCOMPARE(shell.listen(path), QString());

		QStringList commands;
		auto external = false;
		connect(&shell, &Tilegram::Shell::command, this, [&](const QString &name, const QStringList &args) {
			commands.push_back((QStringList{ name } + args).join(' '));
			external = shell.external();
		});
		QLocalSocket client;
		client.connectToServer(path);
		QTRY_COMPARE(client.state(), QLocalSocket::ConnectedState);
		const auto ask = [&](const QByteArray &line) {
			client.write(line + "\n");
			client.flush();
			if (!QTest::qWaitFor([&] { return client.canReadLine(); }, 2000)) {
				return QByteArray("timeout");
			}
			return client.readLine().trimmed();
		};
		QCOMPARE(ask("desk 2"), QByteArray("ok"));
		QCOMPARE(commands, QStringList{ "desk 2" });
		QVERIFY(external);
		QVERIFY(!shell.external());
		QCOMPARE(ask("state"), QByteArray("{\"desk\":3}"));
		QVERIFY(ask("desk 11").startsWith("error: "));
		QVERIFY(ask("nonsense").startsWith("error: "));

		QLocalSocket events;
		events.connectToServer(path);
		QTRY_COMPARE(events.state(), QLocalSocket::ConnectedState);
		events.write("subscribe\n");
		events.flush();
		QTRY_VERIFY(events.canReadLine());
		const auto state = QJsonDocument::fromJson(events.readLine()).object();
		QCOMPARE(state.value("event").toString(), QString("state"));
		QCOMPARE(state.value("desk").toInt(), 3);
		shell.publish({ { "event", "unread" }, { "count", 5 } });
		QTRY_VERIFY(events.canReadLine());
		const auto unread = QJsonDocument::fromJson(events.readLine()).object();
		QCOMPARE(unread.value("count").toInt(), 5);
	}

	void tabModifier() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		// Desk binds are off by default, the test sets them itself.
		{
			QFile file(config.filePath("config.toml"));
			QVERIFY(file.open(QIODevice::WriteOnly));
			file.write("[binds]\n\"TAB, 2\" = \"desk 2\"\n\"TAB SHIFT, 1\" = \"move_to_desk 1\"\n"
				"\"ALT SHIFT, 1\" = \"swap l\"\n");
		}
		QWidget host;
		host.resize(400, 300);
		QLineEdit edit(&host);
		Tilegram::Shell shell(&host, config.path(), QDir::currentPath());
		shell.setGeometry(host.rect());
		host.show();
		QTRY_VERIFY(shell.ready());
		edit.setFocus();
		QApplication::setActiveWindow(&host);
		QStringList commands;
		connect(&shell, &Tilegram::Shell::command, this, [&](
				const QString &name,
				const QStringList &args) {
			commands.push_back((QStringList{ name } + args).join(' '));
		});
		const auto send = [&](QEvent::Type type, int key, Qt::KeyboardModifiers modifiers, quint32 scan, const QString &text) {
			QKeyEvent event(type, key, modifiers, scan, 0, 0, text);
			QApplication::sendEvent(&edit, &event);
		};
		send(QEvent::KeyPress, Qt::Key_Tab, {}, 23, "\t");
		send(QEvent::KeyPress, Qt::Key_2, {}, 11, "2");
		send(QEvent::KeyRelease, Qt::Key_2, {}, 11, "2");
		send(QEvent::KeyPress, Qt::Key_Exclam, Qt::ShiftModifier, 10, "!");
		send(QEvent::KeyRelease, Qt::Key_Tab, {}, 23, "\t");
		QCOMPARE(commands, (QStringList{ "desk 2", "move_to_desk 1" }));
		QCOMPARE(edit.text(), QString());

		// Shift before Tab: Qt sends Backtab, it's a modifier too.
		send(QEvent::KeyPress, Qt::Key_Backtab, Qt::ShiftModifier, 23, "");
		send(QEvent::KeyPress, Qt::Key_Exclam, Qt::ShiftModifier, 10, "!");
		send(QEvent::KeyRelease, Qt::Key_Backtab, Qt::ShiftModifier, 23, "");
		QCOMPARE(commands, (QStringList{ "desk 2", "move_to_desk 1", "move_to_desk 1" }));
		QCOMPARE(edit.text(), QString());
		commands.removeLast();

		// Plain binds are caught before the focused widget: Alt+Shift+1
		// arrives as "!", Alt+Й in the Russian layout is Alt+Q.
		const auto shortcut = [&](int key, Qt::KeyboardModifiers modifiers, quint32 scan, const QString &text) {
			QKeyEvent override(QEvent::ShortcutOverride, key, modifiers, scan, 0, 0, text);
			QApplication::sendEvent(&edit, &override);
			QVERIFY(override.isAccepted());
			send(QEvent::KeyPress, key, modifiers, scan, text);
			send(QEvent::KeyRelease, key, modifiers, scan, text);
		};
		commands.clear();
		shortcut(Qt::Key_Exclam, Qt::AltModifier | Qt::ShiftModifier, 10, "!");
		shortcut(0x6ca, Qt::AltModifier, 24, QString(QChar(0x439)));
		QCOMPARE(commands.join(" / "), QString("swap l / close"));
		QCOMPARE(edit.text(), QString());
		commands = QStringList{ "desk 2", "move_to_desk 1" };

		// Tab with a plain letter is typed in order.
		send(QEvent::KeyPress, Qt::Key_Tab, {}, 23, "\t");
		send(QEvent::KeyPress, Qt::Key_X, {}, 53, "x");
		send(QEvent::KeyRelease, Qt::Key_Tab, {}, 23, "\t");
		QCOMPARE(edit.text(), QString("x"));
		QCOMPARE(commands.size(), 2);
	}

	// A click on an inactive panel makes it active and reaches the chat window.
	void clickThrough() {
		QWidget parent;
		parent.resize(1000, 600);
		QWidget editor(&parent);
		auto presses = 0;
		struct Target : QWidget {
			using QWidget::QWidget;
			int *presses = nullptr;
			void mousePressEvent(QMouseEvent *) override { ++*presses; }
		};
		auto target = new Target(&editor);
		target->presses = &presses;
		Tilegram::Workspace workspace(&parent, &editor);
		workspace.setGeometry(parent.rect());
		workspace.placeEditor = [&](QRect rect) {
			editor.setGeometry(rect);
			target->setGeometry(editor.rect());
		};
		workspace.open = [&](quint64 id) { workspace.select(id); };
		parent.show();
		workspace.show();
		QVERIFY(QTest::qWaitForWindowExposed(&parent));
		editor.raise();
		workspace.select(1);
		workspace.select(2);
		workspace.select(1);
		QTRY_VERIFY(editor.geometry().right() < 500 && editor.width() > 400);
		const auto other = workspace.tiles().at(0).toMap().value("id").toString() == "2"
			? workspace.tiles().at(0).toMap()
			: workspace.tiles().at(1).toMap();
		const auto point = parent.mapToGlobal(QPoint(
			other.value("x").toInt() + 100,
			other.value("y").toInt() + 100));
		const auto send = [&](QEvent::Type type) {
			auto event = QMouseEvent(
				type,
				QPointF(workspace.mapFromGlobal(point)),
				QPointF(parent.mapFromGlobal(point)),
				QPointF(point),
				Qt::LeftButton,
				(type == QEvent::MouseButtonPress) ? Qt::LeftButton : Qt::NoButton,
				{});
			QApplication::sendEvent(&workspace, &event);
		};
		send(QEvent::MouseButtonPress);
		QCOMPARE(workspace.focusedWidget(), quint64(0));
		send(QEvent::MouseButtonRelease);
		QTRY_COMPARE(presses, 1);
		QVERIFY(editor.geometry().left() >= 500);
	}

	void resizeFromInside() {
		QWidget parent;
		parent.resize(1600, 900);
		QWidget editor(&parent);
		Tilegram::Workspace workspace(&parent, &editor);
		workspace.setGeometry(parent.rect());
		workspace.open = [&](quint64 id) { workspace.select(id); };
		parent.show();
		QVERIFY(QTest::qWaitForWindowExposed(&parent));
		workspace.select(1);
		workspace.select(2);
		workspace.select(3);
		const auto rects = [&] {
			QHash<QString, QRect> result;
			for (const auto &tile : workspace.tiles()) {
				const auto map = tile.toMap();
				result.insert(map.value("id").toString(), QRect(
					map.value("x").toInt(),
					map.value("y").toInt(),
					map.value("width").toInt(),
					map.value("height").toInt()));
			}
			return result;
		};
		QTRY_COMPARE(rects().size(), 3);
		QTest::qWait(600);
		// A tile with neighbours on its right and below, or the closest to it.
		const auto before = rects();
		auto id = QString();
		auto best = -1;
		for (auto i = before.cbegin(); i != before.cend(); ++i) {
			auto score = 0;
			for (const auto &other : before) {
				if (other.left() > i->right()) score |= 1;
				if (other.top() > i->bottom()) score |= 2;
			}
			if (score > best) best = score, id = i.key();
		}
		const auto tile = before.value(id);
		const auto send = [&](QEvent::Type type, QPoint local) {
			const auto global = workspace.mapToGlobal(local);
			auto event = QMouseEvent(
				type,
				QPointF(local),
				QPointF(local),
				QPointF(global),
				Qt::RightButton,
				(type == QEvent::MouseButtonRelease) ? Qt::NoButton : Qt::RightButton,
				Qt::AltModifier);
			QApplication::sendEvent(&workspace, &event);
		};
		const auto start = tile.topLeft() + QPoint(tile.width() * 3 / 4, tile.height() * 3 / 4);
		send(QEvent::MouseButtonPress, start);
		send(QEvent::MouseMove, start);
		// Pressing in the middle of a panel doesn't make its edges jump.
		QCOMPARE(rects(), before);
		send(QEvent::MouseMove, start + QPoint(60, 40));
		send(QEvent::MouseButtonRelease, start + QPoint(60, 40));
		const auto after = rects().value(id);
		if (best & 1) QVERIFY(qAbs(after.width() - tile.width() - 60) <= 2);
		if (best & 2) QVERIFY(qAbs(after.height() - tile.height() - 40) <= 2);
		QVERIFY(best != 0);

		// Dragging far stops at the smallest size a chat can lay out.
		const auto again = after.topLeft() + QPoint(after.width() * 3 / 4, after.height() * 3 / 4);
		send(QEvent::MouseButtonPress, again);
		send(QEvent::MouseMove, again + QPoint(5000, 5000));
		send(QEvent::MouseButtonRelease, again + QPoint(5000, 5000));
		for (const auto &rect : rects()) {
			QVERIFY(rect.width() >= 318);
			QVERIFY(rect.height() >= 198);
		}
	}

	void widgetTiles() {
		using Tilegram::Workspace;
		QWidget parent;
		QWidget editor(&parent);
		Workspace workspace(&parent, &editor);
		auto chatFocus = 0;
		workspace.open = [&](quint64 id) {
			if (Workspace::IsWidget(id)) {
				workspace.focusWidget(id);
			} else {
				workspace.select(id);
			}
		};
		workspace.focusChat = [&] { ++chatFocus; };
		workspace.resize(1600, 900);
		const auto clock = Workspace::WidgetId("clock");
		QVERIFY(Workspace::IsWidget(clock));
		QCOMPARE(clock, Workspace::WidgetId("clock"));
		QVERIFY(clock != Workspace::WidgetId("notes"));

		workspace.select(1);
		workspace.openWidget(clock);
		QCOMPARE(workspace.tiles().size(), 2);
		QCOMPARE(workspace.focusedWidget(), clock);
		// The Telegram chat stays active, the tile focus is on the widget.
		for (const auto &tile : workspace.tiles()) {
			const auto map = tile.toMap();
			QCOMPARE(map["active"].toBool(), map["id"].toString() == "1");
		}

		// Binds act on the widget: focus to the chat and back.
		workspace.command("focus", { "l" });
		QCOMPARE(workspace.focusedWidget(), quint64(0));
		QCOMPARE(chatFocus, 1);
		workspace.command("focus", { "r" });
		QCOMPARE(workspace.focusedWidget(), clock);

		// Close closes the widget, not the chat.
		workspace.command("close", {});
		QCOMPARE(workspace.tiles().size(), 1);
		QCOMPARE(workspace.tiles()[0].toMap()["id"].toString(), QString("1"));
		QVERIFY(!workspace.hasWidgets());

		// The widget moves to another desk with its tile.
		workspace.openWidget(clock);
		workspace.command("move_to_desk", { "2" });
		QVERIFY(!workspace.hasWidgets());
		QCOMPARE(workspace.focusedWidget(), quint64(0));
		workspace.command("desk", { "2" });
		QVERIFY(workspace.hasWidgets());
		QCOMPARE(workspace.tiles().size(), 1);

		// A new Telegram chat takes focus from the widget.
		workspace.focusWidget(clock);
		workspace.select(5);
		QCOMPARE(workspace.focusedWidget(), quint64(0));
		QCOMPARE(workspace.tiles().size(), 2);
	}

	void widgetPanels() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		QTRY_VERIFY(shell.ready());
		QVERIFY(shell.widgetNames().contains("clock"));
		QVERIFY(shell.widgetNames().contains("notes"));
		// The tray look isn't a separate widget.
		QVERIFY(!shell.widgetNames().contains("clock.bar"));
		QVERIFY(shell.widgetFile("clock.bar").endsWith("widgets/clock.bar.qml"));
		QVERIFY(shell.widgetFile("nope").isEmpty());
		QCOMPARE(shell.widgetSource("clock"), QString("clock"));
		QCOMPARE(shell.widgetOptions("notes")["file"].toString(), QString("notes.txt"));

		QWidget parent;
		// No file — a clear error in the tile.
		const auto missing = shell.createWidget("nope", &parent);
		QVERIFY(qobject_cast<QLabel*>(missing));
		QVERIFY(qobject_cast<QLabel*>(missing)->text().contains("nope"));

		// Your own widget from the config, edits are picked up live.
		QDir(config.path()).mkpath("widgets");
		const auto write = [&](const QByteArray &text) {
			QFile file(QDir(config.path()).filePath("widgets/mine.qml"));
			QVERIFY(file.open(QIODevice::WriteOnly));
			file.write(text);
		};
		write("import QtQuick\nimport Tilegram\nItem { objectName: \"first\"; File { id: f; path: \"" + config.filePath("data/x.txt").toUtf8() + "\" } Component.onCompleted: f.write(\"hi\") }\n");
		QVERIFY(shell.widgetNames().contains("mine"));
		const auto panel = shell.createWidget("mine", &parent);
		const auto view = panel->findChild<QQuickWidget*>();
		QVERIFY(view);
		QCOMPARE(view->status(), QQuickWidget::Ready);
		QCOMPARE(view->rootObject()->objectName(), QString("first"));
		QFile data(config.filePath("data/x.txt"));
		QVERIFY(data.open(QIODevice::ReadOnly));
		QCOMPARE(data.readAll(), QByteArray("hi"));

		// Your own name with source and options from the config.
		{
			QFile file(QDir(config.path()).filePath("config.toml"));
			QVERIFY(file.open(QIODevice::WriteOnly));
			file.write("[widgets.copy]\nsource = \"mine\"\nlabel = \"hi\"\n");
		}
		QTRY_COMPARE(shell.widgetOptions("copy")["label"].toString(), QString("hi"));
		QVERIFY(shell.widgetNames().contains("copy"));
		write("import QtQuick\nItem { property var options: ({}); objectName: options.label || \"none\" }\n");
		const auto copy = shell.createWidget("copy", &parent);
		QTRY_COMPARE(copy->findChild<QQuickWidget*>()->rootObject()->objectName(), QString("hi"));

		write("import QtQuick\nItem { objectName: \"second\" }\n");
		QTRY_VERIFY(view->rootObject() && view->rootObject()->objectName() == "second");

		// A QML error shows as text instead of the widget.
		write("import QtQuick\nItem { broken: }\n");
		QTRY_VERIFY(panel->findChild<QLabel*>()->isVisible() || !panel->isVisible());
		QTRY_VERIFY(panel->findChild<QLabel*>()->text().contains("mine.qml"));
	}

	void systemStats() {
		Tilegram::SystemStats stats;
#if defined Q_OS_LINUX || defined Q_OS_WIN
		QVERIFY(stats.available());
		QVERIFY(stats.memoryTotal() > 0);
		QVERIFY(stats.memoryUsed() > 0 && stats.memoryUsed() <= stats.memoryTotal());
		stats.setInterval(200);
		QSignalSpy updated(&stats, &Tilegram::SystemStats::updated);
		QVERIFY(updated.wait(2000));
		QVERIFY(stats.cpu() >= 0. && stats.cpu() <= 1.);
#endif
	}

	void recolor() {
		using namespace Tilegram;
		// Telegram's night theme → Tilegram's warm palette.
		const auto from = RecolorSource{
			.background = QColor("#17212b"),
			.text = QColor("#f5f5f5"),
			.accent = QColor("#5288c1"),
		};
		const auto to = RecolorTarget{
			.surface = QColor("#2c2824"),
			.text = QColor("#f1e7d9"),
			.accent = QColor("#e7ac76"),
		};
		const auto close = [](QColor a, QColor b) {
			return std::abs(a.red() - b.red()) <= 3
				&& std::abs(a.green() - b.green()) <= 3
				&& std::abs(a.blue() - b.blue()) <= 3;
		};
		QVERIFY(close(Recolor(from.background, from, to), to.surface));
		QVERIFY(close(Recolor(from.text, from, to), to.text));
		QVERIFY(close(Recolor(from.accent, from, to), to.accent));
		// A shadow stays a shadow.
		QCOMPARE(Recolor(QColor(0, 0, 0, 0x30), from, to), QColor(0, 0, 0, 0x30));
		// The dark blue outgoing bubble turns dark, in the accent's hue.
		const auto bubble = Recolor(QColor("#2b5278"), from, to);
		QVERIFY(bubble.lightnessF() < 0.45);
		QVERIFY(std::abs(bubble.hslHueF() - to.accent.hslHueF()) < 0.05);
		// Red stays red, transparency is kept.
		auto red = QColor("#e53935");
		red.setAlpha(200);
		const auto mapped = Recolor(red, from, to);
		QCOMPARE(mapped.alpha(), 200);
		QVERIFY(mapped.hslHueF() < 0.05 || mapped.hslHueF() > 0.95);
		// Light theme → dark palette: the white background turns dark.
		const auto day = RecolorSource{
			.background = QColor("#ffffff"),
			.text = QColor("#000000"),
			.accent = QColor("#40a7e3"),
		};
		QVERIFY(close(Recolor(QColor("#f1f1f1"), day, to).lighter(100), Recolor(QColor("#f1f1f1"), day, to)));
		QVERIFY(Recolor(QColor("#f1f1f1"), day, to).lightnessF() < 0.3);
		QVERIFY(Contrast(to.accent, to) == QColor(to.surface.rgb()));
	}

	void widgetSocket() {
		qputenv("TILEGRAM_TEST_DIR", "/run/x");
		QCOMPARE(Tilegram::Socket::Expand("$TILEGRAM_TEST_DIR/${TILEGRAM_TEST_DIR}.sock"),
			QString("/run/x//run/x.sock"));

		// A server in the style of fwm: a line in reply to a line, a subscription
		// keeps the connection and sends events.
		QLocalServer server;
		const auto name = QString("tilegram-test-%1").arg(QCoreApplication::applicationPid());
		QLocalServer::removeServer(name);
		QVERIFY(server.listen(name));
		QObject::connect(&server, &QLocalServer::newConnection, [&] {
			const auto client = server.nextPendingConnection();
			QObject::connect(client, &QLocalSocket::readyRead, client, [=] {
				while (client->canReadLine()) {
					const auto line = client->readLine().trimmed();
					if (line == "subscribe") {
						client->write("{\"event\":\"desktop\"}\n");
					} else {
						client->write("{\"ok\":true,\"echo\":\"" + line + "\"}\n");
						client->disconnectFromServer();
					}
				}
			});
		});

		Tilegram::Socket stream;
		QSignalSpy received(&stream, &Tilegram::Socket::received);
		stream.setPath(server.fullServerName());
		QTRY_VERIFY(stream.connected());
		QVERIFY(stream.send("subscribe"));
		QTRY_COMPARE(received.size(), 1);
		QCOMPARE(received.front().front().toString(), QString("{\"event\":\"desktop\"}"));

		Tilegram::Socket oneShot;
		oneShot.setStream(false);
		oneShot.setPath(server.fullServerName());
		QSignalSpy replied(&oneShot, &Tilegram::Socket::replied);
		oneShot.request("state\n");
		QTRY_COMPARE(replied.size(), 1);
		QCOMPARE(replied.front().at(0).toString(), QString("state\n"));
		QCOMPARE(replied.front().at(1).toString().trimmed(), QString("{\"ok\":true,\"echo\":\"state\"}"));
		QVERIFY(!oneShot.connected());
	}

	void controlSocketRefusesExec() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		QTRY_VERIFY(shell.ready());
		const auto marker = QDir(config.path()).filePath("ran");
		const auto reply = shell.request("exec touch " + marker);
		QVERIFY(reply.startsWith("error:"));
		QTest::qWait(300);
		QVERIFY(!QFile::exists(marker));
	}

	void examplesLoad() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		const auto examples = QDir(QDir::currentPath()).filePath("examples/widgets");
		QDir(config.path()).mkpath("widgets");
		const auto files = QDir(examples).entryList({ "*.qml" });
		QVERIFY(files.size() >= 6);
		for (const auto &name : files) {
			QVERIFY(QFile::copy(
				QDir(examples).filePath(name),
				QDir(config.path()).filePath("widgets/" + name)));
		}
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		QTRY_VERIFY(shell.ready());
		QWidget parent;
		for (const auto &name : files) {
			if (name.endsWith(".bar.qml")) continue;
			const auto widget = shell.createWidget(name.chopped(4), &parent);
			const auto view = widget->findChild<QQuickWidget*>();
			QVERIFY2(view, qPrintable(name));
			QVERIFY2(view->status() == QQuickWidget::Ready,
				qPrintable(name + ": " + (view->errors().isEmpty()
					? QString()
					: view->errors().front().toString())));
		}
	}

	void webSocket() {
		// A tiny server: the handshake, then it echoes text, splits its
		// answer into two frames and pings.
		QTcpServer server;
		QVERIFY(server.listen(QHostAddress::LocalHost));
		QByteArray clientFrames;
		QPointer<QTcpSocket> peer;
		bool pong = false;
		QByteArray headers;
		const auto frame = [](int opcode, const QByteArray &payload, bool fin) {
			auto result = QByteArray();
			result.append(char((fin ? 0x80 : 0) | opcode));
			result.append(char(payload.size()));
			return result + payload;
		};
		connect(&server, &QTcpServer::newConnection, this, [&] {
			peer = server.nextPendingConnection();
			connect(peer, &QTcpSocket::readyRead, this, [&] {
				auto data = peer->readAll();
				if (headers.isEmpty()) {
					headers = data;
					const auto start = data.indexOf("Sec-WebSocket-Key: ") + 19;
					const auto key = data.mid(start, data.indexOf("\r\n", start) - start);
					const auto accept = QCryptographicHash::hash(
						key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11",
						QCryptographicHash::Sha1).toBase64();
					peer->write("HTTP/1.1 101 Switching Protocols\r\n"
						"Upgrade: websocket\r\nConnection: Upgrade\r\n"
						"Sec-WebSocket-Accept: " + accept + "\r\n\r\n");
					return;
				}
				clientFrames += data;
				while (clientFrames.size() >= 6) {
					const auto opcode = uchar(clientFrames[0]) & 0x0F;
					const auto length = uchar(clientFrames[1]) & 0x7F;
					QVERIFY(uchar(clientFrames[1]) & 0x80); // Clients mask.
					if (clientFrames.size() < 6 + length) return;
					auto payload = clientFrames.mid(6, length);
					for (auto i = 0; i != payload.size(); ++i) {
						payload[i] = char(payload[i] ^ clientFrames[2 + i % 4]);
					}
					clientFrames.remove(0, 6 + length);
					if (opcode == 0xA) {
						pong = (payload == "beat");
					} else if (opcode == 0x1) {
						peer->write(frame(0x9, "beat", true));
						peer->write(frame(0x1, "echo: " + payload.left(3), false));
						peer->write(frame(0x0, payload.mid(3), true));
					}
				}
			});
		});
		Tilegram::WebSocket socket;
		socket.setProperty("headers", QVariantMap{ { "X-Test", "yes" } });
		QSignalSpy received(&socket, &Tilegram::WebSocket::received);
		socket.setUrl(QString("ws://127.0.0.1:%1/feed?x=1").arg(server.serverPort()));
		QTRY_VERIFY(socket.connected());
		QVERIFY(headers.startsWith("GET /feed?x=1 HTTP/1.1"));
		QVERIFY(headers.contains("X-Test: yes"));
		QVERIFY(socket.send("hello"));
		QTRY_COMPARE(received.size(), 1);
		QCOMPARE(received.front().front().toString(), QString("echo: hello"));
		QTRY_VERIFY(pong);

		// The server goes away: the client comes back by itself.
		peer->abort();
		QTRY_VERIFY(!socket.connected());
		headers.clear();
		QTRY_VERIFY_WITH_TIMEOUT(socket.connected(), 5000);
		socket.close();
		QVERIFY(!socket.connected());
		QVERIFY(!socket.send("late"));
	}

	void dbus() {
		qmlRegisterType<Tilegram::DBus>("Tilegram", 1, 0, "DBus");
		QQmlEngine engine;
		QQmlComponent component(&engine);
		component.setData(R"(
			import QtQuick
			import Tilegram
			DBus {
				property string owner
				property string error
				property var names: []
				property string signal
				Component.onCompleted: {
					if (!available) return
					call("org.freedesktop.DBus", "/org/freedesktop/DBus",
						"org.freedesktop.DBus", "GetNameOwner",
						["org.freedesktop.DBus"], (r, e) => owner = r, "s")
					call("org.freedesktop.DBus", "/org/freedesktop/DBus",
						"org.freedesktop.DBus", "ListNames", [], (r, e) => names = r)
					call("org.freedesktop.DBus", "/org/freedesktop/DBus",
						"org.freedesktop.DBus", "NoSuchMethod", [], (r, e) => error = e)
					call("a.b", "/", "a.b", "C", [1, 2], (r, e) => {}, "s")
				}
				onSignalReceived: (member, args) => signal = member
			}
		)", QUrl());
		std::unique_ptr<QObject> object(component.create());
		QVERIFY2(object, qPrintable(component.errorString()));
		if (!object->property("available").toBool()) {
			QSKIP("No D-Bus session bus here");
		}
		QTRY_COMPARE(object->property("owner").toString(), QString("org.freedesktop.DBus"));
		QTRY_VERIFY(object->property("names").toStringList().contains("org.freedesktop.DBus"));
		QTRY_VERIFY(!object->property("error").toString().isEmpty());

#ifdef Q_OS_LINUX
		const auto bus = qobject_cast<Tilegram::DBus*>(object.get());
		QVERIFY(bus->watch("org.freedesktop.DBus", "/org/freedesktop/DBus",
			"org.freedesktop.DBus", "NameOwnerChanged"));
		// Any new connection to the bus makes the daemon announce a name.
		auto other = QDBusConnection::connectToBus(QDBusConnection::SessionBus, "tilegram-test");
		QTRY_COMPARE(object->property("signal").toString(), QString("NameOwnerChanged"));
		QDBusConnection::disconnectFromBus("tilegram-test");
		Q_UNUSED(other);
#endif
	}

	void desks() {
		QWidget parent;
		QWidget editor(&parent);
		Tilegram::Workspace workspace(&parent, &editor);
		workspace.open = [&](quint64 id) { workspace.select(id); };
		workspace.resize(1600, 900);
		const auto ids = [](const Tilegram::Workspace &workspace) {
			QStringList result;
			for (const auto &tile : workspace.tiles()) {
				result.push_back(tile.toMap().value("id").toString());
			}
			result.sort();
			return result;
		};
		const auto current = [&] {
			for (const auto &desk : workspace.desks()) {
				if (desk.toMap().value("active").toBool()) {
					return desk.toMap().value("number").toInt();
				}
			}
			return -1;
		};

		workspace.select(1);
		workspace.select(2);
		workspace.command("desk", { "2" });
		QCOMPARE(current(), 2);
		QVERIFY(ids(workspace).isEmpty());
		QCOMPARE(workspace.desks().size(), 2);

		workspace.select(3);
		QCOMPARE(ids(workspace), (QStringList{ "3" }));
		workspace.command("move_to_desk", { "1" });
		QVERIFY(ids(workspace).isEmpty());

		// A chat from another desk opens as a panel here, the desk doesn't change.
		workspace.select(1);
		QCOMPARE(current(), 2);
		QCOMPARE(ids(workspace), (QStringList{ "1" }));
		// Moving to a desk where this chat already is just removes the panel.
		workspace.command("move_to_desk", { "1" });
		QVERIFY(ids(workspace).isEmpty());

		workspace.command("desk", { "1" });
		QCOMPARE(current(), 1);
		QCOMPARE(ids(workspace), (QStringList{ "1", "2", "3" }));
		workspace.command("move_to_desk", { "0" });
		QCOMPARE(ids(workspace), (QStringList{ "2", "3" }));
		workspace.command("desk", { "0" });
		QCOMPARE(current(), 0);
		QCOMPARE(ids(workspace), (QStringList{ "1" }));
		workspace.select(2);
		QCOMPARE(ids(workspace), (QStringList{ "1", "2" }));
		workspace.command("desk", { "1" });
		QCOMPARE(ids(workspace), (QStringList{ "2", "3" }));

		// next and prev walk only occupied desks: 1 and 0 (the tenth).
		workspace.command("desk", { "next" });
		QCOMPARE(current(), 0);
		workspace.command("desk", { "next" });
		QCOMPARE(current(), 1);
		workspace.command("desk", { "prev" });
		QCOMPARE(current(), 0);
		workspace.command("desk", { "prev" });
		QCOMPARE(current(), 1);
		// move_to_desk next goes to the next number, even an empty one.
		workspace.select(3);
		workspace.command("move_to_desk", { "next" });
		QCOMPARE(ids(workspace), (QStringList{ "2" }));
		workspace.command("desk", { "next" });
		QCOMPARE(current(), 2);
		QCOMPARE(ids(workspace), (QStringList{ "3" }));
		workspace.command("move_to_desk", { "prev" });
		workspace.command("desk", { "1" });
		QCOMPARE(ids(workspace), (QStringList{ "2", "3" }));

		// The desk's last chat moved to another desk: coming back, the desk
		// doesn't open it again.
		{
			Tilegram::Workspace lone(&parent, &editor);
			auto opened = QList<quint64>();
			lone.open = [&](quint64 id) { opened.push_back(id); lone.select(id); };
			lone.resize(1600, 900);
			lone.select(7);
			lone.command("move_to_desk", { "2" });
			QVERIFY(ids(lone).isEmpty());
			lone.command("desk", { "2" });
			QCOMPARE(ids(lone), (QStringList{ "7" }));
			opened.clear();
			lone.command("desk", { "1" });
			QVERIFY(ids(lone).isEmpty());
			QCOMPARE(opened, (QList<quint64>{ 0 }));
		}

		const auto saved = workspace.save();
		Tilegram::Workspace restored(&parent, &editor);
		restored.open = [&](quint64 id) { restored.select(id); };
		restored.resize(1600, 900);
		QVERIFY(restored.restore(saved, [](quint64) { return true; }));
		QCOMPARE(ids(restored), (QStringList{ "2", "3" }));
		restored.command("desk", { "0" });
		QCOMPARE(ids(restored), (QStringList{ "1", "2" }));

		Tilegram::Workspace legacy(&parent, &editor);
		legacy.resize(1600, 900);
		QCOMPARE(legacy.restore(
			QJsonObject{
				{ "root", QJsonObject{ { "chat", "5" } } },
				{ "active", "5" },
			},
			[](quint64) { return true; }), quint64(5));
		QCOMPARE(ids(legacy), (QStringList{ "5" }));
	}

	void toasts() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		shell.resize(800, 500);
		shell.show();
		QTRY_VERIFY(shell.ready());
		const auto toast = QVariantMap{
			{ "key", "1/42/7" },
			{ "chat", "42" },
			{ "title", "Chat" },
			{ "from", "Author" },
			{ "text", "Hi" },
			{ "canReply", true },
		};
		// The built-in shell shows toasts.
		QVERIFY(shell.pushToast(toast));

		QSignalSpy actions(&shell, &Tilegram::Shell::toastAction);
		const auto api = shell.findChild<QQuickWidget*>()->rootContext()
			->contextProperty("tilegram").value<QObject*>();
		QMetaObject::invokeMethod(api, "replyToast", Q_ARG(QString, "1/42/7"), Q_ARG(QString, "  "));
		QCOMPARE(actions.size(), 0);
		QMetaObject::invokeMethod(api, "replyToast", Q_ARG(QString, "1/42/7"), Q_ARG(QString, "ok"));
		QMetaObject::invokeMethod(api, "openToast", Q_ARG(QString, "1/42/7"));
		QCOMPARE(actions.size(), 2);
		QCOMPARE(actions[0], (QVariantList{ "reply", "1/42/7", "ok" }));
		QCOMPARE(actions[1].front().toString(), QString("open"));
		QMetaObject::invokeMethod(api, "reactToast", Q_ARG(QString, "1/42/7"), Q_ARG(QString, ""));
		QCOMPARE(actions.size(), 2);
		QMetaObject::invokeMethod(api, "reactToast", Q_ARG(QString, "1/42/7"), Q_ARG(QString, "👍"));
		QCOMPARE(actions.size(), 3);
		QCOMPARE(actions[2], (QVariantList{ "react", "1/42/7", "👍" }));

		// Mark as read: a read action for this toast, other toasts of the same
		// chat are dismissed, toasts of other chats stay.
		auto second = toast;
		second["key"] = "1/42/8";
		auto other = toast;
		other["key"] = "1/43/9";
		other["chat"] = "43";
		QVERIFY(shell.pushToast(second));
		QVERIFY(shell.pushToast(other));
		QObject *toastsItem = nullptr;
		for (const auto item : shell.findChild<QQuickWidget*>()->rootObject()
				->findChildren<QQuickItem*>()) {
			if (item->metaObject()->indexOfMethod("markRead(QVariant,QVariant)") >= 0) {
				toastsItem = item;
			}
		}
		QVERIFY(toastsItem);
		actions.clear();
		QMetaObject::invokeMethod(
			toastsItem,
			"markRead",
			Q_ARG(QVariant, "1/42/8"),
			Q_ARG(QVariant, "42"));
		QCOMPARE(actions.size(), 2);
		QCOMPARE(actions[0], (QVariantList{ "read", "1/42/8", "" }));
		QCOMPARE(actions[1], (QVariantList{ "dismiss", "1/42/7", "" }));

		// A custom shell without Toasts: notifications stay system ones.
		QFile file(QDir(config.path()).filePath("shell.qml"));
		QVERIFY(file.open(QIODevice::WriteOnly));
		file.write("import QtQuick\nimport Tilegram\nItem { Workspace { anchors.fill: parent } }\n");
		file.close();
		QTRY_VERIFY(!shell.pushToast(toast));
	}

	void markupImages() {
		// Paths the shell asked this server for.
		QTcpServer server;
		QVERIFY(server.listen(QHostAddress::LocalHost));
		QStringList paths;
		connect(&server, &QTcpServer::newConnection, this, [&] {
			const auto peer = server.nextPendingConnection();
			connect(peer, &QTcpSocket::readyRead, this, [=, &paths] {
				const auto line = peer->readLine();
				paths.push_back(QString::fromLatin1(line.split(' ').value(1)));
				peer->write("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n"
					"Connection: close\r\n\r\n");
				peer->disconnectFromHost();
			});
		});
		const auto img = [&](const QString &name) {
			return QString("<img src=\"http://127.0.0.1:%1/%2\" width=1 height=1>")
				.arg(server.serverPort())
				.arg(name);
		};

		// The built-in shell shows names and messages as plain text.
		QTemporaryDir config;
		QVERIFY(config.isValid());
		{
			// Tabs show the chat name too.
			QFile file(QDir(config.path()).filePath("config.toml"));
			QVERIFY(file.open(QIODevice::WriteOnly));
			file.write("[tray.tab]\nlayout = \"row\"\nchildren = [\"avatar\", \"name\"]\n");
		}
		auto shell = std::make_unique<Tilegram::Shell>(
			nullptr,
			config.path(),
			QDir::currentPath());
		shell->resize(800, 500);
		shell->show();
		QTRY_VERIFY(shell->ready());
		auto chat = Chat(0);
		chat["name"] = img("name");
		shell->setChats({ chat });
		QVERIFY(shell->pushToast({
			{ "key", "1/1/1" },
			{ "chat", "1" },
			{ "title", img("title") },
			{ "from", img("from") },
			{ "text", img("text") },
		}));
		const auto markup = [&] {
			// Delegates have no QObject parent: walk the visual tree.
			auto result = QList<QQuickItem*>();
			auto left = QList<QQuickItem*>();
			for (const auto view : shell->findChildren<QQuickWidget*>()) {
				left.push_back(view->quickWindow()->contentItem());
			}
			while (!left.isEmpty()) {
				const auto item = left.takeLast();
				if (item->property("text").toString().contains("<img")) {
					result.push_back(item);
				}
				left.append(item->childItems());
			}
			return result;
		};
		QTRY_VERIFY(markup().size() >= 4);
		for (const auto item : markup()) {
			QVERIFY2(item->property("textFormat").toInt() == 0, // Text.PlainText
				qPrintable(item->property("text").toString()));
		}

		// A user's shell with AutoText: a remote <img> in markup stays
		// unloaded, Image and XMLHttpRequest still reach the network.
		shell = nullptr;
		QFile file(QDir(config.path()).filePath("shell.qml"));
		QVERIFY(file.open(QIODevice::WriteOnly));
		file.write(QString(
			"import QtQuick\n"
			"Item {\n"
			"    Text { text: '%1' }\n"
			"    Image { source: \"http://127.0.0.1:%2/image\" }\n"
			"    Component.onCompleted: {\n"
			"        const request = new XMLHttpRequest()\n"
			"        request.open(\"GET\", \"http://127.0.0.1:%2/xhr\")\n"
			"        request.send()\n"
			"    }\n"
			"}\n").arg(img("markup")).arg(server.serverPort()).toUtf8());
		file.close();
		QTest::ignoreMessage(
			QtWarningMsg,
			QRegularExpression("blocked an image from text markup:.*/markup"));
		shell = std::make_unique<Tilegram::Shell>(
			nullptr,
			config.path(),
			QDir::currentPath());
		shell->resize(800, 500);
		shell->show();
		QTRY_VERIFY(paths.contains("/image") && paths.contains("/xhr"));
		QTest::qWait(300);
		QCOMPARE(paths.filter("markup").size(), 0);
		QCOMPARE(paths.filter("name").size(), 0);
		QCOMPARE(paths.size(), 2);
	}

	void workspaceAndReload() {
		QTemporaryDir config;
		QVERIFY(config.isValid());
		Tilegram::Shell shell(nullptr, config.path(), QDir::currentPath());
		shell.resize(800, 500);
		shell.show();
		QSignalSpy configured(&shell, &Tilegram::Shell::configChanged);
		QTRY_COMPARE(configured.size(), 1);
		QTRY_COMPARE(shell.workspace(), QRect(0, 44, 800, 456));

		const auto write = [&](const QString &name, const QByteArray &text) {
			QFile file(QDir(config.path()).filePath(name));
			QVERIFY(file.open(QIODevice::WriteOnly));
			file.write(text);
		};
		write("config.toml", "[tray]\nedge = \"left\"\n[tray.style]\nsize = 120\n");
		QTRY_COMPARE(shell.workspace(), QRect(120, 0, 680, 500));

		write("config.toml", "[tray]\nedge = \"diagonal\"\n");
		const auto view = shell.findChild<QQuickWidget*>();
		const auto api = view->rootContext()->contextProperty("tilegram").value<QObject*>();
		QTRY_VERIFY(api->property("error").toString().contains("config.toml:2:"));
		QCOMPARE(shell.config()["tray"].toMap()["edge"].toString(), QString("left"));

		write("shell.qml", "import QtQuick\nimport Tilegram\nItem { Workspace { x: 10; y: 20; width: 30; height: 40 } }\n");
		QTRY_COMPARE(shell.workspace(), QRect(10, 20, 30, 40));

		write("shell.qml", "import QtQuick\nItem { broken: }\n");
		QTRY_VERIFY(shell.findChild<QQuickWidget*>()->rootContext()->contextProperty("tilegram")
			.value<QObject*>()->property("error").toString().contains("shell.qml"));
		QCOMPARE(shell.workspace(), QRect(10, 20, 30, 40));
	}
};

QTEST_MAIN(ShellTest)
#include "shell_test.moc"
