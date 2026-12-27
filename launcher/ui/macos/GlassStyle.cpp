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

#include "GlassStyle.h"

#include <QAbstractItemView>
#include <QAbstractSpinBox>
#include <QComboBox>
#include <QHeaderView>
#include <QLineEdit>
#include <QPainter>
#include <QPainterPath>
#include <QPlainTextEdit>
#include <QScrollArea>
#include <QStyleOption>
#include <QTextEdit>
#include <QToolBar>
#include <QToolButton>

namespace {
constexpr qreal FIELD_RADIUS = 6;
constexpr qreal PANEL_RADIUS = 9;
constexpr qreal ROW_RADIUS = 5;
constexpr int PANEL_PADDING = 5;

QColor withAlpha(QColor color, float alpha)
{
    color.setAlphaF(alpha);
    return color;
}

/// Lists and text views, which get a rounded panel. Their content stays clear of the corners thanks to the frame width.
bool isPanel(const QWidget* widget)
{
    if (qobject_cast<const QHeaderView*>(widget) || (widget && widget->window()->windowType() == Qt::Popup)) {
        return false;
    }
    return qobject_cast<const QAbstractItemView*>(widget) || qobject_cast<const QTextEdit*>(widget) ||
           qobject_cast<const QPlainTextEdit*>(widget);
}

/// Buttons that show an instance's icon and let the user pick another one.
bool isIconPicker(const QWidget* widget)
{
    const auto* button = qobject_cast<const QToolButton*>(widget);
    return button && button->iconSize().width() >= 48;
}

/// Line edits that draw their own frame, as opposed to the ones that are part of another control.
bool isField(const QWidget* widget)
{
    const auto* edit = qobject_cast<const QLineEdit*>(widget);
    return edit && edit->hasFrame() && !qobject_cast<const QComboBox*>(edit->parent());
}

void drawRoundedPanel(QPainter* painter, const QRectF& rect, qreal radius, const QBrush& fill, const QColor& border)
{
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setBrush(fill);
    painter->setPen(border);
    painter->drawRoundedRect(rect.adjusted(0.5, 0.5, -0.5, -0.5), radius, radius);
    painter->restore();
}

/// A selected row consists of one rectangle per column, only the outer ones have round corners.
void drawSelectedCell(QPainter* painter, const QStyleOptionViewItem& option)
{
    using Position = QStyleOptionViewItem::ViewItemPosition;
    const auto position = option.viewItemPosition;
    const bool single = position == Position::OnlyOne || position == Position::Invalid;
    const bool leading = single || position == Position::Beginning;
    const bool trailing = single || position == Position::End;

    // Push the corners that shouldn't be round out of the clip.
    QRectF rect = option.rect;
    painter->save();
    painter->setClipRect(option.rect, Qt::IntersectClip);
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(Qt::NoPen);
    painter->setBrush(option.palette.color(QPalette::Active, QPalette::Highlight));
    painter->drawRoundedRect(rect.adjusted(leading ? 0 : -2 * ROW_RADIUS, 0.5, trailing ? 0 : 2 * ROW_RADIUS, -0.5), ROW_RADIUS, ROW_RADIUS);
    painter->restore();
}
}  // namespace

GlassStyle::GlassStyle(QStyle* style) : HintOverrideProxyStyle(style) {}

void GlassStyle::polish(QWidget* widget)
{
    HintOverrideProxyStyle::polish(widget);
    // Pages are laid out directly on the window, without a box around them.
    if (auto* area = qobject_cast<QScrollArea*>(widget)) {
        area->setFrameShape(QFrame::NoFrame);
        area->viewport()->setAutoFillBackground(false);
    }
    // The contents of a scroll area show what is behind them, be it the window or the pane of a tab widget.
    if (const auto* area = qobject_cast<QScrollArea*>(widget->parentWidget() ? widget->parentWidget()->parentWidget() : nullptr);
        area && area->widget() == widget) {
        widget->setAutoFillBackground(false);
    }
    if (qobject_cast<QToolButton*>(widget) && qobject_cast<QToolBar*>(widget->parentWidget())) {
        // The default for these is tiny
        auto font = widget->font();
        font.setPointSize(12);
        widget->setFont(font);
    }
}

int GlassStyle::styleHint(StyleHint hint, const QStyleOption* option, const QWidget* widget, QStyleHintReturn* returnData) const
{
    // Use native pop-up menus
    if (hint == SH_ComboBox_Popup) {
        return QProxyStyle::styleHint(hint, option, widget, returnData);
    }
    // Stripes only help with telling apart rows that exist
    if (hint == SH_ItemView_PaintAlternatingRowColorsForEmptyArea) {
        return 0;
    }
    return HintOverrideProxyStyle::styleHint(hint, option, widget, returnData);
}

int GlassStyle::pixelMetric(PixelMetric metric, const QStyleOption* option, const QWidget* widget) const
{
    if (metric == PM_DefaultFrameWidth && isPanel(widget)) {
        return PANEL_PADDING;
    }
    if (metric == PM_ToolBarFrameWidth || metric == PM_ToolBarItemMargin) {
        return 4;
    }
    return HintOverrideProxyStyle::pixelMetric(metric, option, widget);
}

int GlassStyle::layoutSpacing(QSizePolicy::ControlType control1,
                              QSizePolicy::ControlType control2,
                              Qt::Orientation orientation,
                              const QStyleOption* option,
                              const QWidget* widget) const
{
    const int spacing = HintOverrideProxyStyle::layoutSpacing(control1, control2, orientation, option, widget);
    // The title of a group sits above its box, keep it away from the box before it.
    return control1 == QSizePolicy::GroupBox && orientation == Qt::Vertical ? spacing + 10 : spacing;
}

QRect GlassStyle::subElementRect(SubElement element, const QStyleOption* option, const QWidget* widget) const
{
    const auto rect = HintOverrideProxyStyle::subElementRect(element, option, widget);
    return element == SE_LineEditContents && isField(widget) && !qobject_cast<const QAbstractSpinBox*>(widget->parentWidget()) ? rect.adjusted(4, 0, -4, 0) : rect;
}

QSize GlassStyle::sizeFromContents(ContentsType type, const QStyleOption* option, const QSize& size, const QWidget* widget) const
{
    auto result = HintOverrideProxyStyle::sizeFromContents(type, option, size, widget);
    if (type == CT_LineEdit && isField(widget)) {
        result.setHeight(qMax(result.height(), 24));
    } else if (type == CT_ItemViewItem) {
        result.setHeight(qMax(result.height(), 24));
    }
    return result;
}

void GlassStyle::drawPrimitive(PrimitiveElement element, const QStyleOption* option, QPainter* painter, const QWidget* widget) const
{
    const auto text = option->palette.color(QPalette::Active, QPalette::Text);
    const bool enabled = option->state & State_Enabled;

    switch (element) {
        case PE_PanelLineEdit:
        case PE_FrameLineEdit:
            if (isField(widget)) {
                drawRoundedPanel(painter, option->rect, FIELD_RADIUS, withAlpha(text, enabled ? 0.07F : 0.03F), withAlpha(text, 0.1F));
                return;
            }
            break;
        case PE_PanelItemViewRow:
        case PE_PanelItemViewItem:
            if (const auto* item = qstyleoption_cast<const QStyleOptionViewItem*>(option); item && (item->state & State_Selected)) {
                // Views that select whole rows draw both of these on top of each other
                drawSelectedCell(painter, *item);
                return;
            }
            break;
        case PE_PanelButtonTool:
            if (option->state & (State_Sunken | State_On | State_Raised | State_MouseOver)) {
                const float fill = option->state & (State_Sunken | State_On) ? 0.18F : 0.09F;
                drawRoundedPanel(painter, option->rect, PANEL_RADIUS, withAlpha(text, enabled ? fill : 0.04F), Qt::transparent);
            }
            return;
        default:
            break;
    }
    HintOverrideProxyStyle::drawPrimitive(element, option, painter, widget);
}

void GlassStyle::drawControl(ControlElement element, const QStyleOption* option, QPainter* painter, const QWidget* widget) const
{
    const auto text = option->palette.color(QPalette::Active, QPalette::Text);

    switch (element) {
        case CE_ShapedFrame:
            if (isPanel(widget)) {
                const auto* view = static_cast<const QAbstractScrollArea*>(widget);
                drawRoundedPanel(painter, option->rect, PANEL_RADIUS, option->palette.color(view->viewport()->backgroundRole()),
                                 withAlpha(text, 0.09F));
                return;
            }
            break;
        case CE_ToolBar:
            // Just the buttons
            return;
        case CE_HeaderSection:
            if (const auto* header = qstyleoption_cast<const QStyleOptionHeader*>(option)) {
                painter->fillRect(header->rect, header->palette.color(QPalette::Base));
                const auto line = header->rect.adjusted(0, header->rect.height() - 1, 0, 0);
                painter->fillRect(line, withAlpha(text, 0.1F));
                return;
            }
            break;
        default:
            break;
    }
    HintOverrideProxyStyle::drawControl(element, option, painter, widget);
}

void GlassStyle::drawComplexControl(ComplexControl control, const QStyleOptionComplex* option, QPainter* painter, const QWidget* widget) const
{
    if (const auto* button = qstyleoption_cast<const QStyleOptionToolButton*>(option);
        control == CC_ToolButton && button && isIconPicker(widget)) {
        // Just the icon, until it is hovered
        auto panel = *button;
        panel.state.setFlag(State_Raised, false);
        if (!(panel.state & State_Enabled)) {
            panel.state.setFlag(State_MouseOver, false);
        }
        proxy()->drawPrimitive(PE_PanelButtonTool, &panel, painter, widget);
        proxy()->drawControl(CE_ToolButtonLabel, &panel, painter, widget);
        return;
    }
    HintOverrideProxyStyle::drawComplexControl(control, option, painter, widget);
}
