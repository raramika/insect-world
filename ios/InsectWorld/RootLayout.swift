import SwiftUI

/// 根视图用侧栏（regular）还是底部标签栏（compact）。
///
/// iPhone Duo 展开时是 regular；但进后台的一瞬间系统会临时报一次 compact，回到前台再报 regular。
/// 根视图若跟着这个临时值在 NavigationSplitView 与 NavigationStack 之间切换，整棵子树连同其中的
/// sheet 与 @State 都会被销毁重建——用户回来时正在填的检索表、写到一半的观察都没了。
///
/// 所以只在场景处于前台时接受尺寸类型的变化；后台期间的变化先记下，回到前台时再同步一次。
/// 真正的折叠/展开发生在前台，照常立即切换（那时要保住的编辑状态放在 AppModel 里）。
struct RootLayoutState: Equatable {
    /// 当前采用的尺寸类型；nil 表示还没观察到任何值，直接用环境里的
    private(set) var applied: UserInterfaceSizeClass?
    /// 后台期间最后一次上报、尚未采用的值
    private(set) var pending: UserInterfaceSizeClass?

    init(initial: UserInterfaceSizeClass? = nil) {
        applied = initial
    }

    /// 环境里的尺寸类型变了。
    mutating func observe(_ sizeClass: UserInterfaceSizeClass?, isActive: Bool) {
        // 未知值（nil）不足以决定布局，忽略
        guard let sizeClass else { return }
        if isActive || applied == nil {
            applied = sizeClass
            pending = nil
        } else {
            pending = sizeClass
        }
    }

    /// 场景回到前台：以此刻环境里的值为准（它可能在后台变过，也可能已经变回来）。
    mutating func becameActive(current sizeClass: UserInterfaceSizeClass?) {
        if let sizeClass = sizeClass ?? pending { applied = sizeClass }
        pending = nil
    }

    /// 根视图实际采用的尺寸类型。
    func resolved(environment: UserInterfaceSizeClass?) -> UserInterfaceSizeClass? {
        applied ?? environment
    }
}
