import AVFoundation

extension AVCaptureSession {
  /// Keeps the given input when it's already for the device with the given ID, or otherwise removes it from the session
  /// and adds one for that device, if there's one it can add.
  nonisolated func replaceInput(
    _ input: AVCaptureDeviceInput?, withDeviceID deviceID: String?
  ) -> AVCaptureDeviceInput? {
    if let input, input.device.uniqueID == deviceID {
      return input
    }
    if let input {
      removeInput(input)
    }
    guard let deviceID,
      let device = AVCaptureDevice(uniqueID: deviceID),
      let newInput = try? AVCaptureDeviceInput(device: device),
      canAddInput(newInput)
    else { return nil }
    addInput(newInput)
    return newInput
  }

  /// Starts the session if it should run and isn't running, or stops it if it shouldn't.
  nonisolated func run(while shouldRun: Bool) {
    if !shouldRun {
      stopRunning()
    } else if !isRunning {
      startRunning()
    }
  }
}
