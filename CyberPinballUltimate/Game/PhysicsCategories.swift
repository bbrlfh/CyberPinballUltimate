import Foundation

/// SpriteKit 物理碰撞与传感器掩码定义
enum PhysicsCategory {
    static let none: UInt32         = 0
    static let ball: UInt32         = 1 << 0
    static let wall: UInt32         = 1 << 1
    static let flipper: UInt32      = 1 << 2
    static let bumper: UInt32       = 1 << 3
    static let slingshot: UInt32    = 1 << 4
    static let dropTarget: UInt32   = 1 << 5
    static let drain: UInt32        = 1 << 6
    static let portalIn: UInt32     = 1 << 7
    static let spinner: UInt32      = 1 << 8
    static let orbitBoost: UInt32   = 1 << 9
    static let cybLane: UInt32      = 1 << 10
    static let kickback: UInt32     = 1 << 11
    static let boss: UInt32         = 1 << 12
    static let ballSave: UInt32     = 1 << 13
    static let plungerWall: UInt32  = 1 << 14
    static let oneWayGate: UInt32   = 1 << 15
}
