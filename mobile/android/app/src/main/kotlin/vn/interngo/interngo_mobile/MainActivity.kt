package vn.interngo.interngo_mobile

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors
import kotlin.math.min

private data class PdfDocumentHandle(
    val renderer: PdfRenderer,
    val descriptor: ParcelFileDescriptor,
    val cacheFile: File?,
)

class MainActivity : FlutterActivity() {
    private val pdfChannelName = "vn.interngo/snapshot_pdf"
    private val mainHandler = Handler(Looper.getMainLooper())
    private val pdfExecutor = Executors.newSingleThreadExecutor()
    private val documents = mutableMapOf<String, PdfDocumentHandle>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, pdfChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openDocument" -> openDocument(call.argument<ByteArray>("bytes"), result)
                    "renderPage" -> renderPage(
                        call.argument<String>("documentId"),
                        call.argument<Int>("pageIndex"),
                        call.argument<Int>("targetWidth"),
                        result,
                    )
                    "closeDocument" -> closeDocument(call.argument<String>("documentId"), result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun openDocument(bytes: ByteArray?, result: MethodChannel.Result) {
        if (bytes == null || bytes.isEmpty()) {
            result.error("PDF_INVALID", "The PDF document is empty.", null)
            return
        }
        val documentId = UUID.randomUUID().toString()
        pdfExecutor.execute {
            var file: File? = null
            var descriptor: ParcelFileDescriptor? = null
            try {
                val stagedFile = File(cacheDir, "snapshot-$documentId.pdf")
                file = stagedFile
                stagedFile.writeBytes(bytes)
                val openedDescriptor =
                    ParcelFileDescriptor.open(stagedFile, ParcelFileDescriptor.MODE_READ_ONLY)
                descriptor = openedDescriptor
                val renderer = PdfRenderer(openedDescriptor)
                val cacheFile = if (stagedFile.delete()) null else stagedFile
                documents[documentId] =
                    PdfDocumentHandle(renderer, openedDescriptor, cacheFile)
                mainHandler.post {
                    result.success(mapOf("documentId" to documentId, "pageCount" to renderer.pageCount))
                }
            } catch (error: Exception) {
                descriptor?.close()
                file?.delete()
                mainHandler.post {
                    result.error("PDF_OPEN_FAILED", error.message ?: "Unable to open the PDF.", null)
                }
            }
        }
    }

    private fun renderPage(
        documentId: String?,
        pageIndex: Int?,
        targetWidth: Int?,
        result: MethodChannel.Result,
    ) {
        if (documentId == null || pageIndex == null || targetWidth == null) {
            result.error("PDF_ARGUMENT_INVALID", "A document, page, and width are required.", null)
            return
        }
        pdfExecutor.execute {
            try {
                val handle = documents[documentId]
                    ?: throw IllegalStateException("The PDF document is no longer open.")
                val page = handle.renderer.openPage(pageIndex)
                val image = page.use {
                    val widthLimit = targetWidth.coerceIn(480, 2000)
                    val scale = min(widthLimit.toDouble() / it.width, 4096.0 / it.height)
                    val width = (it.width * scale).toInt().coerceAtLeast(1)
                    val height = (it.height * scale).toInt().coerceAtLeast(1)
                    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                    try {
                        bitmap.eraseColor(Color.WHITE)
                        it.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        ByteArrayOutputStream().use { output ->
                            bitmap.compress(Bitmap.CompressFormat.PNG, 100, output)
                            output.toByteArray()
                        }
                    } finally {
                        bitmap.recycle()
                    }
                }
                mainHandler.post { result.success(image) }
            } catch (error: Exception) {
                mainHandler.post {
                    result.error("PDF_RENDER_FAILED", error.message ?: "Unable to render the PDF page.", null)
                }
            }
        }
    }

    private fun closeDocument(documentId: String?, result: MethodChannel.Result) {
        if (documentId == null) {
            result.success(null)
            return
        }
        pdfExecutor.execute {
            documents.remove(documentId)?.let { handle ->
                runCatching { handle.renderer.close() }
                runCatching { handle.descriptor.close() }
                handle.cacheFile?.delete()
            }
            mainHandler.post { result.success(null) }
        }
    }

    override fun onDestroy() {
        pdfExecutor.execute {
            documents.values.forEach { handle ->
                runCatching { handle.renderer.close() }
                runCatching { handle.descriptor.close() }
                handle.cacheFile?.delete()
            }
            documents.clear()
        }
        pdfExecutor.shutdown()
        super.onDestroy()
    }
}
