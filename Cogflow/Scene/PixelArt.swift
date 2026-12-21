import SpriteKit
import UIKit
import GameCore

enum PixelArt {
    private static var cache: [String: SKTexture] = [:]

    static func texture(_ key: String, draw: (PixelCanvas) -> Void, width: Int = 16, height: Int = 16) -> SKTexture {
        if let cached = cache[key] { return cached }
        let canvas = PixelCanvas(width: width, height: height)
        draw(canvas)
        let texture = canvas.texture()
        cache[key] = texture
        return texture
    }

    static func tile() -> SKTexture {
        texture("tile") { canvas in
            canvas.fill(GamePalette.slate)
            canvas.rect(0, 0, 16, 16, GamePalette.slateDark)
            canvas.fillRect(1, 1, 14, 14, GamePalette.slate)
            canvas.pixel(2, 2, GamePalette.rivet)
            canvas.pixel(13, 2, GamePalette.rivet)
            canvas.pixel(2, 13, GamePalette.rivet)
            canvas.pixel(13, 13, GamePalette.rivet)
        }
    }

    static func cog(large: Bool) -> SKTexture {
        let side = large ? 32 : 16
        return texture(large ? "largeCog" : "smallCog", draw: { canvas in
            let cx = side / 2
            let cy = side / 2
            let outer = large ? 14 : 7
            let inner = large ? 9 : 4
            let hub = large ? 4 : 2
            for y in 0..<side {
                for x in 0..<side {
                    let dx = x - cx
                    let dy = y - cy
                    let dist = hypot(Double(dx) + 0.5 - Double(side) / 2 + Double(cx), Double(dy))
                    _ = dist
                    let rx = Double(x) + 0.5 - Double(cx)
                    let ry = Double(y) + 0.5 - Double(cy)
                    let r = hypot(rx, ry)
                    let angle = atan2(ry, rx)
                    let teeth = large ? 10.0 : 6.0
                    let tooth = abs(sin(angle * teeth)) > 0.55
                    if r <= Double(hub) {
                        canvas.pixel(x, y, GamePalette.slateDark)
                    } else if r <= Double(inner) || (r <= Double(outer) && tooth) {
                        canvas.pixel(x, y, r > Double(outer) - 1.2 ? GamePalette.brassLight : GamePalette.brass)
                    }
                }
            }
        }, width: side, height: side)
    }

    static func motor() -> SKTexture {
        texture("motor") { canvas in
            canvas.fill(GamePalette.slateDark)
            canvas.fillRect(2, 3, 12, 10, GamePalette.copper)
            canvas.fillRect(4, 5, 8, 6, GamePalette.brass)
            canvas.pixel(12, 4, GamePalette.ledGreen)
            canvas.pixel(3, 4, GamePalette.rivet)
            canvas.pixel(3, 11, GamePalette.rivet)
        }
    }

    static func conveyor(length: Int, frame: Int) -> SKTexture {
        texture("belt-\(length)-\(frame)", draw: { canvas in
            canvas.fill(GamePalette.slateDark)
            canvas.fillRect(0, 4, length * 16, 8, GamePalette.steel)
            for x in 0..<(length * 16) {
                if (x + frame) % 4 == 0 {
                    canvas.fillRect(x, 5, 1, 6, GamePalette.slateDark)
                }
            }
            canvas.fillRect(0, 3, length * 16, 1, GamePalette.rivet)
            canvas.fillRect(0, 12, length * 16, 1, GamePalette.rivet)
        }, width: length * 16, height: 16)
    }

    static func pipe(horizontal: Bool) -> SKTexture {
        texture(horizontal ? "pipeH" : "pipeV") { canvas in
            canvas.fill(.clear)
            if horizontal {
                canvas.fillRect(0, 4, 16, 8, GamePalette.pipe)
                canvas.fillRect(0, 5, 16, 2, GamePalette.steel)
            } else {
                canvas.fillRect(4, 0, 8, 16, GamePalette.pipe)
                canvas.fillRect(5, 0, 2, 16, GamePalette.steel)
            }
        }
    }

    static func corner(_ facing: Facing) -> SKTexture {
        texture("corner-\(facing.rawValue)") { canvas in
            canvas.fill(.clear)
            canvas.fillRect(4, 4, 8, 8, GamePalette.pipe)
            for opening in openings(facing) {
                switch opening {
                case .north: canvas.fillRect(4, 0, 8, 8, GamePalette.pipe)
                case .south: canvas.fillRect(4, 8, 8, 8, GamePalette.pipe)
                case .east: canvas.fillRect(8, 4, 8, 8, GamePalette.pipe)
                case .west: canvas.fillRect(0, 4, 8, 8, GamePalette.pipe)
                }
            }
            canvas.fillRect(6, 6, 4, 4, GamePalette.steel)
        }
    }

    static func chute(_ facing: Facing) -> SKTexture {
        texture("chute-\(facing.rawValue)") { canvas in
            canvas.fill(.clear)
            canvas.fillRect(1, 10, 14, 4, GamePalette.copper)
            if facing == .east {
                for i in 0..<12 {
                    canvas.pixel(2 + i, 12 - i / 2, GamePalette.brassLight)
                }
            } else if facing == .west {
                for i in 0..<12 {
                    canvas.pixel(13 - i, 12 - i / 2, GamePalette.brassLight)
                }
            } else {
                canvas.fillRect(6, 2, 4, 12, GamePalette.brass)
            }
        }
    }

    static func splitter(wide: Bool, ratio: SplitRatio) -> SKTexture {
        let width = wide ? 32 : 16
        return texture("split-\(wide)-\(ratio.rawValue)", draw: { canvas in
            canvas.fill(.clear)
            canvas.fillRect(1, 2, width - 2, 12, GamePalette.steel)
            canvas.fillRect(width / 2 - 2, 0, 4, 6, GamePalette.pipe)
            canvas.fillRect(1, 10, 5, 5, GamePalette.pipe)
            canvas.fillRect(width - 6, 10, 5, 5, GamePalette.pipe)
            canvas.pixel(width / 2, 8, ratio == .even ? GamePalette.ledGreen : GamePalette.brassLight)
        }, width: width, height: 16)
    }

    static func sorter(_ facing: Facing) -> SKTexture {
        texture("sorter-\(facing.rawValue)") { canvas in
            canvas.fill(.clear)
            canvas.fillRect(2, 2, 12, 12, GamePalette.steel)
            canvas.fillRect(3, 6, 4, 4, GamePalette.marbleRed)
            canvas.fillRect(9, 6, 4, 4, GamePalette.marbleBlue)
            if facing == .west {
                canvas.fillRect(3, 6, 4, 4, GamePalette.marbleBlue)
                canvas.fillRect(9, 6, 4, 4, GamePalette.marbleRed)
            }
        }
    }

    static func hopper() -> SKTexture {
        texture("hopper") { canvas in
            canvas.fill(.clear)
            canvas.fillRect(2, 1, 12, 4, GamePalette.copper)
            canvas.fillRect(4, 5, 8, 6, GamePalette.brass)
            canvas.fillRect(6, 11, 4, 4, GamePalette.slateDark)
        }
    }

    static func bin() -> SKTexture {
        texture("bin") { canvas in
            canvas.fill(.clear)
            canvas.fillRect(2, 4, 12, 11, GamePalette.steel)
            canvas.fillRect(3, 6, 10, 8, GamePalette.slateDark)
            canvas.fillRect(1, 3, 14, 2, GamePalette.copper)
        }
    }

    static func wall() -> SKTexture {
        texture("wall") { canvas in
            canvas.fill(GamePalette.slateDark)
            canvas.fillRect(1, 1, 14, 14, UIColor(red: 0.28, green: 0.24, blue: 0.22, alpha: 1))
            canvas.pixel(3, 3, GamePalette.rivet)
            canvas.pixel(12, 12, GamePalette.rivet)
        }
    }

    static func marble(_ color: MarbleColor) -> SKTexture {
        texture("marble-\(color.rawValue)", draw: { canvas in
            let fill: UIColor
            switch color {
            case .silver: fill = GamePalette.marbleSilver
            case .red: fill = GamePalette.marbleRed
            case .blue: fill = GamePalette.marbleBlue
            }
            canvas.fill(.clear)
            canvas.fillRect(2, 1, 4, 6, fill)
            canvas.fillRect(1, 2, 6, 4, fill)
            canvas.pixel(3, 2, .white)
        }, width: 8, height: 8)
    }

    static func chain() -> SKTexture {
        texture("chain") { canvas in
            canvas.fill(.clear)
            canvas.fillRect(1, 6, 6, 4, GamePalette.brass)
            canvas.fillRect(9, 6, 6, 4, GamePalette.brassLight)
        }
    }

    private static func openings(_ facing: Facing) -> [Facing] {
        switch facing {
        case .north: return [.north, .east]
        case .east: return [.east, .south]
        case .south: return [.south, .west]
        case .west: return [.west, .north]
        }
    }
}

final class PixelCanvas {
    let width: Int
    let height: Int
    private var pixels: [UInt8]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.pixels = Array(repeating: 0, count: width * height * 4)
    }

    func fill(_ color: UIColor) {
        for y in 0..<height {
            for x in 0..<width {
                pixel(x, y, color)
            }
        }
    }

    func fillRect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: UIColor) {
        for yy in y..<(y + h) {
            for xx in x..<(x + w) {
                pixel(xx, yy, color)
            }
        }
    }

    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: UIColor) {
        for xx in x..<(x + w) {
            pixel(xx, y, color)
            pixel(xx, y + h - 1, color)
        }
        for yy in y..<(y + h) {
            pixel(x, yy, color)
            pixel(x + w - 1, yy, color)
        }
    }

    func pixel(_ x: Int, _ y: Int, _ color: UIColor) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let i = (y * width + x) * 4
        pixels[i] = UInt8(r * 255)
        pixels[i + 1] = UInt8(g * 255)
        pixels[i + 2] = UInt8(b * 255)
        pixels[i + 3] = UInt8(a * 255)
    }

    func texture() -> SKTexture {
        let data = Data(pixels)
        let provider = CGDataProvider(data: data as CFData)!
        let image = CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )!
        let texture = SKTexture(cgImage: image)
        texture.filteringMode = .nearest
        return texture
    }
}
