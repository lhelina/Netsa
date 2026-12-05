package com.example.netsa_mobile

import android.graphics.PointF
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max

object LGestureRecognizer {
    fun isLetterL(rawPoints: List<PointF>): Boolean {
        val points = resampleBySpacing(rawPoints, minSpacing = 8f)
        if (points.size < 6) return false

        var minX = Float.POSITIVE_INFINITY
        var maxX = Float.NEGATIVE_INFINITY
        var minY = Float.POSITIVE_INFINITY
        var maxY = Float.NEGATIVE_INFINITY
        for (p in points) {
            if (p.x < minX) minX = p.x
            if (p.x > maxX) maxX = p.x
            if (p.y < minY) minY = p.y
            if (p.y > maxY) maxY = p.y
        }

        val width = maxX - minX
        val height = maxY - minY
        if (width < 64f || height < 88f) return false

        val start = points.first()
        val end = points.last()

        var cornerIndex = -1
        var bestScore = Float.NEGATIVE_INFINITY
        for (i in 1 until points.size - 1) {
            val p = points[i]
            val score = (p.y - start.y) + (end.x - p.x)
            if (score > bestScore) {
                bestScore = score
                cornerIndex = i
            }
        }
        if (cornerIndex <= 1 || cornerIndex >= points.size - 2) return false

        val corner = points[cornerIndex]
        val dx1 = corner.x - start.x
        val dy1 = corner.y - start.y
        val dx2 = end.x - corner.x
        val dy2 = end.y - corner.y

        if (dy1 < 72f || dy1 < height * 0.55f) return false
        if (abs(dx1) > dy1 * 0.55f) return false

        if (dx2 < 56f || dx2 < width * 0.55f) return false
        if (abs(dy2) > dx2 * 0.55f) return false

        val len1 = hypot(dx1, dy1)
        val len2 = hypot(dx2, dy2)
        if (len1 < 72f || len2 < 56f) return false

        val cosAngle = (dx1 * dx2 + dy1 * dy2) / (len1 * len2)
        if (abs(cosAngle) > 0.65f) return false

        var pathLength = 0f
        for (i in 1 until points.size) {
            pathLength += hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
        }
        if (pathLength > (len1 + len2) * 1.45f) return false

        val maxDev1 = maxDistanceToSegment(points.subList(0, cornerIndex + 1), start, corner)
        val maxDev2 = maxDistanceToSegment(points.subList(cornerIndex, points.size), corner, end)
        if (maxDev1 > max(32f, len1 * 0.35f)) return false
        if (maxDev2 > max(32f, len2 * 0.35f)) return false

        return true
    }

    private fun resampleBySpacing(points: List<PointF>, minSpacing: Float): List<PointF> {
        if (points.isEmpty()) return emptyList()
        val out = mutableListOf(points.first())
        for (i in 1 until points.size) {
            val prev = out.last()
            val cur = points[i]
            if (hypot(cur.x - prev.x, cur.y - prev.y) >= minSpacing || i == points.size - 1) {
                out.add(cur)
            }
        }
        return out
    }

    private fun maxDistanceToSegment(points: List<PointF>, a: PointF, b: PointF): Float {
        val abx = b.x - a.x
        val aby = b.y - a.y
        val lenSq = abx * abx + aby * aby
        if (lenSq == 0f) return 0f
        var maxDist = 0f
        for (p in points) {
            val apx = p.x - a.x
            val apy = p.y - a.y
            val t = ((apx * abx + apy * aby) / lenSq).coerceIn(0f, 1f)
            val projX = a.x + abx * t
            val projY = a.y + aby * t
            val d = hypot(p.x - projX, p.y - projY)
            if (d > maxDist) maxDist = d
        }
        return maxDist
    }
}
