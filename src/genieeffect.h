// SPDX-FileCopyrightText: 2026 Clemens Wasser
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include "effect/effectwindow.h"
#include "effect/offscreeneffect.h"
#include "effect/timeline.h"

#include "genie.h"

#include <QHash>
#include <memory>
#include <vector>

namespace KWin
{

class GLShader;

struct GenieAnimation {
    EffectWindowVisibleRef visibleRef;
    TimeLine timeLine;
    int heldFrames = 0;
    bool scaleFallback = false;
};

class GenieEffect : public OffscreenEffect
{
    Q_OBJECT

public:
    GenieEffect();
    ~GenieEffect() override;

    void reconfigure(ReconfigureFlags flags) override;
    void prePaintScreen(ScreenPrePaintData &data) override;
    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data) override;
    void postPaintScreen() override;
    bool paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask, const Region &deviceRegion, LogicalOutput *screen) override;
    bool isActive() const override;

    int requestedEffectChainPosition() const override
    {
        return 50;
    }

    static bool supported();

    struct Target {
        genie_box tile;
        int direction;
    };
    static Target computeTarget(const RectF &frame, const RectF &iconGeometry, const RectF &panelGeometry, const RectF &screen);

protected:
    void apply(EffectWindow *window, int mask, WindowPaintData &data, WindowQuadList &quads) override;

private:
    struct FrameInfo {
        RectF frame;
        RectF iconGeometry;
        RectF panelGeometry;
        RectF screen;
        Target target;
        genie_box targetRect;
        double scale = 1.0;
        bool valid = false;
    };

    void slotWindowAdded(EffectWindow *w);
    void slotWindowDeleted(EffectWindow *w);
    void startAnimation(EffectWindow *w, bool minimizing);
    FrameInfo frameInfoFor(EffectWindow *w) const;
    void applyScaleFallback(WindowPaintData &data, const FrameInfo &info, double progress) const;
    void updateDebugInfo(const FrameInfo &info, double progress, int cols, int rows, bool scaleFallback);
    GLShader *projectiveShader();
    RectF panelGeometryFor(const QPointF &anchor) const;

    std::chrono::milliseconds m_duration;
    QHash<EffectWindow *, GenieAnimation> m_animations;
    std::unique_ptr<genie_mesh> m_mesh;
    std::unique_ptr<genie_shadow_mesh> m_shadow;
    std::unique_ptr<GLShader> m_shader;
    int m_weightsLocation = -1;
    int m_texMinLocation = -1;
    int m_clampLocation = -1;
    std::vector<float> m_clamp;
    int m_texMaxLocation = -1;
    std::vector<float> m_weights;

    double m_debugProgress = -1.0;
    std::vector<double> m_debugProgressList;
    int m_debugIndex = 0;
    RectF m_debugIcon;
    RectF m_debugPanel;
    QString m_debugDump;
    int m_debugFrames = 0;
    bool m_debugDumped = false;
    bool m_exactQuality = false;
    // Smooth-mesh cell size in device pixels: the measured performance/quality knee for large and
    // HiDPI windows. 8 px is barely smoother but costs ~0.9 ms more per frame; 16-24 px are cheaper
    // but visibly closer to the faceted exact mesh (docs/mesh-quality.png, tools/benchmark_gpu.sh).
    static constexpr double s_defaultMeshPx = 12.0;
    double m_meshPx = s_defaultMeshPx;
    QByteArray m_debugInfo;
};

}
