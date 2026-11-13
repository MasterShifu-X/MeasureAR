package com.measurear.measure_ar

import androidx.annotation.NonNull
import com.google.ar.core.ArCoreApk
import com.google.ar.core.Config
import com.google.ar.core.Session
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.measurear.measure_ar/arcore_check"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkArAvailability" -> {
                    try {
                        val availability = ArCoreApk.getInstance().checkAvailability(this)
                        result.success(availability.name)
                    } catch (e: Exception) {
                        result.error("ARCORE_CHECK_ERROR", e.localizedMessage, null)
                    }
                }
                "requestArInstall" -> {
                    try {
                        val installStatus = ArCoreApk.getInstance().requestInstall(this, true)
                        result.success(installStatus.name)
                    } catch (e: Exception) {
                        result.error("ARCORE_INSTALL_ERROR", e.localizedMessage, null)
                    }
                }
                "checkDepthSupport" -> {
                    try {
                        val session = Session(this)
                        val isDepthSupported = session.isDepthModeSupported(Config.DepthMode.AUTOMATIC)
                        session.close()
                        result.success(isDepthSupported)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
