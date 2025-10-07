package com.mydomain.homescreen_widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Log
import android.widget.RemoteViews
import android.net.Uri
import java.io.File
import es.antonborri.home_widget.HomeWidgetPlugin


/**
 * Implementation of App Widget functionality.
 */
class NewsWidget : AppWidgetProvider() {
    override fun onUpdate(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            try {
                val widgetData = HomeWidgetPlugin.getData(context)
                var title = widgetData.getString("headline_title", null)
                var description = widgetData.getString("headline_description", null)
                var imageName = widgetData.getString("filename", null)

                // Fallback: if HomeWidgetPlugin didn't return values, read Flutter SharedPreferences directly
                if (title == null || description == null || imageName == null) {
                    try {
                        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                        if (title == null) {
                            // try direct key and with flutter prefix
                            title = prefs.getString("headline_title", prefs.getString("flutter.headline_title", null))
                        }
                        if (description == null) {
                            description = prefs.getString("headline_description", prefs.getString("flutter.headline_description", null))
                        }
                        if (imageName == null) {
                            imageName = prefs.getString("filename", prefs.getString("flutter.filename", null))
                        }
                    } catch (e: Exception) {
                        Log.d("NewsWidget", "SharedPreferences fallback failed: ${e.message}")
                    }
                }

                Log.d("NewsWidget", "onUpdate called for appWidgetId=$appWidgetId title=$title description=$description filename=$imageName")

                val views = RemoteViews(context.packageName, R.layout.news_widget)
                views.setTextViewText(R.id.headline_title, title ?: "No title set")
                views.setTextViewText(R.id.headline_description, description ?: "No description set")

                if (imageName != null) {
                    val imageFile = File(imageName)
                    if (imageFile.exists()) {
                        try {
                            Log.d("NewsWidget", "image file exists: ${imageFile.absolutePath} size=${imageFile.length()}")
                            // First decode bounds to get dimensions
                            val boundsOptions = BitmapFactory.Options()
                            boundsOptions.inJustDecodeBounds = true
                            BitmapFactory.decodeFile(imageFile.absolutePath, boundsOptions)
                            val srcW = boundsOptions.outWidth
                            val srcH = boundsOptions.outHeight
                            Log.d("NewsWidget", "image bounds: ${srcW}x${srcH}")

                            // Target size: match layout 200dp x 200dp
                            val density = context.resources.displayMetrics.density
                            val targetPx = (200 * density).toInt()

                            // Compute inSampleSize
                            val opts = BitmapFactory.Options()
                            opts.inSampleSize = 1
                            if (srcW > 0 && srcH > 0) {
                                var halfW = srcW / 2
                                var halfH = srcH / 2
                                var inSample = 1
                                while (halfW / inSample >= targetPx && halfH / inSample >= targetPx) {
                                    inSample *= 2
                                }
                                opts.inSampleSize = inSample
                            }
                            Log.d("NewsWidget", "decoding with inSampleSize=${opts.inSampleSize} targetPx=$targetPx")

                            val myBitmap: Bitmap? = try {
                                BitmapFactory.decodeFile(imageFile.absolutePath, opts)
                            } catch (oom: OutOfMemoryError) {
                                Log.e("NewsWidget", "OOM decoding image: ${oom.message}")
                                null
                            }

                            if (myBitmap != null) {
                                Log.d("NewsWidget", "decoded bitmap: ${myBitmap.width}x${myBitmap.height}")
                                views.setImageViewBitmap(R.id.widget_image, myBitmap)
                                Log.d("NewsWidget", "Loaded image from $imageName")
                            } else {
                                Log.d("NewsWidget", "Bitmap decode returned null for $imageName")
                                try {
                                    val uri = Uri.fromFile(imageFile)
                                    views.setImageViewUri(R.id.widget_image, uri)
                                    Log.d("NewsWidget", "Tried setImageViewUri fallback: $uri")
                                } catch (e: Exception) {
                                    Log.e("NewsWidget", "setImageViewUri fallback failed: ${e.message}", e)
                                }
                            }
                        } catch (e: Exception) {
                            Log.e("NewsWidget", "Exception decoding image: ${e.message}", e)
                        }
                    } else {
                        Log.d("NewsWidget", "image not found: $imageName")
                    }
                }

                appWidgetManager.updateAppWidget(appWidgetId, views)
            } catch (e: Exception) {
                Log.e("NewsWidget", "Error updating widget: ${e.message}", e)
            }
        }
    }
}
