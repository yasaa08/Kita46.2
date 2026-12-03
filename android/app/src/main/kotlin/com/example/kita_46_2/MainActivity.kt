package com.example.kita_46_2

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.annotation.NonNull
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : AudioServiceActivity() {
    private val THEME_CHANNEL = "com.kita462.quran/system_theme"
    private val LOCATION_CHANNEL = "com.kita462.quran/device_location"
    private val ALARM_PERM_CHANNEL = "com.kita462.quran/alarm_permissions"
    private val LOCATION_PERMISSION_REQ_CODE = 4620
    private var pendingLocationResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Aktifkan fullscreen edge-to-edge pada Android 10-15+
        WindowCompat.setDecorFitsSystemWindows(window, false)
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val lp = window.attributes
            lp.layoutInDisplayCutoutMode =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                } else {
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                }
            window.attributes = lp
        }
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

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
                val fineGranted = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
                val coarseGranted = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

                if (!fineGranted && !coarseGranted) {
                    pendingLocationResult = result
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                        LOCATION_PERMISSION_REQ_CODE
                    )
                } else {
                    fetchDeviceLocation(result)
                }
            } else {
                result.notImplemented()
            }
        }

        // 3. Alarm & Battery Optimization Permission Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ALARM_PERM_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isIgnoringBatteryOptimizations" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        result.success(pm?.isIgnoringBatteryOptimizations(packageName) == true)
                    } else {
                        result.success(true)
                    }
                }
                "openBatteryOptimizationSettings" -> {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                        }
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                            fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(fallback)
                        } catch (_: Exception) {}
                        result.success(false)
                    }
                }
                "openExactAlarmSettings" -> {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName"))
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                        }
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                            fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(fallback)
                        } catch (_: Exception) {}
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == LOCATION_PERMISSION_REQ_CODE) {
            val res = pendingLocationResult
            pendingLocationResult = null
            if (res != null) {
                val granted = grantResults.isNotEmpty() && grantResults.any { it == PackageManager.PERMISSION_GRANTED }
                if (granted) {
                    fetchDeviceLocation(res)
                } else {
                    res.success(null)
                }
            }
        }
    }

    private fun fetchDeviceLocation(result: MethodChannel.Result) {
        try {
            val locationManager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            if (locationManager == null) {
                result.success(null)
                return
            }

            // 1. Check cached last known location
            var bestLoc: Location? = null
            val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)
            for (provider in providers) {
                try {
                    if (locationManager.isProviderEnabled(provider)) {
                        val loc = locationManager.getLastKnownLocation(provider)
                        if (loc != null) {
                            if (bestLoc == null || loc.accuracy < bestLoc.accuracy) {
                                bestLoc = loc
                            }
                        }
                    }
                } catch (_: SecurityException) {}
            }

            // If we have a fresh fix (<= 15 mins) with decent accuracy, use it directly
            val now = System.currentTimeMillis()
            if (bestLoc != null && (now - bestLoc.time < 15 * 60 * 1000) && bestLoc.accuracy <= 500) {
                sendLocationResult(bestLoc, result)
                return
            }

            // 2. Request live update with timeout
            var isResolved = false
            val mainHandler = Handler(Looper.getMainLooper())

            val locationListener = object : LocationListener {
                override fun onLocationChanged(loc: Location) {
                    if (!isResolved) {
                        isResolved = true
                        mainHandler.removeCallbacksAndMessages(null)
                        try {
                            locationManager.removeUpdates(this)
                        } catch (_: Exception) {}
                        sendLocationResult(loc, result)
                    }
                }
                override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
                override fun onProviderEnabled(provider: String) {}
                override fun onProviderDisabled(provider: String) {}
            }

            val timeoutRunnable = Runnable {
                if (!isResolved) {
                    isResolved = true
                    try {
                        locationManager.removeUpdates(locationListener)
                    } catch (_: Exception) {}
                    if (bestLoc != null) {
                        sendLocationResult(bestLoc, result)
                    } else {
                        result.success(null)
                    }
                }
            }
            mainHandler.postDelayed(timeoutRunnable, 6000)

            var requestedAny = false
            try {
                if (locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                    locationManager.requestLocationUpdates(
                        LocationManager.NETWORK_PROVIDER,
                        0L,
                        0f,
                        locationListener,
                        Looper.getMainLooper()
                    )
                    requestedAny = true
                }
                if (locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                    locationManager.requestLocationUpdates(
                        LocationManager.GPS_PROVIDER,
                        0L,
                        0f,
                        locationListener,
                        Looper.getMainLooper()
                    )
                    requestedAny = true
                }
            } catch (_: SecurityException) {}

            if (!requestedAny) {
                mainHandler.removeCallbacks(timeoutRunnable)
                if (bestLoc != null) {
                    sendLocationResult(bestLoc, result)
                } else {
                    result.success(null)
                }
            }
        } catch (e: Exception) {
            result.success(null)
        }
    }

    private fun sendLocationResult(loc: Location, result: MethodChannel.Result) {
        var cityName = ""
        var provinceName = ""
        try {
            val geocoder = Geocoder(this, Locale("id", "ID"))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                geocoder.getFromLocation(loc.latitude, loc.longitude, 1) { addresses ->
                    if (!addresses.isNullOrEmpty()) {
                        val addr = addresses[0]
                        cityName = addr.subAdminArea ?: addr.locality ?: addr.subLocality ?: ""
                        provinceName = addr.adminArea ?: ""
                    }
                    val map = HashMap<String, Any>()
                    map["latitude"] = loc.latitude
                    map["longitude"] = loc.longitude
                    map["cityName"] = cityName
                    map["provinceName"] = provinceName
                    Handler(Looper.getMainLooper()).post {
                        result.success(map)
                    }
                }
                return
            } else {
                @Suppress("DEPRECATION")
                val addresses = geocoder.getFromLocation(loc.latitude, loc.longitude, 1)
                if (!addresses.isNullOrEmpty()) {
                    val addr = addresses[0]
                    cityName = addr.subAdminArea ?: addr.locality ?: addr.subLocality ?: ""
                    provinceName = addr.adminArea ?: ""
                }
            }
        } catch (_: Exception) {
            // Geocoder failure: coordinates will still be returned
        }

        val map = HashMap<String, Any>()
        map["latitude"] = loc.latitude
        map["longitude"] = loc.longitude
        map["cityName"] = cityName
        map["provinceName"] = provinceName
        result.success(map)
    }
}
