import Flutter
import GoogleMaps
import UIKit

/// Makes the native Street View for lib/widgets/street_view_panorama.dart.
final class StreetViewFactory: NSObject, FlutterPlatformViewFactory {
  static let viewType = "powerbunk/street_view"

  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
  ) -> FlutterPlatformView {
    let params = args as? [String: Any]
    let target = CLLocationCoordinate2D(
      latitude: params?["lat"] as? Double ?? 0,
      longitude: params?["lng"] as? Double ?? 0)
    let channel = FlutterMethodChannel(
      name: "\(Self.viewType)_\(viewId)", binaryMessenger: messenger)
    return StreetViewPlatformView(frame: frame, channel: channel, target: target)
  }
}

private final class StreetViewPlatformView: NSObject, FlutterPlatformView, GMSPanoramaViewDelegate {
  private static let searchRadiusM: UInt = 100

  private let panoramaView: GMSPanoramaView
  private let channel: FlutterMethodChannel
  private let target: CLLocationCoordinate2D
  private var answered = false

  init(frame: CGRect, channel: FlutterMethodChannel, target: CLLocationCoordinate2D) {
    self.panoramaView = GMSPanoramaView(frame: frame)
    self.channel = channel
    self.target = target
    super.init()
    panoramaView.delegate = self
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "start", let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.panoramaView.moveNearCoordinate(self.target, radius: Self.searchRadiusM)
      result(nil)
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { panoramaView }

  // The selectors are spelled out so a small change in Google's Swift names
  // cannot silently disconnect these callbacks.
  @objc(panoramaView:didMoveToPanorama:)
  func panoramaView(_ view: GMSPanoramaView, didMoveTo panorama: GMSPanorama?) {
    guard let panorama else {
      answer(found: false)
      return
    }
    if !answered { lookAtTarget(from: panorama.coordinate) }
    answer(found: true)
  }

  @objc(panoramaView:error:onMoveNearCoordinate:)
  func panoramaView(
    _ view: GMSPanoramaView, error: Error,
    onMoveNearCoordinate coordinate: CLLocationCoordinate2D
  ) {
    answer(found: false)
  }

  private func answer(found: Bool) {
    if answered { return }
    answered = true
    channel.invokeMethod(found ? "found" : "notFound", arguments: nil)
  }

  /// Turns the camera from the road towards the charger.
  private func lookAtTarget(from: CLLocationCoordinate2D) {
    if GMSGeometryDistance(from, target) < 2 { return }
    panoramaView.camera = GMSPanoramaCamera(
      heading: GMSGeometryHeading(from, target), pitch: 0, zoom: 1)
  }
}
