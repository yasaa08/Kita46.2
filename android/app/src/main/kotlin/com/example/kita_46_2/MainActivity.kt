package com.example.kita_46_2

import android.content.Context
import android.location.Geocoder
import android.location.Location
import android.location.LocationManager
import android.os.Build
import androidx.annotation.NonNull
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : AudioServiceActivity() {
    private val THEME_CHANNEL = "com.kita462.quran/system_theme"
    private val LOCATION_CHANNEL = "com.kita462.quran/device_location"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 1. Theme Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, THEME_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getSystemAccentColor") {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    try {
                        val colorInt = resources.getColor(android.R.color.system_accent1_500, theme)
                        result.success(colorInt)
                        return@setMethodCallHandler
                    } catch (e: Exception) {
                        // fallback
                    }
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }

        // 2. Device Location Channel for Accurate Prayer Times
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCATION_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getDeviceLocation") {
                try {
                    val locationManager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                    var bestLoc: Location? = null
                    if (locationManager != null) {
                        val providers = locationManager.getProviders(true)
                        for (provider in providers) {
                            try {
                                val loc = locationManager.getLastKnownLocation(provider)
                                if (loc != null) {
                                    if (bestLoc == null || loc.accuracy < bestLoc.accuracy) {
                                        bestLoc = loc
                                    }
                                }
                            } catch (sec: SecurityException) {
                                // ignore permission exception
                            }
                        }
                    }

                    if (bestLoc != null) {
                        var cityName = ""
                        var provinceName = ""
                        try {
                            val geocoder = Geocoder(this, Locale("id", "ID"))
                            val addresses = geocoder.getFromLocation(bestLoc.latitude, bestLoc.longitude, 1)
                            if (!addresses.isNullOrEmpty()) {
                                val addr = addresses[0]
                                cityName = addr.subAdminArea ?: addr.locality ?: addr.subLocality ?: ""
                                provinceName = addr.adminArea ?: ""
                            }
                        } catch (e: Exception) {
                            // geocoder might be unavailable offline
                        }

                        val map = HashMap<String, Any>()
                        map["latitude"] = bestLoc.latitude
                        map["longitude"] = bestLoc.longitude
                        map["cityName"] = cityName
                        map["provinceName"] = provinceName
                        result.success(map)
                        return@setMethodCallHandler
                    }
                } catch (e: Exception) {
                    // fallback
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }
}
