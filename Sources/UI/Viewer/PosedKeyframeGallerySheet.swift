import SwiftUI

struct PosedKeyframeGallerySheet: View {
    let scanID: UUID
    let keyframes: [PosedKeyframe]
    let loadImage: (String) -> UIImage?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if keyframes.isEmpty {
                    Text("No posed field photos attached to this capture.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(keyframes) { kf in
                        VStack(alignment: .leading, spacing: 8) {
                            if let img = loadImage(kf.filename) {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            HStack {
                                Text(kf.caption)
                                    .font(.headline)
                                Spacer()
                                Text(kf.isHighResHardwarePhoto ? "12MP ARKit" : "SNAPSHOT")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor.opacity(0.15), in: Capsule())
                                    .foregroundStyle(Color.accentColor)
                            }
                            Text(
                                String(
                                    format: "%d×%d px • Pose (%.2f, %.2f, %.2f)",
                                    kf.imageWidth,
                                    kf.imageHeight,
                                    kf.cameraPositionX,
                                    kf.cameraPositionY,
                                    kf.cameraPositionZ
                                )
                            )
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
            .navigationTitle("Posed Field Photos (\(keyframes.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
