import SwiftUI
import VisionKit

/// The system document camera, wrapped for SwiftUI.
///
/// Everything the scan screen promises — shoot page after page, auto-capture
/// when steady, auto-crop, de-skew, retake, a running page count, Save —
/// is this one view controller's native behaviour. We write none of it.
struct DocumentScanner: UIViewControllerRepresentable {
    var onFinish: ([UIImage]) -> Void
    var onCancel: () -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish, onCancel: onCancel)
    }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private let onFinish: ([UIImage]) -> Void
        private let onCancel: () -> Void

        init(onFinish: @escaping ([UIImage]) -> Void, onCancel: @escaping () -> Void) {
            self.onFinish = onFinish
            self.onCancel = onCancel
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            let pages = (0..<scan.pageCount).map { scan.imageOfPage(at: $0) }
            onFinish(pages)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onCancel()
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFailWithError error: Error
        ) {
            // Nothing useful to say to someone holding a birthday card, and
            // nothing to recover. Close the camera; their tin is untouched.
            onCancel()
        }
    }
}

/// Is the document camera usable at all? False in the simulator and on the
/// odd device without a usable camera, so the library's + button can say so
/// rather than opening a black rectangle.
enum ScannerAvailability {
    static var isSupported: Bool { VNDocumentCameraViewController.isSupported }
}
