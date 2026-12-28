import WidgetKit
import SwiftUI

@main
struct IQOSWidgetBundle: WidgetBundle {
    var body: some Widget {
        IQOSWidget()
        IQOSLiveActivity()
    }
}
