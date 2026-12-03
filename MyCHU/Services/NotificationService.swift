import Foundation
import UserNotifications

@MainActor
final class NotificationService {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()
    private var revision = 0
    func request() async throws -> Bool { try await center.requestAuthorization(options: [.alert,.sound,.badge]) }
    func cancel() { revision += 1; center.removeAllPendingNotificationRequests(); center.removeAllDeliveredNotifications() }
    func refresh(data: AcademicData, enabled: Bool, leadMinutes: Int, isDemo: Bool) async throws -> Int {
        revision += 1
        let version = revision
        center.removeAllPendingNotificationRequests()
        guard enabled && !isDemo else { return 0 }
        let settings = await center.notificationSettings()
        guard version == revision else { return 0 }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return 0 }
        var requests: [(Date,UNNotificationRequest)] = []
        for day in 0..<14 {
            let date = AcademicClock.day(Date(),adding: day)
            for lesson in AcademicClock.occurrences(data.courses,on: date,start: data.semesterStart,south: data.southCampus) {
                let at = lesson.start.addingTimeInterval(-Double(leadMinutes)*60)
                guard at > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = lesson.course.name
                content.body = "\(lesson.course.room) · \(AcademicClock.timeText(AcademicClock.period(lesson.course.startPeriod,south: data.southCampus).start)) 上课"
                content.sound = .default
                let components = AcademicClock.calendar.dateComponents([.year,.month,.day,.hour,.minute],from: at)
                var triggerComponents = components; triggerComponents.timeZone = AcademicClock.calendar.timeZone
                let request = UNNotificationRequest(identifier: "course.\(lesson.id)",content: content,trigger: UNCalendarNotificationTrigger(dateMatching: triggerComponents,repeats: false))
                requests.append((at,request))
            }
        }
        for exam in data.exams {
            guard let date = exam.date else { continue }
            let at = date.addingTimeInterval(-86400)
            guard at > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = "明天考试：\(exam.name)"; content.body = "\(exam.dateText) \(exam.timeText) · \(exam.room)"; content.sound = .default
            var components = AcademicClock.calendar.dateComponents([.year,.month,.day,.hour,.minute],from: at)
            components.timeZone = AcademicClock.calendar.timeZone
            requests.append((at,UNNotificationRequest(identifier: "exam.\(exam.id)",content: content,trigger: UNCalendarNotificationTrigger(dateMatching: components,repeats: false))))
        }
        let selected = requests.sorted { $0.0 < $1.0 }.prefix(60)
        for (_,request) in selected {
            guard version == revision else { return 0 }
            try await center.add(request)
            if version != revision || Task.isCancelled {
                center.removePendingNotificationRequests(withIdentifiers: [request.identifier])
                return 0
            }
        }
        return selected.count
    }
}
