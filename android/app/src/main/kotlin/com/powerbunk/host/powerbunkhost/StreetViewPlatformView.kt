package com.powerbunk.host.powerbunkhost

import android.content.Context
import android.location.Location
import android.view.View
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import com.google.android.gms.maps.StreetViewPanorama
import com.google.android.gms.maps.StreetViewPanoramaView
import com.google.android.gms.maps.model.LatLng
import com.google.android.gms.maps.model.StreetViewPanoramaCamera
import com.google.android.gms.maps.model.StreetViewPanoramaLocation
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/** Makes the native Street View for lib/widgets/street_view_panorama.dart. */
class StreetViewFactory(
    private val messenger: BinaryMessenger,
    private val lifecycle: Lifecycle,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    companion object {
        const val VIEW_TYPE = "powerbunk/street_view"
    }

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val params = args as Map<*, *>
        val target = LatLng(
            (params["lat"] as Number).toDouble(),
            (params["lng"] as Number).toDouble(),
        )
        val channel = MethodChannel(messenger, "${VIEW_TYPE}_$viewId")
        return StreetViewPlatformView(context, channel, lifecycle, target)
    }
}

private class StreetViewPlatformView(
    context: Context,
    private val channel: MethodChannel,
    private val lifecycle: Lifecycle,
    private val target: LatLng,
) : PlatformView, DefaultLifecycleObserver {
    private val panoramaView = StreetViewPanoramaView(context)
    private var disposed = false
    private var answered = false

    init {
        // Google's view must hear every step of the screen's life. Adding the
        // observer replays the steps so far: create, start, resume.
        lifecycle.addObserver(this)
        channel.setMethodCallHandler { call, result ->
            if (call.method == "start") {
                panoramaView.getStreetViewPanoramaAsync(::search)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    private fun search(panorama: StreetViewPanorama) {
        if (disposed) return
        // Google passes null when it has no photo near the point.
        val onChange: (StreetViewPanoramaLocation?) -> Unit = { location ->
            if (!disposed && !answered) {
                answered = true
                if (location?.links == null) {
                    channel.invokeMethod("notFound", null)
                } else {
                    lookAtTarget(panorama, location.position)
                    channel.invokeMethod("found", null)
                }
            }
        }
        panorama.setOnStreetViewPanoramaChangeListener(onChange)
        panorama.setPosition(target, SEARCH_RADIUS_M)
    }

    /** Turns the camera from the road towards the charger. */
    private fun lookAtTarget(panorama: StreetViewPanorama, from: LatLng) {
        val out = FloatArray(2) // distance in metres, then the direction
        Location.distanceBetween(
            from.latitude, from.longitude, target.latitude, target.longitude, out,
        )
        if (out[0] < 2) return
        val bearing = (out[1] + 360) % 360
        panorama.animateTo(StreetViewPanoramaCamera.Builder().bearing(bearing).build(), 0)
    }

    override fun getView(): View = panoramaView

    override fun dispose() {
        if (disposed) return
        disposed = true
        channel.setMethodCallHandler(null)
        lifecycle.removeObserver(this)
        // Unwind the steps the view is still in.
        val state = lifecycle.currentState
        if (state.isAtLeast(Lifecycle.State.RESUMED)) panoramaView.onPause()
        if (state.isAtLeast(Lifecycle.State.STARTED)) panoramaView.onStop()
        if (state.isAtLeast(Lifecycle.State.CREATED)) panoramaView.onDestroy()
    }

    override fun onCreate(owner: LifecycleOwner) = panoramaView.onCreate(null)

    override fun onStart(owner: LifecycleOwner) = panoramaView.onStart()

    override fun onResume(owner: LifecycleOwner) = panoramaView.onResume()

    override fun onPause(owner: LifecycleOwner) = panoramaView.onPause()

    override fun onStop(owner: LifecycleOwner) = panoramaView.onStop()

    override fun onDestroy(owner: LifecycleOwner) = panoramaView.onDestroy()

    private companion object {
        const val SEARCH_RADIUS_M = 100
    }
}
