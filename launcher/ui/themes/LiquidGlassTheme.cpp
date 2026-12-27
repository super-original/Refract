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

#include "LiquidGlassTheme.h"

#include <QApplication>
#include <QObject>
#include <QStyleFactory>

#include "ui/macos/GlassStyle.h"

void LiquidGlassTheme::apply(bool /*initial*/)
{
    qApp->setStyleSheet(QString());
    QApplication::setStyle(new GlassStyle(QStyleFactory::create(qtTheme())));
    QApplication::setPalette(colorScheme());
}

QString LiquidGlassTheme::id()
{
    return "liquid_glass";
}

QString LiquidGlassTheme::name()
{
    return QObject::tr("Liquid Glass");
}

QString LiquidGlassTheme::tooltip()
{
    return QObject::tr("Native macOS controls in Refract's colors");
}

QPalette LiquidGlassTheme::colorScheme()
{
    QPalette palette;
    palette.setColor(QPalette::Window, QColor(34, 34, 34));
    palette.setColor(QPalette::WindowText, QColor(242, 242, 242));
    palette.setColor(QPalette::Base, QColor(28, 28, 28));
    palette.setColor(QPalette::AlternateBase, QColor(33, 33, 33));
    palette.setColor(QPalette::ToolTipBase, QColor(44, 44, 44));
    palette.setColor(QPalette::ToolTipText, QColor(242, 242, 242));
    palette.setColor(QPalette::Text, QColor(242, 242, 242));
    palette.setColor(QPalette::Button, QColor(58, 58, 58));
    palette.setColor(QPalette::ButtonText, QColor(242, 242, 242));
    palette.setColor(QPalette::BrightText, QColor(240, 107, 122));
    palette.setColor(QPalette::Link, QColor(150, 219, 89));
    palette.setColor(QPalette::LinkVisited, QColor(150, 219, 89));
    palette.setColor(QPalette::Highlight, QColor(150, 219, 89));
    palette.setColor(QPalette::Accent, QColor(150, 219, 89));
    palette.setColor(QPalette::HighlightedText, QColor(24, 28, 20));
    palette.setColor(QPalette::PlaceholderText, QColor(128, 128, 128));
    palette.setColor(QPalette::Light, QColor(70, 70, 70));
    palette.setColor(QPalette::Midlight, QColor(58, 58, 58));
    palette.setColor(QPalette::Mid, QColor(48, 48, 48));
    palette.setColor(QPalette::Dark, QColor(24, 24, 24));
    palette.setColor(QPalette::Shadow, QColor(12, 12, 12));
    return fadeInactive(palette, fadeAmount(), fadeColor());
}
