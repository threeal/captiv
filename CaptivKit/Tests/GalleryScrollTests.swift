import Testing

@testable import CaptivKit

@Test func galleryScrollKeepsOffsetsOnlyWhileRestored() {
  var scroll = GalleryScroll()
  scroll.scrolled(to: 0)
  #expect(scroll.offset == 0)

  scroll.restore()
  scroll.scrolled(to: 1_448)
  #expect(scroll.offset == 1_448)

  scroll.leave()
  scroll.scrolled(to: 0)
  #expect(scroll.offset == 1_448)

  scroll.restore()
  scroll.scrolled(to: 900)
  #expect(scroll.offset == 900)
}
