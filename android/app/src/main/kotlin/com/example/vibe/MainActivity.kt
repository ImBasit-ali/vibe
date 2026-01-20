package com.example.vibe

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity: FlutterFragmentActivity() {
    override fun onResume() {
        super.onResume()
        // Create notification channels when app resumes
        createNotificationChannels()
    }
    
    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            
            val mainChannel = NotificationChannel(
                "com.vibe.app.audio.v2",
                "Vibe Music Playback",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Music playback with lock-screen and Bluetooth controls"
                setShowBadge(true)
                lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                enableLights(false)
                enableVibration(false)
                setSound(null, null)
            }
            
            notificationManager.createNotificationChannel(mainChannel)
            
            android.util.Log.d("Vibe", "✅ Notification channels created successfully")
        }
    }
}
