package org.openbeatbox.open_beatbox

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null

    /** Asks for the microphone only when somebody wants to record. */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "open_beatbox/microphone")
            .setMethodCallHandler { _, result ->
                val permission = Manifest.permission.RECORD_AUDIO
                if (checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
                    result.success(true)
                } else {
                    waiting?.success(false)
                    waiting = result
                    requestPermissions(arrayOf(permission), MICROPHONE)
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != MICROPHONE) return
        waiting?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        waiting = null
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        if (!attached) {
            attachEngine(applicationContext)
            attached = true
        }
        super.onCreate(savedInstanceState)
        // Hands are on the box, so nobody touches the screen for a long time.
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    companion object {
        private const val MICROPHONE = 1
        private var attached = false

        init {
            System.loadLibrary("open_beatbox_engine")
        }

        /** Gives the Rust engine the context it needs to find MIDI and audio devices. */
        @JvmStatic
        private external fun attachEngine(context: Context)
    }
}
