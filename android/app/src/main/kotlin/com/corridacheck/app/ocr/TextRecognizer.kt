package com.corridacheck.app.ocr

import android.graphics.Bitmap
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions

/**
 * OCR on-device via ML Kit. nenhuma imagem sai do aparelho.
 * fecha e recicla o bitmap após o processamento.
 */
class TextRecognizer {
    private val client = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    @Volatile
    private var closed = false

    fun recognize(bitmap: Bitmap, onResult: (String) -> Unit) {
        if (closed) {
            bitmap.recycle()
            onResult("")
            return
        }
        val image = InputImage.fromBitmap(bitmap, 0)
        client.process(image)
            .addOnSuccessListener { visionText ->
                onResult(visionText.text ?: "")
            }
            .addOnFailureListener {
                onResult("")
            }
            .addOnCompleteListener {
                // libera memória da captura imediatamente
                try { bitmap.recycle() } catch (_: Exception) {}
            }
    }

    fun close() {
        closed = true
        try { client.close() } catch (_: Exception) {}
    }
}
