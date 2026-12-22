// Renders digits 0-9 of a TTF into a BMFont (.fnt + .png) for Connect IQ.
// usage: swift mkfont.swift <font.ttf> <digitHeightPx> <out/basename>
import Foundation
import CoreText
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
let url = URL(fileURLWithPath: a[1]) as CFURL
let target = CGFloat(Double(a[2])!)
let out = a[3]
let desc = (CTFontManagerCreateFontDescriptorsFromURL(url) as! [CTFontDescriptor])[0]
let probe = CTFontCreateWithFontDescriptor(desc, 100, nil)
// size so that the bounding height of "8" == target
func glyphBox(_ f: CTFont, _ ch: Character) -> CGRect {
    var u = Array(String(ch).utf16); var g = [CGGlyph](repeating: 0, count: 1)
    CTFontGetGlyphsForCharacters(f, &u, &g, 1)
    return CTFontGetBoundingRectsForGlyphs(f, .default, g, nil, 1)
}
let size = 100 * target / glyphBox(probe, "8").height
let font = CTFontCreateWithFontDescriptor(desc, size, nil)
let digits = Array("0123456789")
let pad = 2
var boxes = digits.map { glyphBox(font, $0).integral }
let cellH = Int(boxes.map { $0.maxY }.max()! - boxes.map { $0.minY }.min()!) + 2 * pad
let top = boxes.map { $0.maxY }.max()!
let cellWs = boxes.map { Int($0.width) + 2 * pad }
let W = cellWs.reduce(0, +), H = cellH
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
var fnt = "info face=\"\(out)\" size=\(Int(size)) bold=0 italic=0 charset=\"\" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=0,0\n"
fnt += "common lineHeight=\(cellH) base=\(cellH) scaleW=\(W) scaleH=\(H) pages=1 packed=0\n"
fnt += "page id=0 file=\"\((out as NSString).lastPathComponent).png\"\nchars count=10\n"
var x = 0
for (i, ch) in digits.enumerated() {
    var u = Array(String(ch).utf16); var g = [CGGlyph](repeating: 0, count: 1)
    CTFontGetGlyphsForCharacters(font, &u, &g, 1)
    let b = boxes[i]
    // CG origin is bottom-left; place glyph so its box sits at (x+pad, from top: top-b.maxY+pad)
    var pos = CGPoint(x: CGFloat(x + pad) - b.minX, y: CGFloat(H) - (top - 0) - CGFloat(pad) + 0)
    pos.y = CGFloat(H - pad) - top
    CTFontDrawGlyphs(font, &g, &pos, 1, ctx)
    fnt += "char id=\(Int(ch.asciiValue!)) x=\(x) y=0 width=\(cellWs[i]) height=\(cellH) xoffset=0 yoffset=0 xadvance=\(cellWs[i]) page=0 chnl=15\n"
    x += cellWs[i]
}
let img = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, img, nil); CGImageDestinationFinalize(dest)
try! fnt.write(toFile: out + ".fnt", atomically: true, encoding: .utf8)
print("\(out): size \(Int(size)) cell \(cellH)px atlas \(W)x\(H)")
