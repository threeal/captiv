import SwiftUI

/// A small badge showing that Captiv is recording, for how long, and how large the file has grown.
struct RecordingIndicator: View {
  let model: CaptureModel
  let start: Date

  var body: some View {
    HStack(spacing: 8) {
      Circle()
        .fill(.red)
        .frame(width: 10, height: 10)
      TimelineView(.periodic(from: start, by: 1)) { context in
        Text(
          Duration.seconds(context.date.timeIntervalSince(start)).formatted(
            .time(pattern: .hourMinuteSecond)))
      }
      Text(model.recordedBytes.formatted(.byteCount(style: .file)))
    }
    .monospacedDigit()
    .padding(.horizontal, 12)
    .padding(.vertical, 6)
    .background(.black.opacity(0.6), in: .capsule)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Recording")
    .accessibilityIdentifier("Recording indicator")
    .task {
      while !Task.isCancelled {
        model.sampleRecording()
        try? await Task.sleep(for: .seconds(1))
      }
    }
  }
}
