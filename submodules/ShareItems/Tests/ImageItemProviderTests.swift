import Foundation
import UIKit
import UniformTypeIdentifiers
import XCTest
import MtProtoKit
import ShareItemsImpl

/// An image reaches the share extension as a `UIImage`, encoded data or a file, depending on how the sharing app
/// registered it. Each must come out under a key `preparedShareItem` can send.
///
/// Providers register `public.image` itself: a logic test runs on a simulator that is not booted, where the system does
/// not know that `public.png` conforms to it.
final class ImageItemProviderTests: XCTestCase {
    private let pngData: Data = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: CGSize(width: 1320.0, height: 2868.0), format: format).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0.0, y: 0.0, width: 1320.0, height: 2868.0))
        }
    }()

    private func load(_ provider: NSItemProvider) -> [String: Any]? {
        let item = NSExtensionItem()
        item.attachments = [provider]
        guard let signal = TGItemProviderSignals.itemSignals(forInputItems: [item])?.first else {
            XCTFail("the provider was not recognized as an image")
            return nil
        }

        let finished = self.expectation(description: "loaded or failed")
        var result: [String: Any]?
        let disposable = signal.start(next: { value in
            result = value as? [String: Any]
        }, error: { _ in
            finished.fulfill()
        }, completed: {
            finished.fulfill()
        })
        self.wait(for: [finished], timeout: 10.0)
        disposable?.dispose()
        return result
    }

    private func assertScaledPhoto(_ result: [String: Any]?, file: StaticString = #filePath, line: UInt = #line) {
        guard let data = result?["scaledImageData"] as? Data, let image = UIImage(data: data) else {
            XCTFail("no scaled image in \(String(describing: result?.keys))", file: file, line: line)
            return
        }
        XCTAssertEqual(max(image.size.width, image.size.height), 2560.0, file: file, line: line)
        XCTAssertEqual((result?["scaledImageDimensions"] as? NSValue)?.cgSizeValue, image.size, file: file, line: line)
    }

    func testEncodedData() {
        let provider = NSItemProvider()
        let data = self.pngData
        provider.registerDataRepresentation(forTypeIdentifier: UTType.image.identifier, visibility: .all) { completion in
            completion(data, nil)
            return nil
        }
        self.assertScaledPhoto(self.load(provider))
    }

    func testFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).png")
        try self.pngData.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        self.assertScaledPhoto(self.load(NSItemProvider(item: url as NSURL, typeIdentifier: UTType.image.identifier)))
    }

    func testImageItem() {
        let provider = NSItemProvider(item: UIImage(data: self.pngData)!, typeIdentifier: UTType.image.identifier)
        XCTAssertTrue(self.load(provider)?["image"] is UIImage)
    }

    func testUnreadableImageFails() {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: UTType.image.identifier, visibility: .all) { completion in
            completion(Data([1, 2, 3]), nil)
            return nil
        }
        XCTAssertNil(self.load(provider))
    }
}
