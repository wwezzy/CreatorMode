import SwiftUI
import Foundation
import DeviceActivity

@main struct ReportExtension: DeviceActivityReportExtension {
    var body: some DeviceActivityReportScene {
        TodayScene { total in
            VStack(alignment: .leading, spacing: 6) {
                Text("\(total / 3600) ч \(total / 60 % 60) мин")
                    .font(.title.bold()).monospacedDigit()
                Text("По данным экранного времени iPhone").font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct TodayScene<Content: View>: DeviceActivityReportScene {
    let context = DeviceActivityReport.Context("CreatorToday")
    let content: (Int) -> Content
    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> Int {
        var seconds: TimeInterval = 0
        for await item in data {
            for await segment in item.activitySegments {
                for await category in segment.categories {
                    for await app in category.applications {
                        seconds += app.totalActivityDuration
                    }
                }
            }
        }
        return Int(seconds)
    }
}
