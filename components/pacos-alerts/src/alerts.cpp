// SPDX-License-Identifier: GPL-3.0-or-later
#include "alerts.h"

#include <QApplication>
#include <QCheckBox>
#include <QDialog>
#include <QDialogButtonBox>
#include <QGridLayout>
#include <QIcon>
#include <QLabel>
#include <QMessageBox>
#include <QMouseEvent>
#include <QPainter>
#include <QPushButton>
#include <QRegularExpression>
#include <QScrollArea>
#include <QScrollBar>
#include <QTextCursor>
#include <QTextDocument>
#include <QWindow>

#include <algorithm>
#include <libintl.h>
#include <memory>
#include <utility>

static constexpr int Width = 300;
static constexpr int WideWidth = 420;
static constexpr int IconSize = 64;
// A longer text scrolls.
static constexpr int TextHeight = 320;
static constexpr int Spacing = 10;
static constexpr int ButtonHeight = 32;
static constexpr int ButtonSpacing = 8;

Alerts::Alerts()
{
    qApp->installEventFilter(this);
}

// ---- which windows ----------------------------------------------------------

bool Alerts::isQuestion(const QDialog *dialog, const Parts &parts)
{
    if (qobject_cast<const QMessageBox *>(dialog) || dialog->inherits("KMessageDialog"))
        return true;
    // KMessageBox uses a plain QDialog, named after its kind.
    static const QRegularExpression names(QStringLiteral("^(question|warning|error|sorry|information)[A-Za-z]*$"));
    if (qstrcmp(dialog->metaObject()->className(), "QDialog") == 0 && names.match(dialog->objectName()).hasMatch())
        return true;
    // An app's own, such as Kate's about unsaved files: a sign, one text.
    const QSize icon = parts.icon ? parts.icon->pixmap().deviceIndependentSize().toSize() : QSize();
    return dialog->isModal() && parts.icon && !parts.text && icon.width() <= IconSize && icon.height() <= IconSize;
}

// Hidden by the app, not just not shown yet.
static bool isHiddenIn(const QWidget *widget, const QWidget *window)
{
    for (; widget && widget != window; widget = widget->parentWidget()) {
        if (widget->testAttribute(Qt::WA_WState_Hidden) && widget->testAttribute(Qt::WA_WState_ExplicitShowHide))
            return true;
    }
    return false;
}

bool Alerts::findParts(const QDialog *dialog, Parts &parts)
{
    const auto widgets = dialog->findChildren<QWidget *>();
    for (QWidget *widget : widgets) {
        // Starts hidden, with a button that unfolds it.
        if (widget->inherits("QMessageBoxDetailsText"))
            return false;
        if (isHiddenIn(widget, dialog))
            continue;
        if (auto *box = qobject_cast<QDialogButtonBox *>(widget)) {
            if (parts.buttons)
                return false;
            parts.buttons = box;
        } else if (auto *button = qobject_cast<QPushButton *>(widget)) {
            if (button->menu() || button->isCheckable() || !qobject_cast<QDialogButtonBox *>(button->parentWidget()))
                return false;
        } else if (auto *check = qobject_cast<QCheckBox *>(widget)) {
            if (parts.check)
                return false;
            parts.check = check;
        } else if (auto *label = qobject_cast<QLabel *>(widget)) {
            // KMessageBox shortens a very long text to the width it chose.
            if (label->movie() || label->buddy() || label->inherits("KSqueezedTextLabel"))
                return false;
            if (!label->pixmap().isNull()) {
                if (parts.icon)
                    return false;
                parts.icon = label;
            } else if (label->text().isEmpty()) {
                continue;
            } else if (!parts.title) {
                parts.title = label;
            } else if (!parts.text) {
                parts.text = label;
            } else {
                return false;
            }
        } else if (auto *scroll = qobject_cast<QScrollArea *>(widget)) {
            if (parts.scroll || !qobject_cast<QLabel *>(scroll->widget()))
                return false;
            parts.scroll = scroll;
        } else if (qstrcmp(widget->metaObject()->className(), "QWidget") != 0 && !(qobject_cast<QScrollBar *>(widget) && parts.scroll)) {
            return false;
        }
    }
    if (parts.scroll && (parts.text || parts.scroll->widget() != parts.title))
        return false;
    if (parts.text && parts.title->objectName() == QLatin1String("qt_msgbox_informativelabel"))
        std::swap(parts.title, parts.text);
    return parts.title && parts.buttons
        && (qobject_cast<QBoxLayout *>(dialog->layout()) || (qobject_cast<QGridLayout *>(dialog->layout()) && !parts.scroll));
}

// ---- the window -------------------------------------------------------------

void Alerts::unframe(QDialog *dialog)
{
    m_alerts.insert(dialog);
    connect(dialog, &QObject::destroyed, this, [this](QObject *object) {
        m_alerts.remove(object);
        m_arranged.remove(object);
    });
    dialog->overrideWindowFlags(dialog->windowFlags() | Qt::FramelessWindowHint);
    dialog->setAttribute(Qt::WA_TranslucentBackground);
    // Its native window was just made, with a title bar and without an alpha
    // channel; make it anew.
    QWindow *window = dialog->windowHandle();
    window->destroy();
    QSurfaceFormat format = window->format();
    format.setAlphaBufferSize(8);
    window->setFormat(format);
    window->setFlags(dialog->windowFlags());
    window->create();
}

void Alerts::dress(QDialog *dialog)
{
    if (QWindow *window = dialog->windowHandle()) {
        window->resize(dialog->size());
        blurBehind(window, m_glass.radius);
        castShadow(window, m_glass.radius);
    }
}

// ---- the layout -------------------------------------------------------------

static QString plainText(const QAbstractButton *button)
{
    // "Cancel" of "&Cancel", and of the "取消(&C)" of East Asian translations.
    static const QRegularExpression suffix(QStringLiteral("\\s*\\(&[^&]\\)"));
    QString text = button->text();
    text.remove(suffix);
    text.replace(QLatin1String("&&"), QString(QChar(0x1)));
    text.remove(QLatin1Char('&'));
    return text.replace(QChar(0x1), QLatin1Char('&'));
}

// KDE's question before emptying the Trash has the sign and icons of any
// deletion, so its button is known by its text, in KDE's translation.
static bool emptiesTrash(const QAbstractButton *button)
{
    static const QString text = QString::fromUtf8(dgettext("kio6", "@action:button\004Empty Trash")).section(QChar(4), -1);
    return plainText(button) == text;
}

static void dropSpacers(QLayout *layout)
{
    for (int i = layout->count() - 1; i >= 0; --i) {
        if (layout->itemAt(i)->spacerItem())
            delete layout->takeAt(i);
    }
}

// The layout that holds an item, itself or somewhere below.
static QLayout *layoutOf(QLayout *layout, const QWidget *widget)
{
    for (int i = 0; i < layout->count(); ++i) {
        QLayoutItem *item = layout->itemAt(i);
        if (item->widget() == widget)
            return layout;
        QLayout *inner = item->layout() ? item->layout() : item->widget() ? item->widget()->layout() : nullptr;
        if (QLayout *found = inner ? layoutOf(inner, widget) : nullptr)
            return found;
    }
    return nullptr;
}

// Makes the first paragraph of a text bold, and the rest regular: KDE stresses
// the last one instead, as in "This action cannot be undone."
static void stressQuestion(QLabel *label, int width)
{
    static const char *const done = "_pacosText";
    if (label->property(done).toString() == label->text())
        return;
    QTextDocument document;
    document.setDefaultFont(label->font());
    const bool rich = label->textFormat() == Qt::RichText || (label->textFormat() != Qt::PlainText && Qt::mightBeRichText(label->text()));
    if (rich)
        document.setHtml(label->text());
    else
        document.setPlainText(label->text());
    const QString text = document.toPlainText();
    const int end = int(text.indexOf(QLatin1Char('\n')));
    const bool alone = end < 0 || text.mid(end).trimmed().isEmpty();

    QFont bold = label->font();
    bold.setBold(true);
    const QFontMetrics metrics(bold);
    if (metrics.boundingRect(QRect(0, 0, width, 10000), Qt::TextWordWrap, alone ? text : text.left(end)).height() > 3 * metrics.lineSpacing())
        return;
    if (alone) {
        label->setFont(bold);
        return;
    }
    QTextCursor cursor(&document);
    QTextCharFormat weight;
    cursor.setPosition(end, QTextCursor::KeepAnchor);
    weight.setFontWeight(QFont::Bold);
    cursor.mergeCharFormat(weight);
    cursor.setPosition(end);
    cursor.movePosition(QTextCursor::End, QTextCursor::KeepAnchor);
    weight.setFontWeight(QFont::Normal);
    cursor.mergeCharFormat(weight);
    // The room of the layout between the paragraphs, not a blank line. From
    // the last one, so that the places of the others hold.
    static const QRegularExpression breaks(QStringLiteral("\\n+"));
    QList<QPair<int, int>> gaps;
    for (auto it = breaks.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        if (match.capturedLength() > 1 || match.capturedStart() == end)
            gaps.prepend({int(match.capturedStart()), int(match.capturedEnd())});
    }
    QTextBlockFormat apart;
    apart.setTopMargin(Spacing);
    for (const auto &gap : std::as_const(gaps)) {
        cursor.setPosition(gap.first);
        cursor.setPosition(gap.second, QTextCursor::KeepAnchor);
        cursor.removeSelectedText();
        if (!cursor.atEnd())
            cursor.insertBlock(apart);
    }
    label->setTextFormat(Qt::RichText);
    label->setText(document.toHtml());
    label->setProperty(done, label->text());
}

void Alerts::arrange(QDialog *dialog)
{
    Parts parts;
    if (!findParts(dialog, parts))
        return;
    m_arranged.insert(dialog);

    m_glass = Glass::current();
    m_inset = std::max(16, m_glass.radius / 2);

    if (parts.icon) {
        // The standard signs again, at their new size, or the Trash where it
        // is about that; an icon of the app's own stays as it is.
        const auto buttons = parts.buttons->buttons();
        const bool trash = std::any_of(buttons.cbegin(), buttons.cend(), emptiesTrash);
        const QPixmap pixmap = parts.icon->pixmap();
        const QImage image = pixmap.toImage();
        for (const char *name : {"dialog-warning", "dialog-question", "dialog-information", "dialog-error"}) {
            const QIcon icon = QIcon::fromTheme(QLatin1String(name));
            if (icon.pixmap(pixmap.deviceIndependentSize().toSize(), pixmap.devicePixelRatio()).toImage() == image) {
                parts.icon->setPixmap((trash ? QIcon::fromTheme(QStringLiteral("user-trash-full"), icon) : icon)
                                          .pixmap(QSize(IconSize, IconSize), pixmap.devicePixelRatio()));
                break;
            }
        }
        parts.icon->setContentsMargins(0, 0, 0, 0);
        parts.icon->setAlignment(Qt::AlignCenter);
        parts.icon->setFixedSize(parts.icon->pixmap().deviceIndependentSize().toSize());
    }

    if (auto *grid = qobject_cast<QGridLayout *>(dialog->layout())) {
        // QMessageBox needs its grid, so it stays, with one column. Each part
        // moves with the layout it may be in, as the text of Kate's question.
        for (int column = 0; column < grid->columnCount(); ++column) {
            grid->setColumnStretch(column, 0);
            grid->setColumnMinimumWidth(column, 0);
        }
        QList<QLayoutItem *> items, column;
        while (grid->count() > 0)
            items << grid->takeAt(0);
        for (QWidget *part : std::initializer_list<QWidget *>{parts.icon, parts.title, parts.text, parts.check, parts.buttons}) {
            for (QLayoutItem *item : std::as_const(items)) {
                QLayout *inner = part && item->layout() ? layoutOf(item->layout(), part) : nullptr;
                if (!part || (item->widget() != part && !inner))
                    continue;
                if (inner)
                    inner->setAlignment(part, Qt::AlignHCenter);
                if (!column.contains(item))
                    column << item;
            }
        }
        for (QLayoutItem *item : std::as_const(items)) {
            if (item->spacerItem())
                delete item;
            else if (!column.contains(item))
                column << item; // hidden
        }
        for (int row = 0; row < column.size(); ++row)
            grid->addItem(column[row], row, 0, 1, 1, column[row]->widget() ? Qt::AlignHCenter : Qt::Alignment());
        grid->setHorizontalSpacing(0);
        grid->setVerticalSpacing(Spacing);
    } else if (auto *rows = qobject_cast<QBoxLayout *>(dialog->layout())) {
        // KMessageBox: the row of the icon and the text turns upright.
        rows->setSpacing(Spacing);
        rows->setAlignment(parts.buttons, Qt::AlignHCenter);
        QWidget *title = parts.title;
        if (parts.scroll) {
            title = parts.scroll;
            parts.scroll->setFrameShape(QFrame::NoFrame);
            parts.scroll->viewport()->setAutoFillBackground(false);
            parts.title->setAutoFillBackground(false);
        }
        QLayout *text = layoutOf(rows, title);
        if (auto *row = qobject_cast<QBoxLayout *>(text)) {
            row->setDirection(QBoxLayout::TopToBottom);
            row->setSpacing(Spacing);
            dropSpacers(row);
            for (int i = 0; i < row->count(); ++i)
                row->setStretch(i, 0);
            row->setAlignment(title, Qt::AlignHCenter);
        }
        QLayout *icon = parts.icon ? layoutOf(rows, parts.icon) : nullptr;
        if (icon) {
            dropSpacers(icon);
            icon->setAlignment(parts.icon, Qt::AlignHCenter);
        }
        if (QLayout *check = parts.check ? layoutOf(rows, parts.check) : nullptr) {
            check->setSpacing(Spacing);
            check->setAlignment(parts.check, Qt::AlignHCenter);
        }
    }
    dialog->layout()->setSizeConstraint(QLayout::SetNoConstraint);
    dialog->layout()->setContentsMargins(m_inset, m_inset, m_inset, m_inset);
    parts.buttons->setContentsMargins(0, 6, 0, 0);

    // The question in bold, unless it is long and stands alone.
    if (parts.text) {
        QFont bold = parts.title->font();
        bold.setBold(true);
        parts.title->setFont(bold);
    } else {
        stressQuestion(parts.title, Width - 2 * m_inset);
    }
    fit(dialog);
}

// How far to the right a button goes, and how far up in a column.
static int rank(const QDialogButtonBox *box, QAbstractButton *button)
{
    switch (box->buttonRole(button)) {
    case QDialogButtonBox::AcceptRole:
    case QDialogButtonBox::YesRole:
    case QDialogButtonBox::ApplyRole:
        return 3;
    case QDialogButtonBox::DestructiveRole:
    case QDialogButtonBox::ActionRole:
        return 2;
    case QDialogButtonBox::NoRole:
        return 1;
    default:
        return 0;
    }
}

void Alerts::fit(QDialog *dialog)
{
    Parts parts;
    if (!findParts(dialog, parts))
        return;

    int width = Width;
    const auto textHeight = [&](QLabel *label, int width) {
        label->setWordWrap(true);
        label->setContentsMargins(0, 0, 0, 0);
        label->setIndent(0);
        label->setAlignment(Qt::AlignHCenter | Qt::AlignTop);
        label->setMinimumSize(0, 0);
        label->setMaximumSize(QWIDGETSIZE_MAX, QWIDGETSIZE_MAX);
        return label->heightForWidth(width);
    };
    const auto allText = [&](int width) {
        return textHeight(parts.title, width) + (parts.text ? textHeight(parts.text, width) : 0);
    };
    // A long text gets a wider panel, and if it is still long, straight lines.
    const int longText = 8 * parts.title->fontMetrics().lineSpacing();
    Qt::Alignment alignment = Qt::AlignHCenter;
    if (allText(width - 2 * m_inset) > longText) {
        width = WideWidth;
        if (allText(width - 2 * m_inset) > longText)
            alignment = Qt::AlignLeft;
    }
    if (parts.check)
        width = std::max(width, parts.check->sizeHint().width() + 2 * m_inset);
    const int room = width - 2 * m_inset;
    for (QLabel *label : {parts.title, parts.text}) {
        if (!label)
            continue;
        const int height = textHeight(label, room);
        label->setAlignment(alignment | Qt::AlignTop);
        if (!parts.scroll) {
            label->setFixedSize(room, height);
            continue;
        }
        const bool scrolls = height > TextHeight;
        const int bar = scrolls ? parts.scroll->verticalScrollBar()->sizeHint().width() : 0;
        parts.scroll->setWidgetResizable(false);
        parts.scroll->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
        parts.scroll->setVerticalScrollBarPolicy(scrolls ? Qt::ScrollBarAsNeeded : Qt::ScrollBarAlwaysOff);
        parts.scroll->setFixedSize(room, std::min(height, TextHeight));
        label->setFixedSize(room - bar, textHeight(label, room - bar));
        label->setAlignment(alignment | Qt::AlignTop);
    }

    QList<QAbstractButton *> buttons;
    for (QAbstractButton *button : parts.buttons->buttons()) {
        if (!isHiddenIn(button, dialog))
            buttons << button;
    }
    auto *row = qobject_cast<QBoxLayout *>(parts.buttons->layout());
    if (row && !buttons.isEmpty()) {
        std::stable_sort(buttons.begin(), buttons.end(), [&](QAbstractButton *a, QAbstractButton *b) {
            return rank(parts.buttons, a) < rank(parts.buttons, b);
        });
        int widest = 0;
        for (QAbstractButton *button : std::as_const(buttons))
            widest = std::max(widest, button->fontMetrics().horizontalAdvance(plainText(button)) + 24);
        const int half = (room - ButtonSpacing) / 2;
        const bool column = buttons.size() > 2 || (buttons.size() == 2 && widest > half);
        if (column)
            std::reverse(buttons.begin(), buttons.end());
        while (row->count() > 0)
            delete row->takeAt(0);
        row->setDirection(column ? QBoxLayout::TopToBottom : QBoxLayout::LeftToRight);
        row->setSpacing(ButtonSpacing);
        for (QAbstractButton *button : std::as_const(buttons)) {
            button->setFixedSize(column || buttons.size() == 1 ? room : half, ButtonHeight);
            button->setAttribute(Qt::WA_Hover);
            row->addWidget(button);
            if (!m_buttons.contains(button)) {
                m_buttons.insert(button);
                connect(button, &QObject::destroyed, this, [this](QObject *object) { m_buttons.remove(object); });
            }
        }
    }

    dialog->setMinimumSize(0, 0);
    dialog->setMaximumSize(QWIDGETSIZE_MAX, QWIDGETSIZE_MAX);
    dialog->layout()->invalidate();
    dialog->layout()->activate();
    dialog->setFixedSize(width, dialog->layout()->totalSizeHint().height());
    dialog->layout()->activate();
    QCoreApplication::removePostedEvents(dialog, QEvent::LayoutRequest);
}

// ---- drawing ----------------------------------------------------------------

static QColor faded(QColor color, qreal alpha)
{
    color.setAlphaF(std::min(1.0, alpha));
    return color;
}

// The glass of the Dock and launchpad (FrostedSheen.qml).
void Alerts::paintGlass(QWidget *dialog) const
{
    const QRectF rect(dialog->rect());
    const QColor glass = dialog->palette().color(QPalette::Window);
    const bool light = qGray(glass.rgb()) > 127;
    QPainter p(dialog);
    p.setRenderHint(QPainter::Antialiasing);
    p.setPen(Qt::NoPen);
    p.setBrush(faded(glass, m_glass.opacity));
    p.drawRoundedRect(rect, m_glass.radius, m_glass.radius);
    if (m_glass.highlight > 0) {
        QLinearGradient sheen(0, 0, 0, rect.height());
        sheen.setColorAt(0, faded(Qt::white, (light ? 0.22 : 0.09) * m_glass.highlight));
        sheen.setColorAt(0.45, faded(Qt::white, 0));
        p.setBrush(sheen);
        p.drawRoundedRect(rect.adjusted(1, 1, -1, -1), m_glass.radius - 1, m_glass.radius - 1);
        p.setBrush(Qt::NoBrush);
        p.setPen(faded(Qt::white, (light ? 0.5 : 0.2) * m_glass.highlight));
        p.drawRoundedRect(rect.adjusted(1.5, 1.5, -1.5, -1.5), m_glass.radius - 1.5, m_glass.radius - 1.5);
    }
    p.setBrush(Qt::NoBrush);
    p.setPen(faded(Qt::black, light ? 0.12 : 0.45));
    p.drawRoundedRect(rect.adjusted(0.5, 0.5, -0.5, -0.5), m_glass.radius - 0.5, m_glass.radius - 0.5);
}

void Alerts::paintButton(QPushButton *button) const
{
    const QPalette palette = button->palette();
    // The one Enter presses.
    const bool strong = button->isDefault() && button->isEnabled();
    // Concentric with the panel, as far as the height allows.
    const qreal radius = std::min(ButtonHeight / 2, std::max(6, m_glass.radius - m_inset));
    QPainter p(button);
    p.setRenderHint(QPainter::Antialiasing);
    p.setPen(Qt::NoPen);
    p.setBrush(strong ? palette.color(QPalette::Highlight)
                      : faded(palette.color(QPalette::WindowText), button->underMouse() && button->isEnabled() ? 0.18 : 0.12));
    p.setOpacity(button->isDown() ? 0.75 : 1);
    p.drawRoundedRect(QRectF(button->rect()), radius, radius);
    if (button->hasFocus() && !strong && button->window()->testAttribute(Qt::WA_KeyboardFocusChange)) {
        p.setBrush(Qt::NoBrush);
        p.setPen(QPen(palette.color(QPalette::Highlight), 2));
        p.drawRoundedRect(QRectF(button->rect()).adjusted(1, 1, -1, -1), radius - 1, radius - 1);
    }
    p.setPen(strong ? palette.color(QPalette::HighlightedText)
                    : palette.color(button->isEnabled() ? QPalette::Active : QPalette::Disabled, QPalette::WindowText));
    p.setFont(button->font());
    p.drawText(button->rect(), Qt::AlignCenter, button->fontMetrics().elidedText(plainText(button), Qt::ElideRight, button->width() - 12));
}

// ---- events -----------------------------------------------------------------

bool Alerts::eventFilter(QObject *object, QEvent *event)
{
    switch (event->type()) {
    case QEvent::WinIdChange:
    case QEvent::Polish: {
        // The first steps of showing a dialog, when its contents are complete:
        // its native window is made, then it is polished. An app may have done
        // one of them before, so both are watched. Later it is too late:
        // renewing the window would hide it again.
        auto *dialog = qobject_cast<QDialog *>(object);
        Parts parts;
        if (dialog && !m_alerts.contains(dialog) && dialog->isWindow() && dialog->windowHandle() && dialog->windowHandle()->handle()
            && !(dialog->windowFlags() & Qt::FramelessWindowHint) && findParts(dialog, parts) && isQuestion(dialog, parts))
            unframe(dialog);
        return false;
    }
    case QEvent::Show: {
        if (object == m_showing || !m_alerts.contains(object))
            return false;
        auto *dialog = static_cast<QDialog *>(object);
        // The window's own handling of the event first: QMessageBox adds
        // buttons and sets its size there.
        QObject *outer = std::exchange(m_showing, dialog);
        QCoreApplication::sendEvent(dialog, event);
        m_showing = outer;
        // Each time, as QMessageBox lays itself out again for a new text.
        arrange(dialog);
        dress(dialog);
        // Tab follows the buttons on screen. Only after the dialog has picked
        // its default button, by the order of the app, which then keeps the
        // focus.
        QMetaObject::invokeMethod(dialog, [dialog] {
            auto *box = dialog->findChild<QDialogButtonBox *>();
            const auto buttons = dialog->findChildren<QPushButton *>();
            for (QPushButton *button : buttons) {
                if (button->isDefault() && !dialog->focusWidget())
                    button->setFocus();
            }
            QWidget *previous = nullptr;
            for (int i = 0; box && i < box->layout()->count(); ++i) {
                QWidget *button = box->layout()->itemAt(i)->widget();
                if (previous && button)
                    QWidget::setTabOrder(previous, button);
                previous = button;
            }
        }, Qt::QueuedConnection);
        return true;
    }
    case QEvent::Paint:
        if (m_arranged.contains(object))
            paintGlass(static_cast<QWidget *>(object));
        else if (m_buttons.contains(object)) {
            paintButton(static_cast<QPushButton *>(object));
            return true;
        }
        return false;
    case QEvent::LayoutRequest:
        // QMessageBox would set its own size again.
        if (!m_arranged.contains(object))
            return false;
        fit(static_cast<QDialog *>(object));
        return true;
    case QEvent::Resize:
        if (m_arranged.contains(object)) {
            if (QWindow *window = static_cast<QWidget *>(object)->windowHandle())
                blurBehind(window, m_glass.radius);
        }
        return false;
    case QEvent::MouseButtonPress:
        // It has no title bar to move it by.
        if (m_arranged.contains(object) && static_cast<QMouseEvent *>(event)->button() == Qt::LeftButton) {
            if (QWindow *window = static_cast<QWidget *>(object)->windowHandle())
                window->startSystemMove();
        }
        return false;
    default:
        return false;
    }
}
