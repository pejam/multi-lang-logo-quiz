package ir.mpprog.multi_lang_logo_quiz

import android.media.MediaPlayer
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var player: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "little_lingo/pronunciation")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        val asset = call.arguments as? String
                        if (asset == null) {
                            result.error("missing_asset", "Expected an audio asset path.", null)
                        } else {
                            try {
                                play(asset)
                                result.success(null)
                            } catch (error: Exception) {
                                releasePlayer()
                                result.error("audio_error", error.message, null)
                            }
                        }
                    }
                    "stop" -> {
                        releasePlayer()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun play(asset: String) {
        releasePlayer()
        val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(asset)
        val audio = MediaPlayer().also { player = it }
        assets.openFd(key).use { descriptor ->
            audio.setDataSource(descriptor.fileDescriptor, descriptor.startOffset, descriptor.length)
        }
        audio.setOnCompletionListener { if (player === it) releasePlayer() }
        audio.setOnPreparedListener { it.start() }
        audio.prepareAsync()
    }

    private fun releasePlayer() {
        player?.release()
        player = null
    }

    override fun onDestroy() {
        releasePlayer()
        super.onDestroy()
    }
}
