import SwiftUI

public struct UploadQueueSheetView: View {
    @Bindable var uploadQueue: UploadQueueManager
    @Environment(\.dismiss) private var dismiss

    public init(uploadQueue: UploadQueueManager) {
        self.uploadQueue = uploadQueue
    }

    public var body: some View {
        NavigationStack {
            List {
                Section("Next-Stage Upload Destination") {
                    Picker("Transport", selection: $uploadQueue.destinationConfig.mode) {
                        ForEach(UploadDestinationMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }

                    switch uploadQueue.destinationConfig.mode {
                    case .mockLocal:
                        Text("Validates manifest v1.4 JSON + SHA-256 checksums locally (point clouds + posed keyframes) and simulates handoff.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    case .backgroundHTTP:
                        TextField("Endpoint URL", text: $uploadQueue.destinationConfig.endpointURLString)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Bearer Token (Optional)", text: $uploadQueue.destinationConfig.authBearerToken)
                        Text("Streams multipart payload to disk and uploads via background URLSession (waits for connectivity on spotty jobsite cellular).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    case .httpMultipart:
                        TextField("Endpoint URL", text: $uploadQueue.destinationConfig.endpointURLString)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Bearer Token (Optional)", text: $uploadQueue.destinationConfig.authBearerToken)
                    }
                }

                Section("Upload Jobs (\(uploadQueue.jobs.count))") {
                    if uploadQueue.jobs.isEmpty {
                        Text("No upload jobs yet. Open any capture → Export → Package & Upload to Next Stage.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(uploadQueue.jobs) { job in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(job.scanName)
                                        .font(.headline)
                                    Spacer()
                                    statusBadge(for: job.status)
                                }

                                Text("Formats: " + job.formats.map(\.fileExtension).map { ".\($0)" }.joined(separator: ", "))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                switch job.status {
                                case .packaging:
                                    ProgressView("Packaging formats, keyframes & SHA-256 manifest...")
                                        .font(.caption)
                                case let .uploading(progress):
                                    ProgressView(value: progress)
                                case let .completed(receipt):
                                    Text("Job ID: \(receipt.remoteJobID) • \(receipt.verifiedArtifactCount) verified file(s) • \(ByteCountFormatter.string(fromByteCount: Int64(receipt.totalBytes), countStyle: .file))")
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.green)
                                case let .failed(message):
                                    Text(message)
                                        .font(.caption)
                                        .foregroundStyle(.red)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .navigationTitle("Next-Stage Upload Queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func statusBadge(for status: UploadJobStatus) -> some View {
        switch status {
        case .packaging:
            Text("PACKAGING")
                .font(.caption2.bold())
                .foregroundStyle(.orange)
        case let .uploading(progress):
            Text("\(Int(progress * 100))%")
                .font(.caption2.bold().monospacedDigit())
                .foregroundStyle(.blue)
        case .completed:
            Label("Verified", systemImage: "checkmark.seal.fill")
                .font(.caption.bold())
                .foregroundStyle(.green)
        case .failed:
            Text("FAILED")
                .font(.caption2.bold())
                .foregroundStyle(.red)
        }
    }
}
