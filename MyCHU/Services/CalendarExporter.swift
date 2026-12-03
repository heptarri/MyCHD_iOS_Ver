import Foundation

enum CalendarExporter {
    static func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "\\",with: "\\\\")
            .replacingOccurrences(of: ";",with: "\\;")
            .replacingOccurrences(of: ",",with: "\\,")
            .replacingOccurrences(of: "\r\n",with: "\\n")
            .replacingOccurrences(of: "\n",with: "\\n").replacingOccurrences(of: "\r",with: "\\n")
    }
    static func content(_ data: AcademicData) -> String {
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(secondsFromGMT: 0); formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        let stamp = formatter.string(from: Date())
        var lines = ["BEGIN:VCALENDAR","VERSION:2.0","PRODID:-//MyCHU Native//Academic Calendar//ZH","CALSCALE:GREGORIAN"]
        for course in data.courses {
            for week in course.weeks.sorted() {
                let day = AcademicClock.day(AcademicClock.monday(containing: data.semesterStart),adding: (week-1)*7+course.weekday-1)
                let start = AcademicClock.at(day,minute: AcademicClock.period(course.startPeriod,south: data.southCampus).start)
                let end = AcademicClock.at(day,minute: AcademicClock.period(course.endPeriod,south: data.southCampus).end)
                lines += ["BEGIN:VEVENT","UID:\(course.id.uuidString)-\(week)@mychu.local","DTSTAMP:\(stamp)","DTSTART:\(formatter.string(from: start))","DTEND:\(formatter.string(from: end))","SUMMARY:\(escape(course.name))","LOCATION:\(escape(course.room))","DESCRIPTION:\(escape(course.teacher))","END:VEVENT"]
            }
        }
        lines.append("END:VCALENDAR")
        // RFC 5545 lines are folded by UTF-8 octets without splitting a scalar.
        return lines.map(fold).joined(separator: "\r\n") + "\r\n"
    }
    static func fold(_ text: String) -> String {
        var output = "", count = 0
        for character in text.unicodeScalars {
            let string = String(character), bytes = string.utf8.count
            if count + bytes > 75 { output += "\r\n "; count = 1 }
            output += string; count += bytes
        }
        return output
    }
    static func write(_ data: AcademicData) throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "MyCHU-课表.ics")
        try content(data).write(to: url,atomically: true,encoding: .utf8)
        return url
    }
}
