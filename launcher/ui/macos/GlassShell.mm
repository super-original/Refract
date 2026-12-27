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

#include "GlassShell.h"

#include <objc/runtime.h>

#include <QAction>
#include <QApplication>
#include <QFile>
#include <QLayout>
#include <QMenu>
#include <QPainter>
#include <QStyleHints>
#include <QWidget>
#include <QWindow>

#import "GlassBridge.h"

extern "C" id PLMakeHomeShell(void);
extern "C" id PLMakeSidebarShell(void);

@implementation PLAction
@end

@implementation PLPage
@end

@implementation PLImages
+ (NSImage*)glyphNamed:(NSString*)name size:(CGFloat)size
{
    QFile file(QStringLiteral(":/icons/liquid_glass/scalable/%1.svg").arg(QString::fromNSString(name)));
    if (!file.open(QFile::ReadOnly)) {
        return [[NSImage alloc] initWithSize:NSMakeSize(size, size)];
    }
    NSImage* image = [[NSImage alloc] initWithData:file.readAll().toNSData()];
    image.size = NSMakeSize(size, size);
    [image setTemplate:YES];
    return image;
}
@end

namespace {
NSString* const SHELL_WINDOW_ID = @"Refract.GlassShell";
bool followsSystem = false;
constexpr int INSPECTOR_WIDTH = 200;
constexpr int SIDEBAR_WIDTH = 190;

NSColor* toNSColor(const QColor& color)
{
    return [NSColor colorWithSRGBRed:color.redF() green:color.greenF() blue:color.blueF() alpha:color.alphaF()];
}

NSImage* toNSImage(const QImage& image, NSSize size)
{
    if (image.isNull()) {
        return nil;
    }
    CGImageRef cgImage = image.toCGImage();
    auto* result = [[NSImage alloc] initWithCGImage:cgImage size:size];
    CGImageRelease(cgImage);
    return result;
}

NSImage* toNSImage(const QIcon& icon, int size)
{
    // Our own line icons are tinted natively, everything else (logos, other icon themes) keeps its colors.
    if (QIcon::themeName() == "liquid_glass" && !icon.name().isEmpty() &&
        QFile::exists(QStringLiteral(":/icons/liquid_glass/scalable/%1.svg").arg(icon.name()))) {
        return [PLImages glyphNamed:icon.name().toNSString() size:size];
    }
    return toNSImage(icon.pixmap(QSize(size, size), 2.0).toImage(), NSMakeSize(size, size));
}

NSArray<NSString*>* toNSArray(const QStringList& strings)
{
    auto* result = [NSMutableArray<NSString*> new];
    for (const auto& string : strings) {
        [result addObject:string.toNSString()];
    }
    return result;
}

NSView* nativeView(QWidget* widget)
{
    return (__bridge NSView*)reinterpret_cast<void*>(widget->winId());
}

/// QNSView only reports Qt's own accessibility tree, which would hide the native views from VoiceOver.
void exposeOverlayToAccessibility(NSView* view)
{
    static bool done = false;
    if (done) {
        return;
    }
    done = true;

    SEL selector = @selector(accessibilityChildren);
    Method method = class_getInstanceMethod(view.class, selector);
    auto original = reinterpret_cast<NSArray* (*)(id, SEL)>(method_getImplementation(method));
    IMP replacement = imp_implementationWithBlock(^NSArray*(NSView* self) {
        NSArray* children = original(self, selector) ?: @[];
        if (![self.window.identifier isEqualToString:SHELL_WINDOW_ID] || self.window.contentView != self) {
            return children;
        }
        return [children arrayByAddingObjectsFromArray:NSAccessibilityUnignoredChildren(self.subviews)];
    });
    class_replaceMethod(view.class, selector, replacement, method_getTypeEncoding(method));
}
}  // namespace

struct GlassShell::Private {
    id<PLShell> shell = nil;
    __weak NSWindow* window = nil;

    id<PLHomeShell> home() const { return static_cast<id<PLHomeShell>>(shell); }
    id<PLSidebarShell> sidebar() const { return static_cast<id<PLSidebarShell>>(shell); }
};

GlassShell::GlassShell(QWidget* window, void* native, Qt::Edge edge, int paneWidth)
    : QObject(window), d(std::make_unique<Private>()), m_window(window), m_edge(edge), m_paneWidth(-1), m_visiblePaneWidth(paneWidth)
{
    d->shell = (__bridge_transfer id<PLShell>)native;

    window->setAttribute(Qt::WA_TranslucentBackground);
    window->setWindowFlag(Qt::ExpandedClientAreaHint);
    window->setWindowFlag(Qt::NoTitleBarBackgroundHint);
    window->installEventFilter(this);
    setPaneWidth(paneWidth);

    d->shell.onAction = ^(NSString* identifier) {
        const auto id = QString::fromNSString(identifier);
        // Leave the native event handler first, actions may well open a modal dialog.
        QMetaObject::invokeMethod(
            this,
            [this, id] {
                if (auto* action = m_bindings.value(id).action) {
                    action->trigger();
                }
            },
            Qt::QueuedConnection);
    };
    d->shell.menuProvider = ^NSMenu*(NSString* identifier) {
        const auto provider = m_bindings.value(QString::fromNSString(identifier)).menu;
        auto* menu = provider ? provider() : nullptr;
        return menu ? menu->toNSMenu() : nil;
    };
    d->shell.onPaneWidth = ^(CGFloat width) {
        setPaneWidth(qRound(width));
    };
    pushColors();
}

GlassShell::~GlassShell()
{
    d->shell.onAction = nil;
    d->shell.menuProvider = nil;
    d->shell.onPaneWidth = nil;
}

void GlassShell::attach()
{
    NSView* view = nativeView(m_window);
    NSWindow* window = view.window;
    if (!window || window == d->window) {
        return;
    }
    d->window = window;
    window.identifier = SHELL_WINDOW_ID;
    window.opaque = NO;
    window.backgroundColor = NSColor.clearColor;
    exposeOverlayToAccessibility(view);
    [d->shell attachToWindow:window inView:view];
    attached();
}

void GlassShell::setPaneWidth(int width)
{
    if (width == m_paneWidth) {
        return;
    }
    m_paneWidth = width;
    reservePaneSpace();
    m_window->update();
    emit paneWidthChanged(width);
}

void GlassShell::reservePaneSpace()
{
    m_window->setContentsMargins(m_edge == Qt::LeftEdge ? m_paneWidth : 0, 0, m_edge == Qt::RightEdge ? m_paneWidth : 0, 0);
}

void GlassShell::setPaneVisible(bool visible)
{
    const bool animated = d->window && m_window->isVisible();
    if (!animated) {
        setPaneWidth(visible ? m_visiblePaneWidth : 0);
    }
    [d->shell setPaneVisible:visible animated:animated];
}

void GlassShell::bind(const QString& id, QAction* action, const QString& title)
{
    auto& binding = m_bindings[id];
    binding.action = action;
    binding.title = title;
    connect(action, &QAction::changed, this, [this, id] { pushAction(id); });
    pushAction(id);
}

void GlassShell::bindMenu(const QString& id, std::function<QMenu*()> menu)
{
    m_bindings[id].menu = std::move(menu);
}

void GlassShell::pushAction(const QString& id)
{
    const auto& binding = m_bindings[id];
    auto title = binding.title.isEmpty() ? binding.action->text() : binding.title;
    title.remove('&');
    while (title.endsWith('.') || title.endsWith(u'…')) {
        title.chop(1);
    }

    auto* state = [PLAction new];
    state.identifier = id.toNSString();
    state.title = title.toNSString();
    state.toolTip = binding.action->toolTip().toNSString();
    state.enabled = binding.action->isEnabled();
    state.visible = binding.action->isVisible();
    state.checked = binding.action->isChecked();
    [d->shell updateAction:state];
}

void GlassShell::pushColors()
{
    const auto palette = m_window->palette();
    // Qt's version of the system's accent color is meant for the background of selected text
    auto* accent = followsSystem ? NSColor.controlAccentColor : toNSColor(palette.color(QPalette::Active, QPalette::Accent));
    [d->shell setAccent:accent background:toNSColor(palette.color(QPalette::Window))];
}

bool GlassShell::eventFilter(QObject* watched, QEvent* event)
{
    if (watched == m_window) {
        switch (event->type()) {
            case QEvent::Show:
            case QEvent::WinIdChange:
                if (m_window->internalWinId()) {
                    attach();
                }
                break;
            case QEvent::ContentsRectChange: {
                // Style sheets reset the margins of the widgets they apply to
                const auto margins = m_window->contentsMargins();
                if ((m_edge == Qt::LeftEdge ? margins.left() : margins.right()) != m_paneWidth) {
                    reservePaneSpace();
                }
                break;
            }
            case QEvent::PaletteChange:
                pushColors();
                break;
            case QEvent::Paint: {
                auto opaque = m_window->rect();
                m_edge == Qt::LeftEdge ? opaque.setLeft(m_paneWidth) : opaque.setRight(opaque.right() - m_paneWidth);
                QPainter painter(m_window);
                painter.fillRect(opaque, m_window->palette().window());
                // Tone down what shines through the glass, so that text on it stays readable over any wallpaper.
                auto backdrop = m_window->palette().color(QPalette::Window);
                backdrop = backdrop.darker(backdrop.lightnessF() < 0.5F ? 140 : 105);
                backdrop.setAlphaF(0.68F);
                painter.fillRect(m_edge == Qt::LeftEdge ? QRect(0, 0, m_paneWidth, m_window->height())
                                                        : QRect(opaque.right() + 1, 0, m_paneWidth, m_window->height()),
                                 backdrop);
                break;
            }
            default:
                break;
        }
    }
    return QObject::eventFilter(watched, event);
}

GlassHome::GlassHome(QWidget* window)
    : GlassShell(window, (__bridge_retained void*)PLMakeHomeShell(), Qt::RightEdge, INSPECTOR_WIDTH)
{
    // The instance list scrolls below the toolbar.
    window->setAttribute(Qt::WA_ContentsMarginsRespectsSafeArea, false);
}

void GlassHome::setInstance(const QString& name, const QImage& icon, bool selected, bool running)
{
    [d->home() setInstanceName:name.toNSString()
                          icon:toNSImage(icon, NSMakeSize(80, 80))
                      selected:selected
                       running:running];
}

void GlassHome::setDetails(const QStringList& lines)
{
    [d->home() setDetails:toNSArray(lines)];
}

void GlassHome::setAccount(const QString& name, const QImage& portrait)
{
    [d->home() setAccountName:name.toNSString() portrait:toNSImage(portrait, NSMakeSize(portrait.width() / 4.0, portrait.height() / 4.0))];
}

GlassSidebar::GlassSidebar(QWidget* window)
    : GlassShell(window, (__bridge_retained void*)PLMakeSidebarShell(), Qt::LeftEdge, SIDEBAR_WIDTH)
{
    d->sidebar().onSelect = ^(NSInteger row) {
        QMetaObject::invokeMethod(this, [this, row] { emit rowSelected(static_cast<int>(row)); }, Qt::QueuedConnection);
    };
}

void GlassSidebar::setPages(const QList<Page>& pages)
{
    auto* list = [NSMutableArray<PLPage*> new];
    for (const auto& page : pages) {
        auto* entry = [PLPage new];
        entry.title = page.title.toNSString();
        entry.image = toNSImage(page.icon, 20) ?: [NSImage new];
        entry.row = page.row;
        [list addObject:entry];
    }
    [d->sidebar() setPages:list];
}

void GlassSidebar::selectRow(int row)
{
    [d->sidebar() selectRow:row];
}

void GlassSidebar::setTitle(const QString& title, const QString& subtitle)
{
    m_title = title;
    m_subtitle = subtitle;
    pushTitle();
}

void GlassSidebar::pushTitle()
{
    [d->sidebar() setTitle:m_title.toNSString() subtitle:m_subtitle.toNSString()];
}

void GlassSidebar::setToolbarActions(const QStringList& ids)
{
    m_toolbarActions = ids;
    if (d->window) {
        [d->sidebar() setToolbarActions:toNSArray(ids)];
    }
}

void GlassSidebar::attached()
{
    // Qt sets its own title while the window is being shown
    QMetaObject::invokeMethod(this, &GlassSidebar::pushTitle, Qt::QueuedConnection);
    setToolbarActions(m_toolbarActions);

    // The title bar covers a part of the window now, which the layout didn't know when it calculated its minimum size.
    QMetaObject::invokeMethod(
        this,
        [this] {
            if (auto* layout = m_window->layout()) {
                layout->invalidate();
                layout->activate();
                m_window->resize(m_window->size().expandedTo(layout->totalMinimumSize()));
            }
        },
        Qt::QueuedConnection);
}

bool GlassSidebar::eventFilter(QObject* watched, QEvent* event)
{
    if (watched == m_window && event->type() == QEvent::WindowTitleChange) {
        // Qt is about to put its own title on the window, ours names the current page.
        QMetaObject::invokeMethod(this, &GlassSidebar::pushTitle, Qt::QueuedConnection);
    }
    return GlassShell::eventFilter(watched, event);
}

bool MacGlass::ownsBackground(const void* window)
{
    return [((__bridge NSWindow*)window).identifier isEqualToString:SHELL_WINDOW_ID];
}

void MacGlass::setAppearanceFor(const QColor& background, bool followSystem)
{
    followsSystem = followSystem;
    auto* hints = QGuiApplication::styleHints();
    if (followSystem) {
        hints->unsetColorScheme();
    } else {
        hints->setColorScheme(background.lightnessF() < 0.5F ? Qt::ColorScheme::Dark : Qt::ColorScheme::Light);
    }
}
