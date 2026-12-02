import AppKit
import Foundation

@main struct PackagedGalleryTests {
    @MainActor static func main() throws {
        guard CommandLine.arguments.count == 2, let expectedCount = Int(CommandLine.arguments[1]), expectedCount > 1 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        var gallery = GalleryStoreData()
        let firstLaunchCount = gallery.seedBuiltInsIfNeeded()
        precondition(firstLaunchCount == expectedCount, "A fresh installation must seed \(expectedCount) images")
        precondition(Set(gallery.items.map(\.location)).count == expectedCount, "Duplicate gallery paths")
        if expectedCount == 600 {
            precondition(gallery.filtered(mode: .photography).count == expectedCount, "Photography filter is incomplete")
        }
        precondition(gallery.items.allSatisfy { $0.kind == .bundledAsset }, "First launch must use offline files")

        let loader = GalleryImageLoader()
        for item in gallery.items {
            loader.load(item: item)
            guard loader.errorMessage == nil, loader.currentImage?.isValid == true,
                  loader.thumbnail(for: item)?.isValid == true else {
                fatalError("Packaged gallery image failed to load: \(item.location)")
            }
        }

        let removed = gallery.items[0]
        gallery.toggleFavorite(gallery.items[1].id)
        gallery.delete(removed.id)
        let data = try JSONEncoder().encode(gallery)
        var reopened = try JSONDecoder().decode(GalleryStoreData.self, from: data)
        precondition(reopened.seedBuiltInsIfNeeded() == 0 && reopened == gallery, "Reopening re-seeded deleted items")
        precondition(reopened.restoreBuiltIns() == 1 && reopened.items.count == expectedCount, "Restore did not add exactly the missing item")

        var existing = GalleryStoreData()
        existing.seededBuiltIns = true
        existing.seededPackVersion = 4
        existing.slideshowSeconds = 20
        existing.addLocalFile(path: "/Users/test/Pictures/example.jpg")
        existing.toggleFavorite(existing.items[0].id)
        let original = existing.items
        precondition(existing.seedBuiltInsIfNeeded() == 0 && existing.items == original && existing.slideshowSeconds == 20,
                     "The public starter gallery changed an existing collection")
        print("Packaged gallery passed: all \(expectedCount) images and thumbnails loaded offline; restore, restart and upgrade verified.")
    }
}
