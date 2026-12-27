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

#include "SkinPortrait.h"

#include <QMatrix4x4>
#include <QPainter>
#include <QVector3D>
#include <array>

namespace {
struct Box {
    QPoint texture;  // top left corner of the unwrapped box in the skin
    int width, height, depth;
    QVector3D center;
    float roll = 0;  // around the top of the box, for arms that hang at an angle
    float inflate = 0;
    bool mirrored = false;
};

/// One side of a box: where its texels are and how they run across it.
struct Side {
    QRect texels;
    QVector3D origin, right, down, normal;
    float light;
};

std::array<Side, 4> visibleSides(const Box& box)
{
    const auto w = static_cast<float>(box.width) + 2 * box.inflate;
    const auto h = static_cast<float>(box.height) + 2 * box.inflate;
    const auto d = static_cast<float>(box.depth) + 2 * box.inflate;
    const auto x = w / 2, y = h / 2, z = d / 2;
    const auto u = box.texture.x(), v = box.texture.y();
    return { {
        { { u, v + box.depth, box.depth, box.height }, { -x, y, -z }, { 0, 0, d }, { 0, -h, 0 }, { -1, 0, 0 }, 0.72F },
        { { u + box.depth + box.width, v + box.depth, box.depth, box.height }, { x, y, z }, { 0, 0, -d }, { 0, -h, 0 }, { 1, 0, 0 }, 0.72F },
        { { u + box.depth, v, box.width, box.depth }, { -x, y, -z }, { w, 0, 0 }, { 0, 0, d }, { 0, 1, 0 }, 1.06F },
        { { u + box.depth, v + box.depth, box.width, box.height }, { -x, y, z }, { w, 0, 0 }, { 0, -h, 0 }, { 0, 0, 1 }, 1.0F },
    } };
}

QColor lit(QColor color, float light)
{
    return QColor::fromRgbF(qMin(1.0F, color.redF() * light), qMin(1.0F, color.greenF() * light), qMin(1.0F, color.blueF() * light),
                            color.alphaF());
}

void drawBox(QPainter& painter, const QImage& skin, const Box& box, const QMatrix4x4& view, qreal scale, QPointF origin)
{
    QMatrix4x4 model = view;
    model.translate(box.center + QVector3D(0, static_cast<float>(box.height) / 2, 0));
    model.rotate(box.roll, 0, 0, 1);
    model.translate(0, -static_cast<float>(box.height) / 2, 0);

    constexpr float cameraDistance = 70;
    auto project = [&](const QVector3D& point) {
        const auto p = model.map(point);
        const auto perspective = cameraDistance / (cameraDistance - p.z());
        return origin + QPointF(p.x() * perspective, -p.y() * perspective) * scale;
    };

    for (const auto& side : visibleSides(box)) {
        if (model.mapVector(side.normal).z() <= 0) {
            continue;
        }
        const auto columns = side.texels.width(), rows = side.texels.height();
        for (int row = 0; row < rows; row++) {
            for (int column = 0; column < columns; column++) {
                const auto source = box.mirrored ? columns - 1 - column : column;
                const auto color = skin.pixelColor(side.texels.x() + source, side.texels.y() + row);
                if (color.alpha() < 16) {
                    continue;
                }
                auto corner = [&](int c, int r) {
                    return project(side.origin + side.right * (static_cast<float>(c) / static_cast<float>(columns)) +
                                   side.down * (static_cast<float>(r) / static_cast<float>(rows)));
                };
                const auto fill = lit(color, side.light);
                // The outline closes the hairline gaps between neighbouring texels.
                painter.setPen(QPen(fill, 1));
                painter.setBrush(fill);
                painter.drawConvexPolygon(
                    QPolygonF({ corner(column, row), corner(column + 1, row), corner(column + 1, row + 1), corner(column, row + 1) }));
            }
        }
    }
}
}  // namespace

QImage SkinPortrait::render(const QByteArray& texture, bool slim, int width)
{
    QImage skin;
    if (!skin.loadFromData(texture, "PNG") || skin.width() != 64 || (skin.height() != 64 && skin.height() != 32)) {
        return {};
    }
    skin = skin.convertToFormat(QImage::Format_ARGB32);
    const bool legacy = skin.height() == 32;  // before 1.8: no second layer on the body and shared limbs
    const int arm = slim && !legacy ? 3 : 4;
    const float armX = 4 + static_cast<float>(arm) / 2;
    constexpr float armRoll = 7;

    // Back to front, as seen from the front right.
    QList<Box> boxes{
        { legacy ? QPoint(0, 16) : QPoint(16, 48), 4, 12, 4, { 2, 6, 0 }, 0, 0, legacy },
        { { 0, 16 }, 4, 12, 4, { -2, 6, 0 } },
        { legacy ? QPoint(40, 16) : QPoint(32, 48), arm, 12, 4, { armX, 18, 0 }, armRoll, 0, legacy },
        { { 16, 16 }, 8, 12, 4, { 0, 18, 0 } },
        { { 40, 16 }, arm, 12, 4, { -armX, 18, 0 }, -armRoll },
        { { 0, 0 }, 8, 8, 8, { 0, 28, 0 } },
    };
    const QList<QPoint> outer{ { 0, 48 }, { 0, 32 }, { 48, 48 }, { 16, 32 }, { 40, 32 }, { 32, 0 } };

    constexpr int supersampling = 3;
    // In skin pixels: arms spread out for the width, waist to hair for the height.
    constexpr qreal unitsWide = 18.4, unitsHigh = 24;
    const qreal scale = width * supersampling / unitsWide;
    QImage image(width * supersampling, qRound(unitsHigh * scale), QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);

    QMatrix4x4 view;
    view.rotate(6, 1, 0, 0);
    view.rotate(20, 0, 1, 0);
    view.translate(0, -21, 0);

    QPainter painter(&image);
    const QPointF origin(image.width() / 2.0, image.height() * 0.545);
    for (int i = 0; i < boxes.size(); i++) {
        const bool head = i == boxes.size() - 1;
        QMatrix4x4 pose = view;
        drawBox(painter, skin, boxes[i], pose, scale, origin);
        if (!legacy || head) {
            auto layer = boxes[i];
            layer.texture = outer[i];
            layer.inflate = head ? 0.5F : 0.25F;
            drawBox(painter, skin, layer, pose, scale, origin);
        }
    }
    painter.end();
    return image.scaled(image.size() / supersampling, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
}
