package dev.monorithm.monorithm_gallery

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var sounds: GallerySounds? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val sounds = GallerySounds().also { sounds = it }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "monorithm_gallery/sounds")
            .setMethodCallHandler { call, result ->
                try {
                    sounds.handle(call)
                    result.success(null)
                } catch (error: IllegalStateException) {
                    result.error("sound", error.message, null)
                } catch (error: UnsupportedOperationException) {
                    result.error("sound", error.message, null)
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        sounds?.release()
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

/** Plays the short sounds of the package. See lib/media/gallery_sounds.dart. */
private class GallerySounds {
    private class Sound(val track: AudioTrack, val frames: Int) {
        /** The number of the last start. */
        var start = 0
    }

    private val sounds = mutableMapOf<String, Sound>()
    private val main = Handler(Looper.getMainLooper())

    fun handle(call: MethodCall) {
        val name = call.argument<String>("name") ?: return
        when (call.method) {
            "load" -> sounds.put(name, load(call.argument<ByteArray>("file") ?: return))?.track?.release()
            "play" -> play(sounds[name] ?: return, call.argument<Int>("start") ?: 0, call.argument<Boolean>("loops") == true)
            "stop" -> stop(sounds[name] ?: return, call.argument<Int>("start") ?: 0, call.argument<Int>("fade") ?: 0)
        }
    }

    /** The file has two sides, 16 bits, and 48,000 samples in one second, after a header of 44 bytes. */
    private fun load(file: ByteArray): Sound {
        val size = file.size - HEADER
        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(48000)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                    .build(),
            )
            .setTransferMode(AudioTrack.MODE_STATIC)
            .setBufferSizeInBytes(size)
            .build()
        track.write(file, HEADER, size)
        return Sound(track, size / FRAME)
    }

    private fun play(sound: Sound, start: Int, loops: Boolean) {
        sound.start = start
        val track = sound.track
        track.stop()
        track.reloadStaticData()
        track.setVolume(1f)
        track.setLoopPoints(0, sound.frames, if (loops) -1 else 0)
        track.play()
    }

    private fun stop(sound: Sound, start: Int, fade: Int) {
        if (sound.start != start) return
        for (step in 1..STEPS) {
            main.postDelayed({
                if (sound.start == start && sound.track.state != AudioTrack.STATE_UNINITIALIZED) {
                    sound.track.setVolume(1f - step.toFloat() / STEPS)
                    if (step == STEPS) sound.track.stop()
                }
            }, (fade * step / STEPS).toLong())
        }
    }

    fun release() {
        for (sound in sounds.values) sound.track.release()
        sounds.clear()
    }

    private companion object {
        const val HEADER = 44
        const val FRAME = 4
        const val STEPS = 8
    }
}
