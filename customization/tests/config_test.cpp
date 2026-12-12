#include "tilegram/config.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QTest>

namespace {

QString Write(const QTemporaryDir &dir, const QString &name, const QByteArray &text) {
	const auto path = dir.filePath(name);
	QDir().mkpath(QFileInfo(path).absolutePath());
	QFile file(path);
	if (!file.open(QIODevice::WriteOnly)) return {};
	file.write(text);
	return path;
}

QString Defaults() {
	return QDir::current().filePath("defaults.toml");
}

QString Command(const Tilegram::Config &config, const QKeySequence &keys) {
	for (const auto &bind : config.binds) {
		if (bind.keys.contains(keys)) return bind.command;
	}
	return {};
}

} // namespace

class ConfigTest final : public QObject {
	Q_OBJECT

private Q_SLOTS:
	void defaultsLoad() {
		const auto result = Tilegram::LoadConfig(Defaults(), {});
		QVERIFY2(result.config, qPrintable(result.error));
		const auto &values = result.config->values;
		QCOMPARE(values["chat"].toMap()["focus"].toString(), QString("#7aa2f7"));
		QCOMPARE(values["tray"].toMap()["style"].toMap()["fill"].toString(), QString("#e6131519"));
		const auto tray = values["tray"].toMap();
		QCOMPARE(tray["visible_chats"].toLongLong(), 10);
		QCOMPARE(tray["align"].toString(), QString("center"));
		const auto style = tray["style"].toMap();
		QCOMPARE(style["padding"].toLongLong(), 6);
		QCOMPARE(style["island_gap"].toLongLong(), 8);
		QVERIFY(!values.contains("binds"));
		QCOMPARE(Command(*result.config, QKeySequence(Qt::ALT | Qt::Key_Left)), QString("focus l"));
		QCOMPARE(Command(*result.config, QKeySequence(Qt::ALT | Qt::Key_Q)), QString("close"));
		QCOMPARE(values["workspace"].toMap()["open"].toString(), QString("split"));
		QCOMPARE(values["notifications"].toMap()["mode"].toString(), QString("auto"));
		QCOMPARE(values["notifications"].toMap()["max"].toLongLong(), 4);
		QCOMPARE(Command(*result.config, QKeySequence(Qt::Key_F1)), QString("help"));
		const auto move = values["mouse"].toMap()["move"].toMap();
		QCOMPARE(move["modifiers"].toInt(), int(Qt::AltModifier));
		QCOMPARE(move["button"].toInt(), int(Qt::LeftButton));
	}

	void modularTray() {
		QTemporaryDir dir;
		const auto user = Write(dir, "config.toml",
			"[tray.layout]\nstart = [\"folders\"]\ncenter = [\"chats\"]\n"
			"[tray.blocks.folders]\nitems = [\"folders\"]\norientation = \"row\"\n"
			"[tray.blocks.chats]\nitems = [\"chats\", \"widget:clock\"]\n"
			"stretch = true\nscroll = true\nfill = \"surface\"\n");
		auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto blocks = result.config->values["tray"].toMap()["blocks"].toMap();
		QCOMPARE(blocks["chats"].toMap()["fill"].toString(), QString("#e6131519"));
		Write(dir, "config.toml", "[tray.layout]\nstart = [\"missing\"]\n");
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);
		Write(dir, "config.toml", "[tray.layout]\nstart = [\"a\", \"a\"]\n"
			"[tray.blocks.a]\nitems = [\"chats\"]\n");
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);
		Write(dir, "config.toml", "[tray.blocks.a]\nitems = [\"invalid\"]\n");
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);
	}

	void tabBinds() {
		// Desks are off by default: the binds come from this test's own config.
		QTemporaryDir binds;
		const auto own = Write(binds, "config.toml",
			"[binds]\n\"TAB, 1\" = \"desk 1\"\n\"TAB SHIFT, 1\" = \"move_to_desk 1\"\n");
		const auto result = Tilegram::LoadConfig(Defaults(), own);
		QVERIFY2(result.config, qPrintable(result.error));
		auto desk = 0, move = 0;
		for (const auto &bind : result.config->binds) {
			if (bind.command == "desk 1") {
				QVERIFY(bind.tab);
				QCOMPARE(bind.keys.front(), QKeySequence(Qt::Key_1));
				++desk;
			} else if (bind.command == "move_to_desk 1") {
				QVERIFY(bind.tab);
				QCOMPARE(bind.keys.front(), QKeySequence(Qt::SHIFT | Qt::Key_1));
				++move;
			} else if (bind.command == "tray_slot 1") {
				QVERIFY(!bind.tab);
			}
		}
		QCOMPARE(desk, 1);
		QCOMPARE(move, 1);

		QTemporaryDir dir;
		const auto user = Write(dir, "config.toml", "[mouse]\nmove = \"TAB, left\"\n");
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);
	}

	void trayWidgetsAndBackground() {
		QTemporaryDir dir;
		auto user = Write(dir, "config.toml",
			"[tray]\nchats = [\"pinned\", \"chats\", \"widget:work\"]\n"
			"[drawer]\nopen = \"click\"\nanimation = \"grow\"\n"
			"[widgets.work]\nsource = \"notes\"\nfile = \"work.txt\"\nwidth = 400\n"
			"[background]\nwidgets = [\"system\", { name = \"clock\", position = \"top_right\", opacity = 0.5 }]\n"
			"position = \"bottom_left\"\n");
		auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto values = result.config->values;
		QCOMPARE(values["drawer"].toMap()["open"].toString(), QString("click"));
		QCOMPARE(values["drawer"].toMap()["close_delay_ms"].toLongLong(), 280);
		const auto widgets = values["widgets"].toMap();
		QCOMPARE(widgets["work"].toMap()["source"].toString(), QString("notes"));
		// Settings of built-in widgets from defaults are in place.
		QCOMPARE(widgets["clock"].toMap()["time_format"].toString(), QString("HH:mm"));
		const auto background = values["background"].toMap()["widgets"].toList();
		QCOMPARE(background.size(), 2);
		QCOMPARE(background[1].toMap()["position"].toString(), QString("top_right"));

		for (const auto &bad : {
				QByteArray("[tray]\nchats = [\"pinned\", \"chats\", \"widget:\"]\n"),
				QByteArray("[drawer]\nopen = \"always\"\n"),
				QByteArray("[drawer]\nanimation = \"spin\"\n"),
				QByteArray("[background]\nwidgets = [\"../x\"]\n"),
				QByteArray("[background]\nwidgets = \"system\"\n"),
				QByteArray("[background]\nwidgets = [{ name = \"clock\", position = \"middle\" }]\n"),
				QByteArray("[background]\nwidgets = [{ name = \"clock\", size = 3 }]\n"),
				QByteArray("[widgets.\"a b\"]\nx = 1\n"),
				QByteArray("[widgets.work]\nsource = \"../notes\"\n"),
				QByteArray("[widgets.work]\nwidth = 5\n"),
			}) {
			user = Write(dir, "config.toml", bad);
			QVERIFY2(!Tilegram::LoadConfig(Defaults(), user).config, bad.constData());
		}
	}

	// [tray] visible_chats and the layout keys around it.
	void trayLayout() {
		QTemporaryDir dir;
		auto user = Write(dir, "config.toml",
			"[tray]\nvisible_chats = 16\nalign = \"end\"\n"
			"[tray.style]\npadding = 2\nisland_gap = 20\n");
		auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto tray = result.config->values["tray"].toMap();
		QCOMPARE(tray["visible_chats"].toLongLong(), 16);
		QCOMPARE(tray["align"].toString(), QString("end"));
		const auto style = tray["style"].toMap();
		QCOMPARE(style["padding"].toLongLong(), 2);
		QCOMPARE(style["island_gap"].toLongLong(), 20);

		for (const auto &bad : {
				QByteArray("[tray]\nvisible_chats = 0\n"),
				QByteArray("[tray]\nlanes = 0\n"),
				QByteArray("[tray.style]\nitem_alignment = \"middle\"\n"),
				QByteArray("[tray.style]\nindicator_width = -1\n"),
				QByteArray("[tray]\nalign = \"middle\"\n"),
				QByteArray("[tray.style]\npadding = 41\n"),
				QByteArray("[tray.style]\nisland_gap = -1\n"),
			}) {
			user = Write(dir, "config.toml", bad);
			QVERIFY2(!Tilegram::LoadConfig(Defaults(), user).config, bad.constData());
		}
	}

	void traySidebar() {
		QTemporaryDir dir;
		const auto user = Write(dir, "config.toml", "[tray]\nsidebar = true\nresizable = true\n"
			"[tray.style]\nsize = 240\nname_max_width = 0\nname_font_size = 15\nname_weight = 600\ncontent_spacing = 8\n");
		auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto tray = result.config->values["tray"].toMap();
		QVERIFY(tray["sidebar"].toBool());
		QVERIFY(tray["resizable"].toBool());
		QCOMPARE(tray["style"].toMap()["name_weight"].toInt(), 600);
		for (const auto &bad : { QByteArray("name_max_width = -1"), QByteArray("name_weight = 99"),
				QByteArray("name_font_size = -1"), QByteArray("content_spacing = 65") }) {
			const auto path = Write(dir, "config.toml", QByteArray("[tray.style]\n") + bad + "\n");
			QVERIFY2(!Tilegram::LoadConfig(Defaults(), path).config, bad.constData());
		}
	}

	void trayAutohide() {
		QTemporaryDir dir;
		auto result = Tilegram::LoadConfig(Defaults(), QString());
		QVERIFY2(result.config, qPrintable(result.error));
		const auto defaults = result.config->values["tray"].toMap()["autohide"].toMap();
		QCOMPARE(defaults["enabled"].toBool(), false);
		QCOMPARE(defaults["mode"].toString(), QString("overlay"));
		QCOMPARE(defaults["trigger_size"].toInt(), 3);
		QCOMPARE(defaults["curve"].toString(), QString("out_cubic"));
		QCOMPARE(defaults["bezier"].toList().size(), 4);
		const auto user = Write(dir, "config.toml", "[tray.autohide]\nenabled = true\nmode = \"reserve\"\n");
		result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		QCOMPARE(result.config->values["tray"].toMap()["autohide"].toMap()["mode"].toString(), QString("reserve"));
		const auto custom = Write(dir, "config.toml", "[tray.autohide]\nanimation = \"slide_fade\"\ncurve = \"soft\"\n"
			"[animation.curves]\nsoft = [0.1, 0.2, 0.3, 0.4]\n");
		result = Tilegram::LoadConfig(Defaults(), custom);
		QVERIFY2(result.config, qPrintable(result.error));
		QCOMPARE(result.config->values["tray"].toMap()["autohide"].toMap()["bezier"].toList()[0].toDouble(), 0.1);
		for (const auto &bad : { QByteArray("curve = \"missing\""), QByteArray("mode = \"float\""), QByteArray("trigger_size = 0"),
				QByteArray("duration_ms = -1"), QByteArray("enabled = 1"), QByteArray("animation = \"spin\"") }) {
			const auto path = Write(dir, "config.toml", QByteArray("[tray.autohide]\n") + bad + "\n");
			QVERIFY2(!Tilegram::LoadConfig(Defaults(), path).config, bad.constData());
		}
	}

	void settingsOverlay() {
		QTemporaryDir dir;
		const auto user = dir.filePath("config.toml");
		const auto overlay = dir.filePath("settings.toml");
		auto file = QFile(user);
		QVERIFY(file.open(QIODevice::WriteOnly));
		file.write("[chat]\ngap = 10\nradius = 7\n");
		file.close();
		QVERIFY(Tilegram::WriteSetting(overlay, "chat.gap", 2));
		QVERIFY(Tilegram::WriteSetting(overlay, "telegram.recolor", false));
		QVERIFY(Tilegram::WriteSetting(overlay, "palette.accent", QString("#123456")));
		QVERIFY(Tilegram::WriteSetting(overlay, "workspace.split_ratio", 0.5));
		QVERIFY(Tilegram::WriteSetting(overlay, "tray.chats", QStringList{ "pinned", "chats" }));
		auto result = Tilegram::LoadConfig(Defaults(), user, nullptr, QString(), overlay);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto &values = result.config->values;
		QCOMPARE(values["chat"].toMap()["gap"].toInt(), 2);
		QCOMPARE(values["chat"].toMap()["radius"].toInt(), 7);
		QCOMPARE(values["telegram"].toMap()["recolor"].toBool(), false);
		QCOMPARE(values["palette"].toMap()["accent"].toString(), QString("#123456"));
		QCOMPARE(values["tray"].toMap()["chats"].toStringList(), (QStringList{ "pinned", "chats" }));

		QVERIFY(Tilegram::WriteSetting(overlay, "chat.gap", QVariant()));
		QVERIFY(!Tilegram::ReadSettings(overlay).contains("chat"));
		for (const auto &key : { "telegram.recolor", "palette.accent", "workspace.split_ratio", "tray.chats" }) {
			QVERIFY(Tilegram::WriteSetting(overlay, key, QVariant()));
		}
		QVERIFY(!QFileInfo::exists(overlay));
	}

	// Binds from the menu: text from a key press, writing over config.toml, removing.
	void bindsOverlay() {
		QCOMPARE(Tilegram::BindText(Qt::AltModifier, Qt::Key_Q), QString("ALT, q"));
		QCOMPARE(Tilegram::BindText(Qt::AltModifier | Qt::ControlModifier, Qt::Key_Left),
			QString("ALT CTRL, left"));
		QCOMPARE(Tilegram::BindText(Qt::ShiftModifier, Qt::Key_1, true), QString("TAB SHIFT, 1"));
		QCOMPARE(Tilegram::BindText({}, Qt::Key_F5), QString(", F5"));
		QCOMPARE(Tilegram::BindText(Qt::AltModifier, Qt::Key_Period), QString("ALT, period"));
		QCOMPARE(Tilegram::BindText(Qt::AltModifier, Qt::Key_Return), QString("ALT, return"));
		QVERIFY(Tilegram::BindText(Qt::AltModifier, Qt::Key_Shift).isEmpty());

		QTemporaryDir dir;
		const auto overlay = dir.filePath("settings.toml");
		const auto find = [](const Tilegram::Config &config, const QString &command) {
			for (const auto &bind : config.binds) {
				if (bind.command == command) {
					return bind.tab
						? "Tab+" + bind.keys.front().toString()
						: bind.keys.front().toString();
				}
			}
			return QString();
		};
		// Close moves from ALT+Q to ALT+., and ALT+Q is removed.
		QVERIFY(Tilegram::WriteSetting(overlay, QStringList{ "binds", "ALT, q" }, QString()));
		QVERIFY(Tilegram::WriteSetting(overlay, QStringList{ "binds", "ALT, period" }, QString("close")));
		QVERIFY(Tilegram::WriteSetting(overlay, QStringList{ "binds", "TAB ALT, w" }, QString("widget weather")));
		auto result = Tilegram::LoadConfig(Defaults(), QString(), nullptr, QString(), overlay);
		QVERIFY2(result.config, qPrintable(result.error));
		QCOMPARE(find(*result.config, "close"), QString("Alt+."));
		QCOMPARE(find(*result.config, "widget weather"), QString("Tab+Alt+W"));
		for (const auto &bind : result.config->binds) {
			QVERIFY(bind.keys.front().toString() != "Alt+Q");
			QVERIFY(!bind.text.isEmpty());
		}
	}

	void soundsSection() {
		QTemporaryDir dir;
		const auto user = dir.filePath("config.toml");
		const auto load = [&](const char *text) {
			auto file = QFile(user);
			if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
				return Tilegram::ConfigResult();
			}
			file.write(text);
			file.close();
			return Tilegram::LoadConfig(Defaults(), user);
		};
		// Defaults: every built-in sound is silent.
		auto result = load("");
		QVERIFY2(result.config, qPrintable(result.error));
		const auto sounds = result.config->values.value("sounds").toMap();
		QCOMPARE(sounds.value("volume").toDouble(), 0.5);
		QCOMPARE(sounds.value("click").toString(), QString());
		// Your own names are allowed, for the sound command.
		result = load("[sounds]\nvolume = 1\nclick = \"~/click.wav\"\nbell = \"bell.ogg\"\n");
		QVERIFY2(result.config, qPrintable(result.error));
		QCOMPARE(
			result.config->values.value("sounds").toMap().value("bell").toString(),
			QString("bell.ogg"));
		QVERIFY(!load("[sounds]\nvolume = 2\n").config);
		QVERIFY(!load("[sounds]\nclick = 1\n").config);
		QVERIFY(!load("[sounds]\n\"bad name\" = \"a.wav\"\n").config);
	}

	void telegramSection() {
		QTemporaryDir dir;
		const auto user = dir.filePath("config.toml");
		auto file = QFile(user);
		QVERIFY(file.open(QIODevice::WriteOnly));
		file.write("[telegram]\nrecolor = false\n[telegram.colors]\nmsgOutBg = \"accent\"\nmsgInBg = \"#112233\"\n");
		file.close();
		auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto telegram = result.config->values.value("telegram").toMap();
		QCOMPARE(telegram.value("recolor").toBool(), false);
		const auto colors = telegram.value("colors").toMap();
		QCOMPARE(colors.value("msgInBg").toString(), QString("#112233"));
		QCOMPARE(QColor(colors.value("msgOutBg").toString()),
			QColor(result.config->values.value("palette").toMap().value("accent").toString()));

		QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
		file.write("[telegram.colors]\n\"bad name\" = \"#112233\"\n");
		file.close();
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);

		// Chat shape: Telegram's by default, out of range is an error.
		auto defaults = Tilegram::LoadConfig(Defaults(), QString());
		QVERIFY2(defaults.config, qPrintable(defaults.error));
		const auto shape = defaults.config->values.value("telegram").toMap();
		QCOMPARE(shape.value("bubble_radius").toInt(), 0);
		QCOMPARE(shape.value("message_width").toInt(), 0);
		QCOMPARE(shape.value("font").toString(), QString());
		QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
		file.write("[telegram]\nbubble_radius = 8\nmessage_width = 600\nfont = \"Inter\"\n");
		file.close();
		result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto own = result.config->values.value("telegram").toMap();
		QCOMPARE(own.value("bubble_radius").toInt(), 8);
		QCOMPARE(own.value("message_width").toInt(), 600);
		QCOMPARE(own.value("font").toString(), QString("Inter"));
		QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
		file.write("[telegram]\nbubble_radius = 40\n");
		file.close();
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);
	}

	void shellFonts() {
		QTemporaryDir dir;
		// The tray and toasts take [general] font unless they set their own.
		auto user = Write(dir, "config.toml",
			"[general]\nfont = \"Iosevka\"\nfont_size = 14\n"
			"[notifications]\nfont_size = 11\nradius = 0\n"
			"[tray.style]\nbadge_radius = 2\n");
		auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto &values = result.config->values;
		const auto style = values.value("tray").toMap().value("style").toMap();
		QCOMPARE(style.value("font").toString(), QString("Iosevka"));
		QCOMPARE(style.value("font_size").toInt(), 14);
		QCOMPARE(style.value("badge_radius").toInt(), 2);
		QCOMPARE(style.value("item_radius").toInt(), 8);
		const auto toasts = values.value("notifications").toMap();
		QCOMPARE(toasts.value("font").toString(), QString("Iosevka"));
		QCOMPARE(toasts.value("font_size").toInt(), 11);
		QCOMPARE(toasts.value("radius").toInt(), 0);
		QCOMPARE(toasts.value("width").toInt(), 340);
		user = Write(dir, "config.toml", "[notifications]\nfont_size = 3\n");
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);
	}

	void wallpaperImage() {
		QTemporaryDir dir;
		Write(dir, "themes/sky.png", "png");
		Write(dir, "themes/sky.toml", "[chat]\nwallpaper = \"sky.png\"\n");
		auto user = Write(dir, "config.toml", "source = \"themes/sky.toml\"\n");
		auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		// The path is relative to the file it's written in.
		QCOMPARE(result.config->values["chat"].toMap()["wallpaper"].toString(),
			dir.filePath("themes/sky.png"));

		user = Write(dir, "config.toml", "[chat]\nwallpaper = \"nope.png\"\n");
		result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY(!result.config);
		QVERIFY(result.error.contains("nope.png"));
	}

	void sourcesVarsAndBinds() {
		QTemporaryDir dir;
		Write(dir, "themes/green.toml",
			"[palette]\n"
			"accent = \"#00ff00\"\n"
			"[chat]\n"
			"gap = 9\n"
			"radius = 7\n");
		const auto user = Write(dir, "config.toml",
			"source = \"themes/green.toml\"\n"
			"[vars]\n"
			"mod = \"SUPER\"\n"
			"[chat]\n"
			"gap = 2\n"
			"focus = \"#112233\"\n"
			"[binds]\n"
			"\"ALT, q\" = \"\"\n"
			"\"$mod, q\" = \"close\"\n"
			"\"SUPER, left\" = \"swap l\"\n");
		const auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto chat = result.config->values["chat"].toMap();
		QCOMPARE(chat["gap"].toLongLong(), 2);
		QCOMPARE(chat["radius"].toLongLong(), 7);
		QCOMPARE(chat["focus"].toString(), QString("#112233"));
		QCOMPARE(result.config->values["tray"].toMap()["style"].toMap()["border"].toString(), QString("#14ffffff"));
		QVERIFY(result.files.size() == 3);
		QCOMPARE(Command(*result.config, QKeySequence(Qt::ALT | Qt::Key_Q)), QString());
		QCOMPARE(Command(*result.config, QKeySequence(Qt::META | Qt::Key_Q)), QString("close"));
		QCOMPARE(Command(*result.config, QKeySequence(Qt::META | Qt::Key_Left)), QString("swap l"));
		QCOMPARE(Command(*result.config, QKeySequence(Qt::META | Qt::Key_1)), QString("tray_slot 1"));
		QCOMPARE(Command(*result.config, QKeySequence(Qt::ALT | Qt::Key_1)), QString());
	}

	void errorsPointAtLines() {
		QTemporaryDir dir;
		const auto check = [&](const QByteArray &text, const QString &expected) {
			const auto user = Write(dir, "config.toml", text);
			const auto result = Tilegram::LoadConfig(Defaults(), user);
			QVERIFY(!result.config);
			QVERIFY2(result.error.contains(expected), qPrintable(result.error));
			QVERIFY(result.files.contains(QFileInfo(user).canonicalFilePath()));
		};
		check("[chat]\n\ngap = 500\n", "config.toml:3:");
		check("[chat]\ngapp = 1\n", "unknown key chat.gapp");
		check("[chat]\nfocus = \"pink\"\n", "no color \"pink\"");
		check("[binds]\n\"ALT, w\" = \"explode\"\n", "config.toml:2:");
		check("[binds]\n\"HYPER, w\" = \"close\"\n", "unknown modifier HYPER");
		check("[tray]\nchats = [\"chats\"]\n", "tray.chats");
		check("[tray.tab]\nlayout = \"grid\"\nchildren = [\"avatar\"]\n", "tray.tab.layout");
		check("[general]\nshell = \"$nope\"\n", "unknown variable $nope");
		check("source = \"config.toml\"\n", "circular source");
		check("[chat\n", "config.toml:1:");
	}

	void themeColorsAndShellPath() {
		QTemporaryDir dir;
		Write(dir, "themes/orbit/shell.qml", "import QtQuick\nItem {}\n");
		Write(dir, "themes/orbit/theme.toml",
			"[general]\n"
			"shell = \"shell.qml\"\n"
			"[palette]\n"
			"canvas = \"tg:windowBg@0.5\"\n"
			"[chat]\n"
			"focus = \"tg:windowFg\"\n");
		const auto user = Write(dir, "config.toml",
			"source = [\"themes/orbit/theme.toml\"]\n");
		const auto theme = [](const QString &name) -> std::optional<QColor> {
			if (name == "windowBg") return QColor("#102030");
			if (name == "windowFg") return QColor("#ffffff");
			return std::nullopt;
		};
		const auto result = Tilegram::LoadConfig(Defaults(), user, theme);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto &values = result.config->values;
		QCOMPARE(values["palette"].toMap()["canvas"].toString(), QString("#80102030"));
		QCOMPARE(values["chat"].toMap()["focus"].toString(), QString("#ffffffff"));
		QCOMPARE(result.config->shell, dir.filePath("themes/orbit/shell.qml"));

		Write(dir, "themes/orbit/theme.toml", "[palette]\ncanvas = \"tg:nope\"\n");
		const auto missing = Tilegram::LoadConfig(Defaults(), user, theme);
		QVERIFY(!missing.config);
		QVERIFY2(missing.error.contains("theme.toml:2:"), qPrintable(missing.error));
		QVERIFY(Tilegram::LoadConfig(Defaults(), user).error.contains("nope"));
	}

	void animations() {
		QTemporaryDir dir;
		const auto user = Write(dir, "config.toml",
			"[animation]\n"
			"duration_ms = 300\n"
			"[animation.curves]\n"
			"spring = [0.3, 1.25, 0.4, 1]\n"
			"[animation.open]\n"
			"curve = \"spring\"\n"
			"style = \"slide\"\n");
		const auto result = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(result.config, qPrintable(result.error));
		const auto animation = result.config->values["animation"].toMap();
		const auto open = animation["open"].toMap();
		QCOMPARE(open["style"].toString(), QString("slide"));
		QCOMPARE(open["duration_ms"].toInt(), 300);
		QCOMPARE(open["bezier"].toList().value(1).toDouble(), 1.25);
		QCOMPARE(animation["close"].toMap()["style"].toString(), QString("random"));
		QCOMPARE(animation["close"].toMap()["styles"].toList().size(), 3);
		QCOMPARE(animation["move"].toMap()["duration_ms"].toInt(), 300);
		QCOMPARE(animation["bezier"].toList().size(), 4);

		const auto preset = Write(dir, "preset.toml",
			"[tray]\nedge = \"left\"\n[chat]\ngap = 3\n");
		const auto shadowed = Tilegram::LoadConfig(Defaults(), user, nullptr, preset);
		QVERIFY2(shadowed.config, qPrintable(shadowed.error));
		QCOMPARE(shadowed.shadowed, QStringList());
		Write(dir, "config.toml", "[chat]\ngap = 9\n");
		const auto over = Tilegram::LoadConfig(Defaults(), user, nullptr, preset);
		QCOMPARE(over.shadowed, QStringList{ "chat.gap" });
		QCOMPARE(over.config->values["chat"].toMap()["gap"].toInt(), 9);
		QCOMPARE(over.config->values["tray"].toMap()["edge"].toString(), QString("left"));

		Write(dir, "config.toml",
			"[animation.open]\nstyle = \"cycle\"\nstyles = [\"unfold\", \"corner\"]\n"
			"[background]\ncut_corner = \"bottom_left\"\n");
		const auto cycle = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(cycle.config, qPrintable(cycle.error));
		QCOMPARE(cycle.config->values["animation"].toMap()["open"].toMap()["styles"].toList().size(), 2);
		Write(dir, "config.toml", "[animation.close]\nstyles = [\"unfold\"]\n");
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);
		Write(dir, "config.toml", "[background]\ncut_corner = \"middle\"\n");
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);
		Write(dir, "config.toml",
			"[chat]\nborder = \"#123456\"\n"
			"[panel]\nposition = \"center\"\nshape = \"note\"\nanimation = \"grow\"\n");
		const auto panel = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY2(panel.config, qPrintable(panel.error));
		QCOMPARE(panel.config->values["panel"].toMap()["border"].toString(), QString("#123456"));
		Write(dir, "config.toml", "[panel]\nposition = \"top\"\n");
		QVERIFY(!Tilegram::LoadConfig(Defaults(), user).config);

		Write(dir, "config.toml", "[animation.close]\ncurve = \"wobbly\"\n");
		const auto missing = Tilegram::LoadConfig(Defaults(), user);
		QVERIFY(!missing.config);
		QVERIFY2(missing.error.contains("config.toml:2:") && missing.error.contains("wobbly"),
			qPrintable(missing.error));
	}

	void commands() {
		using Tilegram::CommandError;
		using Tilegram::SplitCommand;
		QVERIFY(!CommandError(SplitCommand("focus  l")));
		QVERIFY(!CommandError(SplitCommand("open 123")));
		QVERIFY(!CommandError(SplitCommand("widget clock")));
		QVERIFY(!CommandError(SplitCommand("drawer system")));
		QVERIFY(CommandError(SplitCommand("drawer")));
		QVERIFY(!CommandError(SplitCommand("sound click")));
		QVERIFY(CommandError(SplitCommand("sound")));
		QVERIFY(CommandError(SplitCommand("sound a b")));
		QVERIFY(!CommandError(SplitCommand("widget my-notes_2")));
		QVERIFY(CommandError(SplitCommand("widget")));
		QVERIFY(CommandError(SplitCommand("widget ../evil")));
		QVERIFY(CommandError(SplitCommand("widget a b")));
		QVERIFY(!CommandError(SplitCommand("tray_slot 0")));
		QVERIFY(!CommandError(SplitCommand("tray_slot 0 replace")));
		QVERIFY(!CommandError(SplitCommand("open 5 split")));
		QVERIFY(CommandError(SplitCommand("open 5 sideways")));
		QVERIFY(!CommandError(SplitCommand("shell dashboard")));
		QVERIFY(CommandError(SplitCommand("shell")));
		QVERIFY(!CommandError(SplitCommand("exec notify-send hi")));
		QVERIFY(CommandError(SplitCommand("exec")));
		QVERIFY(!CommandError(SplitCommand("search")));
		QVERIFY(!CommandError(SplitCommand("desk 0")));
		QVERIFY(!CommandError(SplitCommand("open @durov split")));
		QVERIFY(CommandError(SplitCommand("open @")));
		QVERIFY(CommandError(SplitCommand("open Linux Community")));
		QVERIFY(!CommandError(SplitCommand("move_to_desk 3")));
		QVERIFY(CommandError(SplitCommand("desk 10")));
		QVERIFY(CommandError(SplitCommand("move_to_desk")));
		QVERIFY(!CommandError(SplitCommand("info")));
		QVERIFY(CommandError(SplitCommand("focus x")));
		QVERIFY(CommandError(SplitCommand("open abc")));
		QVERIFY(CommandError(SplitCommand("help me")));
		QVERIFY(CommandError(SplitCommand("")));
	}
};

QTEST_MAIN(ConfigTest)
#include "config_test.moc"
