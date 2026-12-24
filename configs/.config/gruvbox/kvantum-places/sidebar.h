// The rows of KDE's sidebar: evenly spaced, one step lighter under the pointer, like in eww. A disk shows a ring
// and its free space, like the battery in eww, instead of a bar.
// KDE's own delegate stays in charge of everything else (heights, what is hidden, where a click ejects a disk). It has to
// stay the delegate of the view, because KDE takes it from there on every click: this one is only set for the column.
#include <QAbstractItemModel>
#include <QApplication>
#include <QElapsedTimer>
#include <QHash>
#include <QIcon>
#include <QListView>
#include <QPointer>
#include <QThreadPool>
#include <QLocale>
#include <QPainter>
#include <QRegularExpression>
#include <QStorageInfo>
#include <QStyledItemDelegate>
#include <QUrl>

struct Sidebar : QStyledItemDelegate {
	static constexpr int Row = 34, Disk = 50, Icon = 20, Inset = 12, Gap = 11;
	// from KFilePlacesModel
	enum { Url = 0x069CD12B, Hidden = 0x0741CAAC, IsDisk = 0x1548C5C4, Group = 0x0a5b64ee, CanEject = 0x032EDCCE, NotMounted = 0x059A935D, Mounting = 0x023FFD93 };

	QListView *view;
	Sidebar(QListView *view) : QStyledItemDelegate(view), view(view) {}

	QSize sizeHint(const QStyleOptionViewItem &option, const QModelIndex &index) const override {
		QSize size = view->itemDelegate()->sizeHint(option, index);
		if (isDisk(index)) size.rheight() += Disk - Row;
		return size;
	}

	static bool isDisk(const QModelIndex &index) { return index.data(IsDisk).toBool() || index.data(NotMounted).toBool(); }

	bool helpEvent(QHelpEvent *event, QAbstractItemView *v, const QStyleOptionViewItem &option, const QModelIndex &index) override {
		return view->itemDelegate()->helpEvent(event, v, option, index);
	}

	bool startsGroup(const QModelIndex &index) const {
		if (view->isRowHidden(index.row())) return false;
		for (int row = index.row() - 1; row >= 0; row--)
			if (!view->isRowHidden(row)) return index.siblingAtRow(row).data(Group) != index.data(Group);
		return true;
	}

	struct Space { qint64 total = 0, free = 0; QString root; QElapsedTimer age; };
	// asked for in the background, since a network drive that is gone can take long to answer
	Space space(const QString &path) const {
		static QHash<QString, Space> all;
		Space &s = all[path];
		if (!s.age.isValid() || s.age.elapsed() > 10000) {
			s.age.start();
			QThreadPool::globalInstance()->start([path, list = QPointer<QListView>(view)] {
				const QStorageInfo info(path);
				QMetaObject::invokeMethod(qApp, [path, list, total = info.bytesTotal(), free = info.bytesAvailable(), root = info.rootPath()] {
					Space &s = all[path];
					const bool changed = s.total != total || s.free != free;
					s.total = total, s.free = free, s.root = root;
					if (list && changed) list->viewport()->update();
				});
			});
		}
		return s;
	}

	void paint(QPainter *painter, const QStyleOptionViewItem &option, const QModelIndex &index) const override {
		const QColor cream(0xeb, 0xdb, 0xb2), second(0xa8, 0x99, 0x84);
		painter->save();
		painter->setRenderHint(QPainter::Antialiasing);
		QRect row = option.rect;
		QFont font = option.font, small = option.font;
		small.setPointSizeF(option.font.pointSizeF() - 1.75);

		if (startsGroup(index)) {
			const int height = view->fontMetrics().height() + 3 * (4 + view->spacing()); // as KDE counts it
			QFont label = small;
			label.setWeight(QFont::DemiBold);
			painter->setFont(label);
			painter->setPen(second);
			painter->drawText(row.adjusted(Inset, 0, -Inset, 0).adjusted(0, 0, 0, height - 6 - row.height()), Qt::AlignLeft | Qt::AlignBottom, index.data(Group).toString());
			row.setTop(row.top() + height);
		}
		if (index.data(Hidden).toBool()) painter->setOpacity(0.5);
		if (option.state & QStyle::State_Selected) {
			painter->setPen(Qt::NoPen);
			painter->setBrush(QColor(0x33, 0x33, 0x33));
			painter->drawRoundedRect(row, 4, 4);
		}
		// not while it is over the heading, which is part of the row for Qt
		else if (option.state & QStyle::State_MouseOver && row.contains(view->viewport()->mapFromGlobal(QCursor::pos()))) {
			painter->setPen(Qt::NoPen);
			painter->setBrush(QColor(0x2a, 0x29, 0x27));
			painter->drawRoundedRect(row, 4, 4);
		}

		const QRect icon(row.left() + Inset, row.top() + (row.height() - Icon) / 2, Icon, Icon);
		QRect text(icon.right() + 1 + Gap, row.top(), 0, row.height());
		text.setRight(row.right() - Inset);
		if (index.data(CanEject).toBool()) {
			const int size = view->style()->pixelMetric(QStyle::PM_SmallIconSize, nullptr, view);
			const QRect eject(row.right() - 4 - size, row.top() + (row.height() - size) / 2, size, size);
			QIcon::fromTheme("media-eject").paint(painter, eject);
			text.setRight(eject.left() - 6);
		}

		QString name = index.data().toString();
		const QUrl url = index.data(Url).toUrl();
		const bool tall = row.height() >= Disk - 4 && isDisk(index);
		const Space s = tall && url.isLocalFile() ? space(url.toLocalFile()) : Space();
		QString detail;
		if (tall) {
			// "90.0 GiB Internal Drive (nvme0n1p2)" is what a disk without a name is called
			static const QRegularExpression unnamed("^([\\d.,]+ [KMGT]i?B) .*\\(.*\\)$");
			const auto match = unnamed.match(name);
			if (match.hasMatch()) {
				const QString last = s.root.section('/', -1);
				name = s.root == "/" ? QString("System drive") : last.isEmpty() ? match.captured(1) + " drive" : last.left(1).toUpper() + last.mid(1) + " drive";
			}
			const int doing = index.data(Mounting).toInt();
			detail = doing == 1 ? "Mounting" : doing == 3 ? "Ejecting" : index.data(NotMounted).toBool() ? "Not mounted" : "";
		}
		if (s.total > 0) {
			if (detail.isEmpty()) detail = QLocale().formattedDataSize(s.free, 0, QLocale::DataSizeSIFormat) + " free";
			const double used = 1 - double(s.free) / s.total;
			const QRectF ring = QRectF(icon).adjusted(0.5, 0.5, -0.5, -0.5);
			painter->setBrush(Qt::NoBrush);
			painter->setPen(QPen(QColor(0x3b, 0x39, 0x33), 3));
			painter->drawEllipse(ring);
			painter->setPen(QPen(used > 0.95 ? QColor(0xd5, 0x7b, 0x76) : QColor(0xcd, 0xbb, 0x95), 3, Qt::SolidLine, Qt::FlatCap));
			painter->drawArc(ring, 90 * 16, -qRound(used * 360 * 16));
		} else {
			index.data(Qt::DecorationRole).value<QIcon>().paint(painter, icon);
		}
		if (!detail.isEmpty()) {
			painter->setFont(small);
			painter->setPen(second);
			const QRect lower(text.left(), row.top() + row.height() / 2 + 2, text.width(), row.height() / 2);
			painter->drawText(lower, Qt::AlignLeft | Qt::AlignTop, detail);
			text.setBottom(row.top() + row.height() / 2 + 1);
		}
		painter->setFont(font);
		painter->setPen(cream);
		painter->drawText(text, Qt::AlignLeft | (!detail.isEmpty() ? Qt::AlignBottom : Qt::AlignVCenter), QFontMetrics(font).elidedText(name, Qt::ElideRight, text.width()));
		painter->restore();
	}
};
