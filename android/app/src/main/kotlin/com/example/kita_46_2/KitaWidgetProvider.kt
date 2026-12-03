package com.example.kita_46_2

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

class KitaWidgetProvider : HomeWidgetProvider() {

    private fun currentWibCycleKey(): String {
        val cal = Calendar.getInstance(TimeZone.getTimeZone("GMT+07:00"))
        cal.add(Calendar.HOUR_OF_DAY, -3)
        val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        sdf.timeZone = TimeZone.getTimeZone("GMT+07:00")
        return sdf.format(cal.time)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val surahText = widgetData.getString("widget_surah", null)
        val surahNumText = widgetData.getString("widget_surah_number", null)
        val ayahText = widgetData.getString("widget_ayah", null)
        val prTitle = widgetData.getString("widget_pr_title", null)
        val prCount = widgetData.getString("widget_pr_count", null)
        val prDate = widgetData.getString("widget_pr_date", null)
        val prDisplay = widgetData.getString("widget_pr_display", null)
        val prHasActivity = widgetData.getString("widget_pr_has_activity", null) == "true"

        val currentCycle = currentWibCycleKey()
        val prIsCurrentCycle = prDate == currentCycle
        val prCountInt = prCount?.toIntOrNull() ?: 0
        val hasQuran = !surahText.isNullOrEmpty()
        val hasPrDisplay = !prDisplay.isNullOrEmpty() && prHasActivity
        val hasLegacyPr = !prTitle.isNullOrEmpty() && prIsCurrentCycle && prCountInt > 0

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.kita_widget_layout)

            // 1. Al-Qur'an Pill
            if (hasQuran) {
                val ayahStr = if (!ayahText.isNullOrEmpty()) " $ayahText" else ""
                views.setTextViewText(R.id.widget_quran_text, "$surahText$ayahStr")
                views.setTextViewText(R.id.widget_quran_subtitle, "Lanjut Baca")
            } else {
                views.setTextViewText(R.id.widget_quran_text, "Al-Qur'an")
                views.setTextViewText(R.id.widget_quran_subtitle, "Mulai Baca")
            }

            // 2. PR 13 Pill (berurutan dari PR 1 -> PR 13, disinkronkan dari Flutter)
            if (hasPrDisplay) {
                views.setTextViewText(R.id.widget_pr_text, prDisplay)
                views.setTextViewText(
                    R.id.widget_pr_subtitle,
                    if (prDisplay == "PR 13 Selesai") "Tuntas Hari Ini" else "Dikerjakan Hari Ini"
                )
            } else if (hasLegacyPr) {
                views.setTextViewText(R.id.widget_pr_text, "$prTitle Count $prCountInt")
                views.setTextViewText(R.id.widget_pr_subtitle, "Dikerjakan Hari Ini")
            } else {
                views.setTextViewText(R.id.widget_pr_text, "Mulai dzikir")
                views.setTextViewText(R.id.widget_pr_subtitle, "PR 13")
            }

            // Click handler for Qur'an pill -> deep link langsung ke surah & ayat terakhir
            val quranUriBuilder = Uri.Builder()
                .scheme("kita462")
                .authority("widget")
                .appendPath("surah")
            if (!surahNumText.isNullOrEmpty()) {
                quranUriBuilder.appendQueryParameter("surah", surahNumText)
            }
            if (!ayahText.isNullOrEmpty()) {
                quranUriBuilder.appendQueryParameter("ayah", ayahText)
            }
            val quranPending = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                quranUriBuilder.build()
            )
            views.setOnClickPendingIntent(R.id.widget_quran_area, quranPending)

            // Click handler for PR 13 pill -> deep link langsung ke bacaan PR 13 terakhir
            val prPending = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse("kita462://widget/pr13")
            )
            views.setOnClickPendingIntent(R.id.widget_pr_area, prPending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
