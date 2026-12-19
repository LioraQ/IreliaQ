import AppKit

/// 关闭成功提示音：播放内置 Face ID 解锁音效。
enum SoundPlayer {
    private static var successSound: NSSound?

    static func playSuccess() {
        guard Settings.shared.playSound else { return }

        if successSound == nil {
            if let url = Bundle.main.url(forResource: "faceid", withExtension: "wav"),
               let s = NSSound(contentsOf: url, byReference: false) {
                successSound = s
            } else {
                successSound = NSSound(named: "Tink")
            }
        }
        successSound?.stop()
        successSound?.play()
    }
}
