package io.ente.photos

import android.content.Intent
import android.os.Bundle
import io.ente.background.BackgroundManagerPlugin
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import java.io.FileDescriptor
import java.io.PrintWriter

class MainActivity : FlutterFragmentActivity() {
    private var yoloDevice: YoloDevice? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        yoloDevice = YoloDevice(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        yoloDevice?.dispose()
        yoloDevice = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        super.onResume()
        yoloDevice?.onResume()
    }

    override fun onPause() {
        yoloDevice?.onPause()
        super.onPause()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        BackgroundManagerPlugin.onForeground()
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        setIntent(intent)
        super.onNewIntent(intent)
    }

    override fun shouldHandleDeeplinking(): Boolean = false

    override fun dump(
        prefix: String,
        fd: FileDescriptor?,
        writer: PrintWriter,
        args: Array<out String>?,
    ) {
        if (args?.singleOrNull() == "--ente-logs") {
            AdbDiagnostics.dumpLogs(this, writer)
        } else {
            super.dump(prefix, fd, writer, args)
        }
    }
}
