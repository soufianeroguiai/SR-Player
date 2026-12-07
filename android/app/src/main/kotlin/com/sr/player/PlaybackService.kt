package com.sr.player

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

/// خدمة أمامية (Foreground Service) تُبقي عملية التطبيق حيّة أثناء التشغيل
/// بعد قفل الشاشة. للفيديو: إشعار بسيط كما كان. للموسيقى: MediaSession
/// كاملة + إشعار بأزرار (السابق / تشغيل-إيقاف / التالي / إغلاق) وغلاف
/// الأغنية، فتعمل أزرار شاشة القفل وسماعات البلوتوث.
class PlaybackService : Service() {
    companion object {
        const val CHANNEL_ID = "sr_player_playback_channel"
        const val NOTIFICATION_ID = 1001
        const val ACTION_STOP = "com.sr.player.action.STOP_PLAYBACK"
        const val ACTION_UPDATE_MEDIA = "com.sr.player.action.UPDATE_MEDIA"
        const val ACTION_MEDIA_PREFIX = "com.sr.player.action.MEDIA_"

        const val EXTRA_TITLE = "title"
        const val EXTRA_ARTIST = "artist"
        const val EXTRA_ALBUM = "album"
        const val EXTRA_PLAYING = "playing"
        const val EXTRA_POSITION = "position"
        const val EXTRA_DURATION = "duration"
        const val EXTRA_SPEED = "speed"
        const val EXTRA_ART = "art"
        const val EXTRA_HAS_NEXT = "hasNext"
        const val EXTRA_HAS_PREV = "hasPrev"

        /// تستقبل أوامر الإشعار/شاشة القفل/السماعات (play, pause, playPause,
        /// next, previous, stop, seek) وتُمرَّر إلى Dart عبر MainActivity.
        /// المعامل الثاني: موضع seek بالميلي ثانية (أو -1 إن لم يكن seek).
        @Volatile
        var actionListener: ((String, Long) -> Unit)? = null

        /// النسخة العاملة من الخدمة (إن وُجدت): تُحدَّث مباشرة بدل إعادة
        /// startForegroundService من الخلفية (ممنوع على أندرويد 12+).
        @Volatile
        var instance: PlaybackService? = null
    }

    private var session: MediaSession? = null
    private var artPath: String? = null
    private var artBitmap: Bitmap? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            // أعاد النظام تشغيل الخدمة بعد قتلها: لا مشغّل حيّ خلفها، فنُنهيها.
            stopSelf()
            return START_NOT_STICKY
        }

        val action = intent.action
        when {
            action == ACTION_STOP -> shutdown()

            action != null && action.startsWith(ACTION_MEDIA_PREFIX) -> {
                // ضغطة زر من الإشعار.
                actionListener?.invoke(action.removePrefix(ACTION_MEDIA_PREFIX), -1L)
            }

            action == ACTION_UPDATE_MEDIA -> handleMedia(intent)

            else -> {
                // مسار الفيديو: إشعار بسيط بلا أزرار.
                releaseSession()
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "SR Player"
                createNotificationChannel()
                startForegroundCompat(buildSimpleNotification(title))
            }
        }
        // لا نطلب إعادة التشغيل التلقائي: الصوت يعيش داخل Flutter فقط.
        return START_NOT_STICKY
    }

    /// يُحدّث الـ MediaSession والإشعار (يُستدعى من onStartCommand أو
    /// مباشرة من MainActivity على نفس الـ main thread).
    fun handleMedia(intent: Intent) {
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "SR Player"
        val artist = intent.getStringExtra(EXTRA_ARTIST) ?: ""
        val album = intent.getStringExtra(EXTRA_ALBUM) ?: ""
        val playing = intent.getBooleanExtra(EXTRA_PLAYING, false)
        val position = intent.getLongExtra(EXTRA_POSITION, 0L)
        val duration = intent.getLongExtra(EXTRA_DURATION, 0L)
        val speed = intent.getFloatExtra(EXTRA_SPEED, 1f)
        val hasNext = intent.getBooleanExtra(EXTRA_HAS_NEXT, true)
        val hasPrev = intent.getBooleanExtra(EXTRA_HAS_PREV, true)
        val art = loadArt(intent.getStringExtra(EXTRA_ART))

        createNotificationChannel()
        val s = ensureSession()

        val meta = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, artist)
            .putString(MediaMetadata.METADATA_KEY_ALBUM, album)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, duration)
        if (art != null) meta.putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, art)
        s.setMetadata(meta.build())

        var actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or
            PlaybackState.ACTION_SEEK_TO or
            PlaybackState.ACTION_STOP
        if (hasPrev) actions = actions or PlaybackState.ACTION_SKIP_TO_PREVIOUS
        if (hasNext) actions = actions or PlaybackState.ACTION_SKIP_TO_NEXT

        s.setPlaybackState(
            PlaybackState.Builder()
                .setActions(actions)
                .setState(
                    if (playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                    position,
                    if (playing) speed else 0f
                )
                .build()
        )
        s.isActive = true

        startForegroundCompat(
            buildMediaNotification(s, title, artist, playing, art, hasPrev, hasNext)
        )
    }

    private fun ensureSession(): MediaSession {
        session?.let { return it }
        val s = MediaSession(this, "SRPlayerMusic")
        s.setCallback(object : MediaSession.Callback() {
            override fun onPlay() { actionListener?.invoke("play", -1L) }
            override fun onPause() { actionListener?.invoke("pause", -1L) }
            override fun onSkipToNext() { actionListener?.invoke("next", -1L) }
            override fun onSkipToPrevious() { actionListener?.invoke("previous", -1L) }
            override fun onStop() { actionListener?.invoke("stop", -1L) }
            override fun onSeekTo(pos: Long) { actionListener?.invoke("seek", pos) }
        })
        s.setSessionActivity(contentIntent())
        session = s
        return s
    }

    private fun releaseSession() {
        try {
            session?.isActive = false
            session?.release()
        } catch (e: Exception) {
        }
        session = null
    }

    private fun loadArt(path: String?): Bitmap? {
        if (path.isNullOrEmpty()) {
            artPath = null
            artBitmap = null
            return null
        }
        if (path == artPath) return artBitmap
        val bmp = try {
            BitmapFactory.decodeFile(path)
        } catch (e: Exception) {
            null
        }
        artPath = path
        artBitmap = bmp
        return bmp
    }

    private fun contentIntent(): PendingIntent? {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName) ?: return null
        return PendingIntent.getActivity(
            this, 0, launchIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    private fun actionIntent(name: String): PendingIntent {
        val i = Intent(this, PlaybackService::class.java).apply {
            action = ACTION_MEDIA_PREFIX + name
        }
        return PendingIntent.getService(
            this, name.hashCode(), i,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    private fun notifAction(iconRes: Int, label: String, name: String): Notification.Action {
        return Notification.Action.Builder(
            Icon.createWithResource(this, iconRes), label, actionIntent(name)
        ).build()
    }

    private fun buildMediaNotification(
        s: MediaSession,
        title: String,
        artist: String,
        playing: Boolean,
        art: Bitmap?,
        hasPrev: Boolean,
        hasNext: Boolean
    ): Notification {
        val b = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(title)
            .setContentText(if (artist.isNotEmpty()) artist else "SR Player")
            .setContentIntent(contentIntent())
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_TRANSPORT)

        // الأزرار تظهر حسب الإمكانية (فيديو منفرد = بلا سابق/تالي)، وكلها
        // تدخل في العرض المضغوط عدا زر الإغلاق.
        val compact = ArrayList<Int>()
        var idx = 0
        if (hasPrev) {
            b.addAction(notifAction(android.R.drawable.ic_media_previous, "السابق", "previous"))
            compact.add(idx++)
        }
        b.addAction(
            if (playing)
                notifAction(android.R.drawable.ic_media_pause, "إيقاف مؤقت", "pause")
            else
                notifAction(android.R.drawable.ic_media_play, "تشغيل", "play")
        )
        compact.add(idx++)
        if (hasNext) {
            b.addAction(notifAction(android.R.drawable.ic_media_next, "التالي", "next"))
            compact.add(idx++)
        }
        b.addAction(notifAction(android.R.drawable.ic_menu_close_clear_cancel, "إغلاق", "stop"))

        b.setStyle(
            Notification.MediaStyle()
                .setMediaSession(s.sessionToken)
                .setShowActionsInCompactView(*compact.toIntArray())
        )
        if (art != null) b.setLargeIcon(art)
        return b.build()
    }

    private fun buildSimpleNotification(title: String): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentIntent(contentIntent())
            .setContentTitle(title)
            .setContentText("جارٍ التشغيل")
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun shutdown() {
        releaseSession()
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "التشغيل في الخلفية",
                NotificationManager.IMPORTANCE_LOW
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    override fun onDestroy() {
        releaseSession()
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
