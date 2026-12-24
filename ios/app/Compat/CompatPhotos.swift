// SPDX-License-Identifier: GPL-2.0-only
// iOS 15.2 回移植垫片：PhotosPicker（iOS 16+）-> PHPickerViewController（iOS 14+）。

import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

enum CompatPhotosFilter {
    case images
    case imagesAndVideos

    var pickerFilter: PHPickerFilter {
        switch self {
        case .images:
            return .images
        case .imagesAndVideos:
            return .any(of: [.images, .videos])
        }
    }
}

struct CompatPhotosPickerItem: Equatable, Identifiable {
    let id = UUID()
    let provider: NSItemProvider

    static func == (lhs: CompatPhotosPickerItem, rhs: CompatPhotosPickerItem) -> Bool {
        lhs.id == rhs.id
    }

    var supportedContentTypes: [UTType] {
        provider.registeredTypeIdentifiers.compactMap { UTType($0) }
    }

    func loadTransferable(type: Data.Type) async throws -> Data? {
        let identifier: String
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            identifier = UTType.image.identifier
        } else if provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) {
            identifier = UTType.movie.identifier
        } else if let first = provider.registeredTypeIdentifiers.first {
            identifier = first
        } else {
            return nil
        }
        return try await withCheckedThrowingContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: identifier) { data, error in
                if let data {
                    continuation.resume(returning: data)
                } else {
                    continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
                }
            }
        }
    }
}

private struct CompatPhotoPickerRepresentable: UIViewControllerRepresentable {
    let filter: CompatPhotosFilter
    let onPick: (CompatPhotosPickerItem?) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = filter.pickerFilter
        configuration.selectionLimit = 1
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onPick: (CompatPhotosPickerItem?) -> Void

        init(onPick: @escaping (CompatPhotosPickerItem?) -> Void) {
            self.onPick = onPick
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            onPick(results.first.map { CompatPhotosPickerItem(provider: $0.itemProvider) })
        }
    }
}

private struct CompatPhotoPickerSheet: View {
    let filter: CompatPhotosFilter
    let onPick: (CompatPhotosPickerItem?) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CompatPhotoPickerRepresentable(filter: filter) { item in
            onPick(item)
            dismiss()
        }
        .ignoresSafeArea()
    }
}

extension View {
    func compatPhotosPicker(isPresented: Binding<Bool>,
                            selection: Binding<CompatPhotosPickerItem?>,
                            matching: CompatPhotosFilter) -> some View {
        sheet(isPresented: isPresented) {
            CompatPhotoPickerSheet(filter: matching) { item in
                if let item {
                    selection.wrappedValue = item
                }
            }
        }
    }
}
