// Kvantum, plus what no theme can set:
// - Text is drawn like in Waybar, for every Qt 6 app: with the otf of Geist, and without the extra thickness Qt gives
//   to otf fonts. If Qt no longer lets us switch that off, apps get the ttf, "Geist Qt".
// - KDE's sidebar (Dolphin, file dialogs) is drawn anew, see sidebar.h.
// - The open folder in the path above the files is as heavy as other text (regular, book or medium), not bold.
// - That path has no box around it until the pointer is on it. The open folder is cream, the ones above it are dimmer.
// - Size and date are a neutral grey. Dolphin mixes text and background for them, which gives a greenish khaki.
// - The names of the columns light up to the edge of the list. Dolphin leaves out the space beside the first and last.
// - Moving from the edge between two columns down to the files keeps the cursor for changing the width of a column, as
//   Dolphin only takes it back on the bar with the names of the columns. This takes it back on the files too.
// - Dolphin leaves a frame around the last file after you click on empty space. This leaves it out.
// - Dolphin's detail columns (size, date) turn pale on a selected file when its window loses the keyboard, for
//   example to the app that just opened that file. This keeps them dark. It calls Dolphin's own function for that
//   colour, and does nothing in a version of Dolphin or Qt that no longer has it.
// - In Dolphin's list a selected row starts at the icon, right next to the arrow of a folder. This starts it at the
//   left edge, like Finder on a Mac, and gives the arrow on it the colour of selected text.
// - Files selected below each other are one block with thin lines in it, like in Finder. Dolphin asks for every row
//   as if it were the only one.
// - qt.qss is given to the sidebar alone. Set for a whole app, it stops Dolphin's arrows for folders from showing.
#include <QApplication>
#include <QGraphicsObject>
#include <QGraphicsScene>
#include <QGraphicsView>
#include <QLayout>
#include <QMouseEvent>
#include <QPainter>
#include <QPainterPath>
#include <QSet>
#include <QPixmap>
#include <QProxyStyle>
#include <QStyleOptionViewItem>
#include <QDir>
#include <QFile>
#include <QWidget>
#include <QStylePlugin>
#include "sidebar.h"
#include <dlfcn.h>
#include <malloc.h>
#include <optional>

struct Style : QProxyStyle {
	Style() : QProxyStyle("kvantum") {
		// the path asks for bold. "Geist Book" and the like have none (see fontconfig), and Qt should not make one up
		if (QCoreApplication::applicationName() == "dolphin") qputenv("QT_NO_SYNTHESIZED_BOLD", "1");
		// "Geist Qt6" does not exist, so that this can decide what it is. fontconfig has an answer for apps without this
		sharp = plainOtf();
		QFont::insertSubstitution("Geist Qt6", sharp ? "Geist" : "Geist Qt");
	}

	bool sharp = false; // is our text drawn with the otf
	static bool plainOtf() {
		auto library = reinterpret_cast<void *(*)()>(dlsym(RTLD_DEFAULT, "_Z14qt_getFreetypev"));
		auto set = reinterpret_cast<int (*)(void *, const char *, const char *, const void *)>(dlsym(RTLD_DEFAULT, "FT_Property_Set"));
		const unsigned char yes = 1;
		return library && set && library() && !set(library(), "cff", "no-stem-darkening", &yes);
	}

	static bool inFiles(const QWidget *widget) {
		for (; widget; widget = widget->parentWidget())
			if (widget->inherits("KItemListContainer")) return true;
		return false;
	}

	// where the selected row was that is being drawn, forgotten whenever the list is drawn again
	mutable std::optional<QTransform> selectedRow;
	bool eventFilter(QObject *object, QEvent *event) override {
		if (object->inherits("KDEPrivate::KUrlNavigatorButton")) {
			if (event->type() == QEvent::Paint) colourPath(static_cast<QWidget *>(object));
			return QProxyStyle::eventFilter(object, event);
		}
		if (event->type() == QEvent::Paint) {
			selectedRow.reset();
			greyColumns(static_cast<QWidget *>(object));
			findSelected(static_cast<QWidget *>(object));
		}
		if (event->type() == QEvent::MouseMove) resetCursor(static_cast<QWidget *>(object), static_cast<QMouseEvent *>(event));
		return QProxyStyle::eventFilter(object, event);
	}

	static void colourPath(QWidget *folder) {
		bool open = true; // the last one
		for (QObject *other : folder->parentWidget()->children())
			if (other->inherits("KDEPrivate::KUrlNavigatorButton") && static_cast<QWidget *>(other)->isVisible() && static_cast<QWidget *>(other)->x() > folder->x()) open = false;
		const QColor colour = open || folder->underMouse() ? QColor(0xeb, 0xdb, 0xb2) : QColor(0xa8, 0x99, 0x84);
		QPalette palette = folder->palette();
		if (palette.color(QPalette::Normal, QPalette::Text) == colour) return;
		palette.setColor(QPalette::Text, colour);
		folder->setPalette(palette);
	}

	static void resetCursor(QWidget *widget, const QMouseEvent *event) {
		// with a button held, a column is being made wider
		if (widget->cursor().shape() != Qt::SplitHCursor || event->buttons()) return;
		auto graphics = qobject_cast<QGraphicsView *>(widget->parentWidget());
		if (!graphics || !graphics->scene()) return;
		const QPointF at = graphics->mapToScene(event->position().toPoint());
		for (QGraphicsItem *item : graphics->scene()->items()) {
			const QObject *names = item->toGraphicsObject();
			if (!names || !names->inherits("KItemListHeaderWidget")) continue;
			if (!item->contains(item->mapFromScene(at))) item->unsetCursor();
			if (!item->hasCursor()) widget->unsetCursor();
		}
	}

	// Dolphin has no setting for this colour. So this looks for the exact khaki inside of every row and writes our grey
	// there. If a later Dolphin mixes it differently it is not found, and stays as it is
	static void greyColumns(QWidget *widget) {
		auto graphics = qobject_cast<QGraphicsView *>(widget->parentWidget());
		if (!graphics || !graphics->scene()) return;
		static size_t place = 0;
		const QPalette colours = QApplication::palette(graphics);
		const QColor text = colours.text().color(), base = colours.base().color(), grey(0x9c, 0x95, 0x8b);
		const auto mix = [](int a, int b) { return (a * 70 + b * 30) / 100; };
		const QColor khaki(mix(text.red(), base.red()), mix(text.green(), base.green()), mix(text.blue(), base.blue()));
		for (QGraphicsItem *item : graphics->scene()->items()) {
			QObject *file = item->toGraphicsObject();
			if (!file || !file->inherits("KStandardItemListWidget")) continue;
			char *start = reinterpret_cast<char *>(file);
			const size_t size = malloc_usable_size(start);
			const auto isKhaki = [&](size_t at) { return at + sizeof(QColor) <= size && !memcmp(start + at, &khaki, 14); };
			if (!place)
				for (size_t at = sizeof(QObject); at < size && !place; at += alignof(QColor))
					if (isKhaki(at)) place = at;
			if (place && isKhaki(place)) memcpy(start + place, &grey, 14);
		}
	}

	// the selected files in the list that is being drawn
	QSet<int> selected;
	void findSelected(QWidget *widget) {
		static const auto index = reinterpret_cast<int (*)(const QObject *)>(dlsym(RTLD_DEFAULT, "_ZNK15KItemListWidget5indexEv"));
		static const auto isSelected = reinterpret_cast<bool (*)(const QObject *)>(dlsym(RTLD_DEFAULT, "_ZNK15KItemListWidget10isSelectedEv"));
		selected.clear();
		auto graphics = qobject_cast<QGraphicsView *>(widget->parentWidget());
		if (!index || !isSelected || !graphics || !graphics->scene()) return;
		for (QGraphicsItem *item : graphics->scene()->items()) {
			const QObject *file = item->toGraphicsObject();
			if (item->isVisible() && file && file->inherits("KItemListWidget") && isSelected(file)) selected.insert(index(file));
		}
		// Dolphin only draws a file again when it is selected itself, but the one next to it looks different too
		static QHash<const QWidget *, QSet<int>> before;
		if (before.value(widget) != selected) {
			before[widget] = selected;
			widget->update();
		}
	}

	// one row of the block: round where it starts and ends, and a line to the next one
	void drawSelected(const QObject *file, const QRect &rect, QPainter *painter) const {
		static const auto index = reinterpret_cast<int (*)(const QObject *)>(dlsym(RTLD_DEFAULT, "_ZNK15KItemListWidget5indexEv"));
		const int row = index ? index(file) : 0;
		const bool above = index && selected.contains(row - 1), below = index && selected.contains(row + 1);
		painter->save();
		painter->setRenderHint(QPainter::Antialiasing);
		painter->setClipRect(rect, Qt::IntersectClip);
		QPainterPath block;
		block.addRoundedRect(rect.adjusted(0, above ? -8 : 0, 0, below ? 8 : 0), 4, 4);
		painter->fillPath(block, QColor(0x7d, 0xae, 0xa3));
		if (below) painter->fillRect(rect.left() + 10, rect.bottom(), rect.width() - 20, 1, QColor(0x1c, 0x1c, 0x1c, 38));
		painter->restore();
	}

	using QProxyStyle::polish;
	void polish(QWidget *widget) override {
		QProxyStyle::polish(widget);
		if (widget->parentWidget() && widget->parentWidget()->inherits("KItemListContainerViewport")) widget->installEventFilter(this);
		if (widget->inherits("KDEPrivate::KUrlNavigatorButton")) {
			QFont font = widget->font();
			const int weight = QApplication::font().weight();
			const char *name = weight >= QFont::Medium ? " Medium" : weight > QFont::Normal && sharp ? " Book" : " Regular";
			font.setFamilies({QString(sharp ? "Geist" : "Geist Qt") + name});
			widget->setFont(font);
			widget->installEventFilter(this);
		}
		if (widget->inherits("KUrlNavigator") && widget->layout()) widget->layout()->setContentsMargins(8, 0, 8, 0);
		if (!widget->inherits("KFilePlacesView") || !widget->styleSheet().isEmpty()) return;
		if (auto list = qobject_cast<QListView *>(widget)) list->setItemDelegateForColumn(0, new Sidebar(list));
		// Dolphin starts out with it so narrow that the names of disks are cut off
		if (QCoreApplication::applicationName() == "dolphin") widget->setMinimumWidth(180);
		QFile sheet(QDir::homePath() + "/.config/gruvbox/qt.qss");
		if (sheet.open(QIODevice::ReadOnly)) widget->setStyleSheet(QString::fromUtf8(sheet.readAll()));
	}

	static void darkColumns(QObject *file, const QWidget *widget) {
		static const auto update = reinterpret_cast<void (*)(QObject *)>(dlsym(RTLD_DEFAULT, "_ZN23KStandardItemListWidget29updateAdditionalInfoTextColorEv"));
		static const auto focus = static_cast<QWidget **>(dlsym(RTLD_DEFAULT, "_ZN19QApplicationPrivate12focus_widgetE"));
		if (!update || !focus || !file || !file->inherits("KStandardItemListWidget")) return;
		while (widget && !widget->inherits("KItemListContainer")) widget = widget->parentWidget();
		if (!widget) return;
		// it asks who has the keyboard, and picks the dark colour if that is the list of files
		QWidget *before = *focus;
		*focus = const_cast<QWidget *>(widget);
		update(file);
		*focus = before;
	}

	QSize sizeFromContents(ContentsType type, const QStyleOption *option, const QSize &size, const QWidget *widget) const override {
		QSize s = QProxyStyle::sizeFromContents(type, option, size, widget);
		if (type == CT_ItemViewItem && widget && widget->inherits("KFilePlacesView")) s.setHeight(Sidebar::Row);
		return s;
	}

	mutable QRect beside; // the space beside a column, which Dolphin draws right before the column
	void drawControl(ControlElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget) const override {
		if (element == CE_Header && inFiles(widget)) {
			auto header = qstyleoption_cast<const QStyleOptionHeader *>(option);
			if (header && header->text.isEmpty()) beside |= header->rect;
			else if (header && !beside.isNull()) {
				QStyleOptionHeader wide(*header);
				wide.rect |= beside;
				wide.text.clear();
				wide.sortIndicator = QStyleOptionHeader::None;
				beside = QRect();
				QProxyStyle::drawControl(element, &wide, painter, widget);
			}
		}
		QProxyStyle::drawControl(element, option, painter, widget);
	}

	void drawPrimitive(PrimitiveElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget) const override {
		if (element == PE_PanelItemViewItem && widget && option->state & State_Selected && !(option->state & State_Active)) darkColumns(option->styleObject, widget);
		if (element == PE_PanelItemViewItem && widget && inFiles(widget)) {
			// only rows of the list start after an indent
			auto item = qstyleoption_cast<const QStyleOptionViewItem *>(option);
			static const auto leftPadding = reinterpret_cast<qreal (*)(const QObject *)>(dlsym(RTLD_DEFAULT, "_ZNK15KItemListWidget11leftPaddingEv"));
			if (item && item->rect.left() > 0 && item->direction == Qt::LeftToRight && leftPadding && item->styleObject && item->styleObject->inherits("KItemListWidget")) {
				QStyleOptionViewItem row(*item);
				// Dolphin ends the row 3px after its last column, so this starts it 3px before the first
				row.rect.setLeft(qMin(row.rect.left(), qRound(leftPadding(item->styleObject)) - 3));
				// its arrow is drawn next, if it has one. Hover is drawn separately, into a picture
				if (option->state & State_Selected && !(option->state & State_MouseOver)) selectedRow = painter->worldTransform();
				if (option->state & State_Selected) {
					// under the pointer Dolphin draws it a second time, on top
					if (!(option->state & State_MouseOver)) drawSelected(item->styleObject, row.rect, painter);
					return;
				}
				return QProxyStyle::drawPrimitive(element, &row, painter, widget);
			}
		}
		// only Dolphin's list draws arrows without saying for which widget
		if (element == PE_IndicatorBranch && !widget && selectedRow && *selectedRow == painter->worldTransform()) {
			const qreal scale = painter->device()->devicePixelRatioF();
			QPixmap arrow(option->rect.size() * scale);
			arrow.setDevicePixelRatio(scale);
			arrow.fill(Qt::transparent);
			QStyleOption moved(*option);
			moved.rect.moveTo(0, 0);
			QPainter p(&arrow);
			QProxyStyle::drawPrimitive(element, &moved, &p, widget);
			p.setCompositionMode(QPainter::CompositionMode_SourceIn);
			p.fillRect(moved.rect, QGuiApplication::palette().highlightedText());
			p.end();
			painter->drawPixmap(option->rect.topLeft(), arrow);
			return;
		}
		if (element == PE_FrameFocusRect && inFiles(widget)) return;
		const bool path = element == PE_PanelLineEdit && widget && widget->inherits("KUrlNavigator");
		if (path || (element == PE_PanelButtonCommand && widget && widget->inherits("KDEPrivate::KUrlNavigatorButton"))) {
			if (path && !(option->state & (State_MouseOver | State_HasFocus))) return;
			const int height = qMin(path ? 32 : 26, option->rect.height());
			painter->save();
			painter->setRenderHint(QPainter::Antialiasing);
			painter->setPen(Qt::NoPen);
			painter->setBrush(path ? QColor(0x24, 0x24, 0x24) : QColor(0x32, 0x32, 0x32));
			painter->drawRoundedRect(QRect(option->rect.left(), option->rect.top() + (option->rect.height() - height) / 2, option->rect.width(), height), 4, 4);
			painter->restore();
			return;
		}
		QProxyStyle::drawPrimitive(element, option, painter, widget);
	}
};

struct Plugin : QStylePlugin {
	Q_OBJECT
	Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "places.json")
public:
	QStyle *create(const QString &) override { return new Style; }
};
#include "places.moc"
