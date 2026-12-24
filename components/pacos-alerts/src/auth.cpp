// SPDX-License-Identifier: GPL-3.0-or-later
// Loaded by KDE's authentication agent only: offers it the PacOS window
// (qml/QuickAuthDialog.qml) in place of its own. The agent looks for its
// window anew each time it asks for a password, so the offer can be made, or
// not, before the first time.
#include "glass.h"

#include <QCoreApplication>
#include <QEvent>
#include <QFile>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QSet>
#include <QTimer>
#include <QWindow>
#include <QtPlugin>

// The glass, for the window.
class GlassValues : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int radius READ radius CONSTANT)
    Q_PROPERTY(double opacity READ opacity CONSTANT)
    Q_PROPERTY(double highlight READ highlight CONSTANT)

public:
    int radius() const { return m_glass.radius; }
    double opacity() const { return m_glass.opacity; }
    double highlight() const { return m_glass.highlight; }

private:
    const Glass m_glass = Glass::current();
};

#define PacOSAlertsAuth_iid "local.pacos.AlertsAuth"

static void offerWindow() { Q_INIT_RESOURCE(pacosauthwindow); }
static void withdrawWindow() { Q_CLEANUP_RESOURCE(pacosauthwindow); }

class AuthWindow : public QObject
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID PacOSAlertsAuth_iid)

public:
    AuthWindow()
    {
        // Loading the plugin has made the offer already. A window the agent
        // cannot use would leave the user without a way to authenticate, so
        // take it back until it is known to fit.
        const QString window = QStringLiteral(":/qml/+linux/QuickAuthDialog.qml");
        const QSet<QString> ours = interfaceOf(window);
        withdrawWindow();
        QTimer::singleShot(0, this, [this, ours] {
            const QSet<QString> theirs = interfaceOf(QStringLiteral(":/qml/QuickAuthDialog.qml"));
            if (theirs.isEmpty() || !ours.contains(theirs)) {
                qWarning("PacOS Alerts: this version of the authentication agent has another interface; its own window stays.");
                return;
            }
            qmlRegisterSingletonType<GlassValues>("org.pacos.alerts", 1, 0, "Glass", [](QQmlEngine *, QJSEngine *) -> QObject * {
                return new GlassValues;
            });
            offerWindow();
            QQmlEngine engine;
            const QQmlComponent component(&engine, QUrl(QStringLiteral("qrc:/qml/+linux/QuickAuthDialog.qml")), QQmlComponent::PreferSynchronous);
            if (!component.isReady()) {
                withdrawWindow();
                qWarning("PacOS Alerts: %s", qPrintable(component.errorString()));
                return;
            }
            qApp->installEventFilter(this);
        });
    }

    bool eventFilter(QObject *object, QEvent *event) override
    {
        if ((event->type() == QEvent::Show || event->type() == QEvent::Resize) && object->isWindowType()
            && object->objectName() == QLatin1String("pacosAuthDialog")) {
            auto *window = static_cast<QWindow *>(object);
            const int radius = Glass::current().radius;
            blurBehind(window, radius);
            if (event->type() == QEvent::Show)
                castShadow(window, radius);
        }
        return false;
    }

private:
    // The properties, signals and functions a QML file declares at its root,
    // by the indentation of KDE's code style, which both files follow.
    static QSet<QString> interfaceOf(const QString &path)
    {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly))
            return {};
        static const QRegularExpression declaration(
            QStringLiteral("^    (?:(property) (?:alias|[\\w.<>]+) (\\w+)|(signal|function) (\\w+))"), QRegularExpression::MultilineOption);
        QSet<QString> names;
        for (auto it = declaration.globalMatch(QString::fromUtf8(file.readAll())); it.hasNext();) {
            const auto match = it.next();
            names << match.captured(1) + match.captured(2) + match.captured(3) + match.captured(4);
        }
        return names;
    }
};

#include "auth.moc"
