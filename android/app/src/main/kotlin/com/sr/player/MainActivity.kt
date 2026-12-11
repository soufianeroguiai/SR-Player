package com.sr.player

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.ContentUris
import android.content.ContentValues
import android.graphics.Bitmap
import android.graphics.Matrix
import android.media.MediaMetadataRetriever
import android.content.Intent
import android.content.IntentFilter
import android.content.res.Configuration
import android.media.RingtoneManager
import android.os.BatteryManager
import android.os.Environment
import android.provider.Settings
import android.os.Build
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.net.Uri
import android.util.Rational
import android.view.KeyEvent
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val pipChannelName = "com.splayer.app/pip"
    private var pipChannel: MethodChannel? = null

    // مجموعة خيوط لاستخراج الصور المصغّرة (فك الإطار بمرمّز الجهاز، لا FFmpeg).
    private val thumbPool = Executors.newFixedThreadPool(4)

    // يعكس ما إذا كان هناك فيديو قيد التشغيل حالياً فـ Flutter، يُحدَّث
    // باستمرار من Dart عبر setPipEligible فكل مرة تتغيّر فيها حالة
    // التشغيل. نحتاجه هنا محلياً لأن onUserLeaveHint() يُستدعى من طرف
    // أندرويد مباشرة (بدون أي تأخير) ولا يقدر ينتظر رد Async قادم من Dart
    // فتلك اللحظة بالذات.
    private var pipEligible = false

    // عند تفعيل خيار "أزرار الصوت للتقديم" نعترض أزرار الصوت ونرسلها لـ Dart.
    private var interceptVolumeKeys = false

    // نُبقي واصف الملف مفتوحاً (للفيديوهات القادمة من content://) لأن
    // المسار /proc/self/fd/N يبقى صالحاً فقط ما دام الواصف مفتوحاً.
    private var openPfd: ParcelFileDescriptor? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, pipChannelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "enterPip" -> {
                    result.success(enterPipMode())
                }
                "setPipEligible" -> {
                    pipEligible = call.arguments as? Boolean ?: false
                    result.success(null)
                }
                "setInterceptVolumeKeys" -> {
                    interceptVolumeKeys = call.arguments as? Boolean ?: false
                    result.success(null)
                }
                "getBatteryLevel" -> {
                    result.success(readBatteryLevel())
                }
                "getInitialVideo" -> {
                    val video = resolveVideo(intent)
                    // نُفرغ الـ intent حتى لا يُفتح الفيديو نفسه مرتين.
                    intent?.action = Intent.ACTION_MAIN
                    result.success(video)
                }
                "startPlaybackService" -> {
                    val title = call.arguments as? String ?: "SR Player"
                    startPlaybackService(title)
                    result.success(null)
                }
                "stopPlaybackService" -> {
                    stopPlaybackService()
                    result.success(null)
                }
                "getVideoThumbnail" -> {
                    val path = call.argument<String>("path")
                    val maxSide = call.argument<Int>("maxSide") ?: 480
                    val timeMs = call.argument<Number>("timeMs")?.toLong() ?: 0L
                    if (path == null) {
                        result.success(null)
                    } else {
                        thumbPool.execute {
                            val bytes = try {
                                makeVideoThumbnail(path, maxSide, timeMs)
                            } catch (e: Throwable) {
                                null
                            }
                            runOnUiThread { result.success(bytes) }
                        }
                    }
                }
                "updateMediaSession" -> {
                    val m = call.arguments as? Map<*, *>
                    if (m != null) updateMediaSession(m)
                    result.success(null)
                }
                "canWriteSettings" -> {
                    result.success(Settings.System.canWrite(this))
                }
                "requestWriteSettings" -> {
                    try {
                        val i = Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS).apply {
                            data = Uri.parse("package:$packageName")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(i)
                    } catch (e: Exception) {
                    }
                    result.success(null)
                }
                "saveAudioToStore" -> {
                    val path = call.argument<String>("path")
                    val name = call.argument<String>("displayName")
                    val mime = call.argument<String>("mime") ?: "audio/mpeg"
                    val folder = call.argument<String>("folder") ?: "Music"
                    val kind = call.argument<String>("kind") ?: "music"
                    if (path == null || name == null) {
                        result.success(null)
                    } else {
                        thumbPool.execute {
                            val uri = try {
                                saveAudioToStore(path, name, mime, folder, kind)
                            } catch (e: Throwable) {
                                null
                            }
                            runOnUiThread { result.success(uri) }
                        }
                    }
                }
                "setDefaultRingtone" -> {
                    val uri = call.argument<String>("uri")
                    val kind = call.argument<String>("kind") ?: "ringtone"
                    result.success(if (uri == null) false else setDefaultRingtone(uri, kind))
                }
                "requestDeleteFiles" -> {
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    if (Build.VERSION.SDK_INT < 30 || paths.isEmpty()) {
                        // أندرويد 10 فأقل: الحذف المباشر متاح، ولا نافذة نظام
                        result.success(false)
                    } else {
                        try {
                            val uris = ArrayList<Uri>()
                            val collections = listOf(
                                MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL),
                                MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL),
                                MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL)
                            )
                            for (p in paths) {
                                for (coll in collections) {
                                    var found = false
                                    contentResolver.query(
                                        coll,
                                        arrayOf(MediaStore.MediaColumns._ID),
                                        MediaStore.MediaColumns.DATA + "=?",
                                        arrayOf(p),
                                        null
                                    )?.use { c ->
                                        if (c.moveToFirst()) {
                                            uris.add(ContentUris.withAppendedId(coll, c.getLong(0)))
                                            found = true
                                        }
                                    }
                                    if (found) break
                                }
                            }
                            if (uris.isEmpty()) {
                                result.success(false)
                            } else {
                                val pi = MediaStore.createDeleteRequest(contentResolver, uris)
                                pendingDelete?.success(false)
                                pendingDelete = result
                                startIntentSenderForResult(pi.intentSender, REQ_DELETE, null, 0, 0, 0)
                            }
                        } catch (e: Exception) {
                            pendingDelete = null
                            result.success(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        pipChannel = channel

        // أوامر الإشعار وشاشة القفل وسماعات البلوتوث → Dart (MusicProvider).
        PlaybackService.actionListener = { action, position ->
            runOnUiThread {
                pipChannel?.invokeMethod(
                    "onMediaAction",
                    mapOf("action" to action, "position" to position)
                )
            }
        }
    }

    // singleTop: فتح فيديو جديد والتطبيق مفتوح يصل هنا بدل إنشاء نشاط جديد.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val video = resolveVideo(intent)
        if (video != null) {
            intent.action = Intent.ACTION_MAIN
            pipChannel?.invokeMethod("onOpenVideo", video)
        }
    }

    private fun resolveVideo(intent: Intent?): Map<String, String>? {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return null
        val uri: Uri = intent.data ?: return null
        return when (uri.scheme) {
            "file" -> {
                val path = uri.path ?: return null
                mapOf("path" to path, "name" to File(path).name)
            }
            "content" -> {
                val name = queryDisplayName(uri)
                val realPath = queryRealPath(uri)
                if (realPath != null) {
                    mapOf("path" to realPath, "name" to (name ?: File(realPath).name))
                } else {
                    try {
                        openPfd?.close()
                        val pfd = contentResolver.openFileDescriptor(uri, "r") ?: return null
                        openPfd = pfd
                        mapOf("path" to "/proc/self/fd/${pfd.fd}", "name" to (name ?: "video"))
                    } catch (e: Exception) {
                        null
                    }
                }
            }
            else -> null
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) c.getString(idx) else null
                } else null
            }
        } catch (e: Exception) {
            null
        }
    }

    @Suppress("DEPRECATION")
    private fun queryRealPath(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val idx = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                    val p = if (idx >= 0) c.getString(idx) else null
                    if (!p.isNullOrEmpty() && File(p).canRead()) p else null
                } else null
            }
        } catch (e: Exception) {
            null
        }
    }

    private var pendingDelete: MethodChannel.Result? = null
    private val REQ_DELETE = 4711

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_DELETE) {
            pendingDelete?.success(resultCode == Activity.RESULT_OK)
            pendingDelete = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    // ───────────────────────── الصوتيات: حفظ في المكتبة وتعيين النغمة ─────────────────────────

    /// ينسخ ملفاً صوتياً إلى MediaStore (Music/Ringtones/Notifications/Alarms)
    /// ويعيد content:// uri. على أندرويد 10+ بلا أي إذن تخزين.
    private fun saveAudioToStore(
        path: String, displayName: String, mime: String, folder: String, kind: String
    ): String? {
        val src = File(path)
        if (!src.exists()) return null
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
            put(MediaStore.MediaColumns.MIME_TYPE, mime)
            put(MediaStore.Audio.Media.TITLE, displayName.substringBeforeLast('.'))
            put(MediaStore.Audio.Media.IS_MUSIC, if (kind == "music") 1 else 0)
            put(MediaStore.Audio.Media.IS_RINGTONE, if (kind == "ringtone") 1 else 0)
            put(MediaStore.Audio.Media.IS_NOTIFICATION, if (kind == "notification") 1 else 0)
            put(MediaStore.Audio.Media.IS_ALARM, if (kind == "alarm") 1 else 0)
        }
        if (Build.VERSION.SDK_INT >= 29) {
            values.put(MediaStore.MediaColumns.RELATIVE_PATH, "$folder/")
            values.put(MediaStore.MediaColumns.IS_PENDING, 1)
            val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            val uri = contentResolver.insert(collection, values) ?: return null
            try {
                val out = contentResolver.openOutputStream(uri) ?: run {
                    contentResolver.delete(uri, null, null)
                    return null
                }
                out.use { o -> src.inputStream().use { it.copyTo(o) } }
            } catch (e: Exception) {
                contentResolver.delete(uri, null, null)
                return null
            }
            val done = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
            contentResolver.update(uri, done, null, null)
            return uri.toString()
        } else {
            @Suppress("DEPRECATION")
            val dir = File(Environment.getExternalStorageDirectory(), folder)
            dir.mkdirs()
            val dst = File(dir, displayName)
            src.copyTo(dst, overwrite = true)
            @Suppress("DEPRECATION")
            values.put(MediaStore.MediaColumns.DATA, dst.absolutePath)
            val uri = contentResolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
            return uri?.toString()
        }
    }

    /// يعيّن الـ uri نغمة افتراضية (رنين/إشعار/منبّه). يتطلب إذن WRITE_SETTINGS.
    private fun setDefaultRingtone(uri: String, kind: String): Boolean {
        return try {
            val type = when (kind) {
                "notification" -> RingtoneManager.TYPE_NOTIFICATION
                "alarm" -> RingtoneManager.TYPE_ALARM
                else -> RingtoneManager.TYPE_RINGTONE
            }
            RingtoneManager.setActualDefaultRingtoneUri(this, type, Uri.parse(uri))
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun readBatteryLevel(): Int {
        val battery = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = battery?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
        return if (level >= 0 && scale > 0) (level * 100) / scale else -1
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (interceptVolumeKeys &&
            (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP || event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)
        ) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                val dir = if (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP) 1 else -1
                pipChannel?.invokeMethod("onVolumeKey", dir)
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    // نبدأ الخدمة الأمامية حتى يبقى الصوت شغّالاً بعد قفل الشاشة (أندرويد
    // يوقف العمليات فالخلفية بدون خدمة أمامية بعد مدة قصيرة من القفل).
    private fun startPlaybackService(title: String) {
        val intent = Intent(this, PlaybackService::class.java).apply {
            putExtra(PlaybackService.EXTRA_TITLE, title)
        }
        ContextCompat.startForegroundService(this, intent)
    }

    private fun stopPlaybackService() {
        stopService(Intent(this, PlaybackService::class.java))
    }

    // ───────────────────────── الصور المصغّرة (MediaMetadataRetriever) ─────────────────────────

    /// يستخرج إطاراً من الفيديو ويعيده JPEG مصغّراً (الضلع الأطول <= maxSide).
    /// أسرع بكثير من FFmpeg لأنه يستعمل مرمّز الجهاز، ويفك بحجم مصغّر مباشرة
    /// على أندرويد 8.1+. يجرّب 10% ثم 35% من المدة (لتفادي إطار أسود)، ثم بداية
    /// الفيديو، ثم الإطار الممثّل.
    private fun makeVideoThumbnail(path: String, maxSide: Int, timeMs: Long): ByteArray? {
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(path)
            val w = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 0
            val h = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 0
            val rot = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
            val durMs = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
            val rotated = rot == 90 || rot == 270
            val dispW = if (rotated) h else w
            val dispH = if (rotated) w else h

            val firstMs = when {
                timeMs > 0 -> timeMs
                durMs > 0 -> (durMs * 0.10).toLong()
                else -> 0L
            }
            val attempts = ArrayList<Long>()
            attempts.add(firstMs * 1000)
            if (durMs > 0) attempts.add((durMs * 0.35).toLong() * 1000)
            attempts.add(0L)

            var bmp: Bitmap? = null
            for ((i, t) in attempts.withIndex()) {
                val b = frameAt(r, t, dispW, dispH, rotated, maxSide) ?: continue
                // إطار أسود تقريباً: نجرّب وقتاً آخر (إلا في المحاولة الأخيرة).
                if (i < attempts.size - 1 && isMostlyBlack(b)) {
                    b.recycle()
                    continue
                }
                bmp = b
                break
            }
            if (bmp == null) bmp = r.frameAtTime ?: return null

            // بعض الأجهزة تُرجع الإطار غير مدوَّر: نُصحّح الاتجاه.
            if (rotated && dispW != dispH && (bmp.width > bmp.height) != (dispW > dispH)) {
                val m = Matrix().apply { postRotate(rot.toFloat()) }
                val rotatedBmp = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
                if (rotatedBmp !== bmp) bmp.recycle()
                bmp = rotatedBmp
            }

            val longest = maxOf(bmp.width, bmp.height)
            if (longest > maxSide) {
                val s = maxSide.toFloat() / longest
                val scaled = Bitmap.createScaledBitmap(
                    bmp,
                    (bmp.width * s).toInt().coerceAtLeast(1),
                    (bmp.height * s).toInt().coerceAtLeast(1),
                    true
                )
                if (scaled !== bmp) bmp.recycle()
                bmp = scaled
            }

            val out = ByteArrayOutputStream(32 * 1024)
            bmp.compress(Bitmap.CompressFormat.JPEG, 82, out)
            bmp.recycle()
            val bytes = out.toByteArray()
            return if (bytes.isEmpty()) null else bytes
        } finally {
            try {
                r.release()
            } catch (e: Exception) {
            }
        }
    }

    private fun frameAt(
        r: MediaMetadataRetriever,
        timeUs: Long,
        dispW: Int,
        dispH: Int,
        rotated: Boolean,
        maxSide: Int
    ): Bitmap? {
        try {
            if (Build.VERSION.SDK_INT >= 27 && dispW > 0 && dispH > 0 &&
                maxOf(dispW, dispH) > maxSide
            ) {
                val s = maxSide.toFloat() / maxOf(dispW, dispH)
                // أبعاد الفك بتوجيه الفيديو المخزَّن (قبل الدوران).
                val tw = ((if (rotated) dispH else dispW) * s).toInt().coerceAtLeast(2)
                val th = ((if (rotated) dispW else dispH) * s).toInt().coerceAtLeast(2)
                val b = r.getScaledFrameAtTime(
                    timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, tw, th
                )
                if (b != null) {
                    // نتحقق من سلامة النسبة (بعض الأجهزة تطبّق الأبعاد بعد الدوران).
                    val expect = dispW.toFloat() / dispH
                    val got = b.width.toFloat() / b.height
                    val sameOrientation = (b.width >= b.height) == (dispW >= dispH)
                    if (sameOrientation && Math.abs(expect - got) / expect < 0.06f) return b
                    if (!sameOrientation && Math.abs(expect - 1f / got) / expect < 0.06f) return b
                    b.recycle()
                }
            }
            return r.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
        } catch (e: Exception) {
            return null
        }
    }

    /// عيّنة 12x12 من البكسلات: متوسط السطوع < 10 يعني إطاراً أسود تقريباً.
    private fun isMostlyBlack(b: Bitmap): Boolean {
        val n = 12
        var sum = 0L
        var count = 0
        for (yi in 0 until n) {
            for (xi in 0 until n) {
                val x = (b.width - 1) * xi / (n - 1)
                val y = (b.height - 1) * yi / (n - 1)
                val p = b.getPixel(x, y)
                val lum = (((p shr 16) and 0xFF) * 3 + ((p shr 8) and 0xFF) * 6 + (p and 0xFF)) / 10
                sum += lum
                count++
            }
        }
        return count > 0 && sum / count < 10
    }

    // تحديث MediaSession/الإشعار للموسيقى. إن كانت الخدمة تعمل نحدّثها
    // مباشرة (startForegroundService من الخلفية ممنوع على أندرويد 12+).
    private fun updateMediaSession(m: Map<*, *>) {
        val intent = Intent(this, PlaybackService::class.java).apply {
            action = PlaybackService.ACTION_UPDATE_MEDIA
            putExtra(PlaybackService.EXTRA_TITLE, m["title"] as? String ?: "SR Player")
            putExtra(PlaybackService.EXTRA_ARTIST, m["artist"] as? String ?: "")
            putExtra(PlaybackService.EXTRA_ALBUM, m["album"] as? String ?: "")
            putExtra(PlaybackService.EXTRA_PLAYING, m["playing"] as? Boolean ?: false)
            putExtra(PlaybackService.EXTRA_POSITION, (m["position"] as? Number)?.toLong() ?: 0L)
            putExtra(PlaybackService.EXTRA_DURATION, (m["duration"] as? Number)?.toLong() ?: 0L)
            putExtra(PlaybackService.EXTRA_SPEED, (m["speed"] as? Number)?.toFloat() ?: 1f)
            putExtra(PlaybackService.EXTRA_ART, m["art"] as? String)
            putExtra(PlaybackService.EXTRA_HAS_NEXT, m["hasNext"] as? Boolean ?: true)
            putExtra(PlaybackService.EXTRA_HAS_PREV, m["hasPrev"] as? Boolean ?: true)
        }
        val running = PlaybackService.instance
        if (running != null) {
            running.handleMedia(intent)
        } else {
            ContextCompat.startForegroundService(this, intent)
        }
    }

    private fun enterPipMode(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val params = PictureInPictureParams.Builder()
                .setAspectRatio(Rational(16, 9))
                .build()
            return enterPictureInPictureMode(params)
        }
        return false
    }

    // هذه هي اللحظة الصحيحة لطلب الدخول لـ PiP على أندرويد: تُستدعى فوراً
    // ولحظة خروج المستخدم من التطبيق (زر الرئيسية، التبديل بين التطبيقات،
    // إيماءة الرجوع...) - قبل أي إيقاف مؤقت فعلي للنشاط (onPause).
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (pipEligible) {
            enterPipMode()
        }
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipChannel?.invokeMethod("onPipModeChanged", isInPictureInPictureMode)
    }

    override fun onDestroy() {
        try { openPfd?.close() } catch (e: Exception) {}
        PlaybackService.actionListener = null
        // الصوت يعيش داخل Flutter: عند إغلاق التطبيق فعلياً لا معنى لإبقاء
        // الإشعار والخدمة (كانا يبقيان معلّقين بلا مشغّل).
        if (isFinishing) stopPlaybackService()
        super.onDestroy()
    }
}
