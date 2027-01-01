package com.gudvib.app

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Matrix
import android.graphics.Paint
import android.media.ExifInterface
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

// Makes a photo ready to send with Android's own decoder: turned, framed,
// coloured and reduced without ever holding the full picture when it is not
// needed, and with nothing of what the camera recorded.
object PhotoChannel {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "gudvib/photo").setMethodCallHandler { call, result ->
            if (call.method != "prepare") {
                result.notImplemented()
            } else {
                worker.execute {
                    val made = try {
                        prepare(call)
                    } catch (error: Throwable) {
                        // Also a picture too large for this phone.
                        null
                    }
                    main.post { result.success(made) }
                }
            }
        }
    }

    private fun prepare(call: MethodCall): Map<String, Any>? {
        val bytes = call.argument<ByteArray>("bytes") ?: return null
        val side = call.argument<Int>("side") ?: 0
        val quality = call.argument<Int>("quality") ?: 88
        val turns = call.argument<Int>("turns") ?: 0
        val thumbSide = call.argument<Int>("thumbSide") ?: 160
        val crop = call.argument<List<Double>>("crop") ?: listOf(0.0, 0.0, 1.0, 1.0)
        val matrix = call.argument<List<Double>>("matrix")

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        val kept = max(crop[2] - crop[0], crop[3] - crop[1])
        // Halved while what stays after framing is still large enough.
        var sample = 1
        while (side > 0 &&
            max(bounds.outWidth, bounds.outHeight) / (sample * 2) * kept >= side
        ) {
            sample *= 2
        }
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        var photo = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options) ?: return null

        val turn = Matrix()
        val orientation = try {
            ExifInterface(ByteArrayInputStream(bytes))
                .getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)
        } catch (error: Exception) {
            1
        }
        when (orientation) {
            2 -> turn.postScale(-1f, 1f)
            3 -> turn.postRotate(180f)
            4 -> turn.postScale(1f, -1f)
            5 -> { turn.postRotate(90f); turn.postScale(-1f, 1f) }
            6 -> turn.postRotate(90f)
            7 -> { turn.postRotate(270f); turn.postScale(-1f, 1f) }
            8 -> turn.postRotate(270f)
        }
        turn.postRotate(90f * (turns % 4))
        if (!turn.isIdentity) {
            photo = replace(
                photo,
                Bitmap.createBitmap(photo, 0, 0, photo.width, photo.height, turn, true),
            )
        }

        // Framed on the picture as shown, before anything is reduced.
        val left = (crop[0] * photo.width).roundToInt().coerceIn(0, photo.width - 1)
        val top = (crop[1] * photo.height).roundToInt().coerceIn(0, photo.height - 1)
        val width = ((crop[2] - crop[0]) * photo.width).roundToInt()
            .coerceIn(1, photo.width - left)
        val height = ((crop[3] - crop[1]) * photo.height).roundToInt()
            .coerceIn(1, photo.height - top)
        if (width != photo.width || height != photo.height) {
            photo = replace(photo, Bitmap.createBitmap(photo, left, top, width, height))
        }
        if (side > 0 && max(photo.width, photo.height) > side) {
            photo = replace(photo, scaled(photo, side))
        }

        // A transparent picture is sent on white, and coloured as chosen.
        val flat = Bitmap.createBitmap(photo.width, photo.height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(flat)
        canvas.drawColor(Color.WHITE)
        val paint = Paint(Paint.FILTER_BITMAP_FLAG)
        if (matrix != null && matrix.size == 20) {
            paint.colorFilter = ColorMatrixColorFilter(
                ColorMatrix(FloatArray(20) { matrix[it].toFloat() }),
            )
        }
        canvas.drawBitmap(photo, 0f, 0f, paint)
        photo = replace(photo, flat)

        val thumb = scaled(photo, thumbSide)
        val made = mapOf(
            "bytes" to jpeg(photo, quality),
            "thumb" to jpeg(thumb, 55),
            "width" to photo.width,
            "height" to photo.height,
        )
        if (thumb !== photo) thumb.recycle()
        photo.recycle()
        return made
    }

    private fun scaled(source: Bitmap, side: Int): Bitmap {
        val ratio = side.toDouble() / max(source.width, source.height)
        return Bitmap.createScaledBitmap(
            source,
            max(1, (source.width * ratio).roundToInt()),
            max(1, (source.height * ratio).roundToInt()),
            true,
        )
    }

    private fun replace(old: Bitmap, new: Bitmap): Bitmap {
        if (new !== old) old.recycle()
        return new
    }

    private fun jpeg(bitmap: Bitmap, quality: Int): ByteArray {
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
        return out.toByteArray()
    }
}
