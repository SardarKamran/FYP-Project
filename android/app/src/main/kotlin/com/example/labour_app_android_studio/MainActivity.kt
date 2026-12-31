package com.example.labour_app_android_studio

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.tensorflow.lite.Interpreter
import java.nio.ByteBuffer
import java.nio.ByteOrder

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val channel = MethodChannel(
            messenger, "labourlink/preference", io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        )
        channel.setMethodCallHandler { call, result ->
            if (call.method != "predict") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                val weights = requireNotNull(call.argument<DoubleArray>("weights"))
                val rows = requireNotNull(call.argument<DoubleArray>("features"))
                require(weights.size == 3 && rows.size % 3 == 0)
                val bytes = assets.open("preference.tflite").use { it.readBytes() }
                val model = ByteBuffer.allocateDirect(bytes.size).order(ByteOrder.nativeOrder())
                model.put(bytes)
                model.rewind()
                val values = DoubleArray(rows.size / 3)
                Interpreter(model).use { interpreter ->
                    val features = FloatArray(3)
                    val coefficients = FloatArray(3) { weights[it].toFloat() }
                    val inputs = arrayOf<Any>(arrayOf(features), arrayOf(coefficients))
                    val output = arrayOf(FloatArray(1))
                    val outputs = mutableMapOf<Int, Any>(0 to output)
                    for (i in values.indices) {
                        for (j in features.indices) features[j] = rows[i * 3 + j].toFloat()
                        interpreter.runForMultipleInputsOutputs(inputs, outputs)
                        values[i] = output[0][0].toDouble()
                    }
                }
                result.success(values)
            } catch (e: Exception) {
                result.error("inference", e.message, null)
            } catch (e: LinkageError) {
                result.error("runtime", e.message, null)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "labourlink_jobs", "Jobs and offers", NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Nearby jobs, bids and service updates"
                enableVibration(true)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
}
