// SPDX-License-Identifier: GPL-3.0-only
/*
 *  Prism Launcher - Minecraft Launcher
 *
 *  This program is free software: you can redistribute it and/or modify
 *  it under the terms of the GNU General Public License as published by
 *  the Free Software Foundation, version 3.
 *
 *  This program is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *  GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License
 *  along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#pragma once

#include <QColor>
#include <QIcon>
#include <QImage>
#include <QList>
#include <QMap>
#include <QObject>
#include <QStringList>
#include <functional>
#include <memory>

class QAction;
class QMenu;
class QWidget;

/// Native macOS chrome (toolbar and a Liquid Glass pane) around a Qt window.
///
/// Qt keeps drawing the content. The space covered by the glass pane is reserved with the window's contents margins and left transparent,
/// so the system can show what is behind the window through it.
class GlassShell : public QObject {
    Q_OBJECT
   public:
    ~GlassShell() override;

    /// Mirrors an action into the native UI. An empty title uses the action's own text.
    void bind(const QString& id, QAction* action, const QString& title = {});
    /// The menu is looked up each time it's needed, so it may be replaced or rebuilt.
    void bindMenu(const QString& id, std::function<QMenu*()> menu);

    int paneWidth() const { return m_paneWidth; }
    void setPaneVisible(bool visible);

   signals:
    void paneWidthChanged(int width);

   protected:
    GlassShell(QWidget* window, void* native, Qt::Edge edge, int paneWidth);

    bool eventFilter(QObject* watched, QEvent* event) override;
    virtual void attached() {}
    void attach();

    struct Private;
    std::unique_ptr<Private> d;
    QWidget* m_window;

   private:
    void setPaneWidth(int width);
    void reservePaneSpace();
    void pushAction(const QString& id);
    void pushColors();

    struct Binding {
        QAction* action = nullptr;
        QString title;
        std::function<QMenu*()> menu;
    };
    QMap<QString, Binding> m_bindings;
    Qt::Edge m_edge;
    int m_paneWidth;
    int m_visiblePaneWidth;
};

/// The launcher's main window.
class GlassHome : public GlassShell {
    Q_OBJECT
   public:
    explicit GlassHome(QWidget* window);

    void setInstance(const QString& name, const QImage& icon, bool selected, bool running);
    /// Right aligned lines at the bottom of the inspector, the first one is emphasised.
    void setDetails(const QStringList& lines);
    void setAccount(const QString& name, const QImage& portrait);
};

/// Windows built around a PageContainer.
class GlassSidebar : public GlassShell {
    Q_OBJECT
   public:
    explicit GlassSidebar(QWidget* window);

    struct Page {
        QString title;
        QIcon icon;
        int row;
    };
    void setPages(const QList<Page>& pages);
    void selectRow(int row);
    void setTitle(const QString& title, const QString& subtitle);
    void setToolbarActions(const QStringList& ids);

   signals:
    void rowSelected(int row);

   protected:
    bool eventFilter(QObject* watched, QEvent* event) override;
    void attached() override;

   private:
    void pushTitle();

    QString m_title;
    QString m_subtitle;
    QStringList m_toolbarActions;
};

namespace MacGlass {
/// Whether this window's background belongs to a GlassShell. Takes an NSWindow.
bool ownsBackground(const void* window);
/// Uses the light or dark variant of the system UI, so that native controls match the theme.
void setAppearanceFor(const QColor& background, bool followSystem);
}  // namespace MacGlass
