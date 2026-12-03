package com.example.kita_46_2

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Shader
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class KitaVinylWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val isPlayingStr = widgetData.getString("widget_murottal_is_playing", "false")
        val isPlaying = isPlayingStr == "true"
        val qariId = widgetData.getString("widget_murottal_qari_id", "alafasy") ?: "alafasy"

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.kita_vinyl_widget_layout)

            // Dynamic Center Syeikh Photo Avatar on Vinyl Record
            val centerAvatarBmp = getQariCenterBitmap(context, qariId)
            if (centerAvatarBmp != null) {
                views.setImageViewBitmap(R.id.widget_vinyl_center_avatar, centerAvatarBmp)
            }

            // Dynamic Play / Pause Icon
            if (isPlaying) {
                views.setImageViewResource(R.id.widget_vinyl_play_icon, R.drawable.ic_widget_pause)
            } else {
                views.setImageViewResource(R.id.widget_vinyl_play_icon, R.drawable.ic_widget_play)
            }

            // 1. Click Center Vinyl Disc -> opens Murottal player
            val murottalPending = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse("kita462://widget/murottal")
            )
            views.setOnClickPendingIntent(R.id.widget_vinyl_center_area, murottalPending)

            // 2. Click Play/Pause Squircle -> background interactivity callback (tanpa buka UI)
            val playPending = HomeWidgetBackgroundIntent.getBroadcast(
                context,
                Uri.parse("kita462://widget/toggle_play")
            )
            views.setOnClickPendingIntent(R.id.widget_vinyl_play_btn, playPending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun getQariCenterBitmap(context: Context, qariId: String): Bitmap? {
        try {
            val resName = "qari_" + qariId.lowercase()
            val resId = context.resources.getIdentifier(resName, "drawable", context.packageName)
            val srcBitmap = if (resId != 0) {
                BitmapFactory.decodeResource(context.resources, resId)
            } else {
                val assetPath = "flutter_assets/assets/images/qari/${qariId.lowercase()}.jpg"
                try {
                    val stream = context.assets.open(assetPath)
                    val opts = BitmapFactory.Options().apply { inSampleSize = 8 }
                    val bmp = BitmapFactory.decodeStream(stream, null, opts)
                    stream.close()
                    bmp
                } catch (e: Exception) {
                    null
                }
            }

            if (srcBitmap != null) {
                return createCircularVinylCenter(srcBitmap)
            }
        } catch (e: Exception) {
            // Ignore error
        }
        return null
    }

    private fun createCircularVinylCenter(src: Bitmap): Bitmap {
        val size = Math.min(src.width, src.height)
        val output = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)

        val left = (src.width - size) / 2
        val top = (src.height - size) / 2
        val cropped = if (src.width != size || src.height != size) {
            Bitmap.createBitmap(src, left, top, size, size)
        } else {
            src
        }

        val paint = Paint().apply {
            isAntiAlias = true
            shader = BitmapShader(cropped, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
        }
        val radius = size / 2f

        // 1. Draw circular Syeikh photo
        canvas.drawCircle(radius, radius, radius, paint)

        // 2. Center dark spindle hole (vinyl spindle hole)
        val holeRadius = radius * 0.18f
        val holePaint = Paint().apply {
            isAntiAlias = true
            color = Color.parseColor("#141518")
            style = Paint.Style.FILL
        }
        canvas.drawCircle(radius, radius, holeRadius, holePaint)

        // 3. Subtle inner highlight ring around hole
        val ringPaint = Paint().apply {
            isAntiAlias = true
            color = Color.parseColor("#44FFFFFF")
            style = Paint.Style.STROKE
            strokeWidth = Math.max(2f, radius * 0.04f)
        }
        canvas.drawCircle(radius, radius, holeRadius, ringPaint)

        return output
    }
}
