package az.lumris.alasr

import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** FileProvider subclass so it never clashes with providers declared by plugins. */
class SoundFileProvider : FileProvider()

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alasr/sounds").setMethodCallHandler { call, result ->
            when (call.method) {
                // Returns a content:// URI for a custom azan file that the system UI may play
                // as a notification sound (file:// URIs are not allowed since Android 7).
                "contentUri" -> {
                    try {
                        val file = File(call.argument<String>("path")!!)
                        val uri = FileProvider.getUriForFile(this, "$packageName.sounds", file)
                        for (pkg in listOf("com.android.systemui", "android")) {
                            grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        result.success(uri.toString())
                    } catch (e: Exception) {
                        result.error("uri", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
