import Foundation

struct TaskParser {
    func parse(_ rawText: String, now: Date = Date(), calendar inputCalendar: Calendar = .current) -> ParsedTask {
        var calendar = inputCalendar
        calendar.locale = Locale(identifier: "ja_JP")
        calendar.timeZone = .current

        let normalized = rawText
            .replacingOccurrences(of: "。", with: "")
            .replacingOccurrences(of: "、", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var working = normalized
        let priority = extractPriority(from: &working)
        let day = extractDay(from: working, now: now, calendar: calendar)
        let time = extractTime(from: working)
        let dueDate = combine(day: day, time: time, now: now, calendar: calendar)
        let title = cleanTitle(working)

        return ParsedTask(
            title: title.isEmpty ? normalized : title,
            dueDate: dueDate,
            priority: priority
        )
    }

    private func extractPriority(from text: inout String) -> TaskPriority {
        let highWords = ["最優先", "至急", "緊急", "重要", "急ぎ"]
        for word in highWords where text.contains(word) {
            text = text.replacingOccurrences(of: word, with: "")
            return .high
        }
        if text.contains("後回し") || text.contains("低優先") {
            text = text.replacingOccurrences(of: "後回し", with: "")
            text = text.replacingOccurrences(of: "低優先", with: "")
            return .low
        }
        return .normal
    }

    private func extractDay(from text: String, now: Date, calendar: Calendar) -> Date? {
        let start = calendar.startOfDay(for: now)

        if text.contains("明後日") {
            return calendar.date(byAdding: .day, value: 2, to: start)
        }
        if text.contains("明日") {
            return calendar.date(byAdding: .day, value: 1, to: start)
        }
        if text.contains("今日") || text.contains("今夜") || text.contains("今晩") {
            return start
        }

        if let captures = captures(in: text, pattern: "(?:(\\d{1,2})月)?(\\d{1,2})日") {
            let current = calendar.dateComponents([.year, .month], from: now)
            let explicitMonth = captures[1].flatMap(Int.init)
            guard let day = captures[2].flatMap(Int.init) else { return nil }
            var components = DateComponents(
                year: current.year,
                month: explicitMonth ?? current.month,
                day: day
            )
            guard var candidate = calendar.date(from: components) else { return nil }
            if candidate < start {
                if explicitMonth == nil {
                    candidate = calendar.date(byAdding: .month, value: 1, to: candidate) ?? candidate
                } else {
                    components.year = (current.year ?? calendar.component(.year, from: now)) + 1
                    candidate = calendar.date(from: components) ?? candidate
                }
            }
            return calendar.startOfDay(for: candidate)
        }

        if let captures = captures(in: text, pattern: "(?:(来週|次の)の?)?([月火水木金土日])曜(?:日)?"),
           let symbol = captures[2] {
            let weekdays = ["日": 1, "月": 2, "火": 3, "水": 4, "木": 5, "金": 6, "土": 7]
            guard let targetWeekday = weekdays[symbol] else { return nil }
            let currentWeekday = calendar.component(.weekday, from: now)
            var delta = (targetWeekday - currentWeekday + 7) % 7
            if delta == 0 { delta = 7 }
            if captures[1] != nil { delta += 7 }
            return calendar.date(byAdding: .day, value: delta, to: start)
        }

        return nil
    }

    private func extractTime(from text: String) -> (hour: Int, minute: Int)? {
        if let captures = captures(in: text, pattern: "(午前|午後)?\\s*(\\d{1,2})時(?:(\\d{1,2})分|(半))?") {
            guard var hour = captures[2].flatMap(Int.init) else { return nil }
            let minute = captures[4] != nil ? 30 : (captures[3].flatMap(Int.init) ?? 0)
            if captures[1] == "午後", hour < 12 { hour += 12 }
            if captures[1] == "午前", hour == 12 { hour = 0 }
            guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
            return (hour, minute)
        }

        if text.contains("今夜") || text.contains("今晩") || text.contains("夜") { return (20, 0) }
        if text.contains("夕方") { return (18, 0) }
        if text.contains("昼") { return (12, 0) }
        if text.contains("朝") { return (8, 0) }
        return nil
    }

    private func combine(
        day: Date?,
        time: (hour: Int, minute: Int)?,
        now: Date,
        calendar: Calendar
    ) -> Date? {
        guard day != nil || time != nil else { return nil }
        let base = day ?? calendar.startOfDay(for: now)
        let chosenTime = time ?? (hour: 9, minute: 0)
        var components = calendar.dateComponents([.year, .month, .day], from: base)
        components.hour = chosenTime.hour
        components.minute = chosenTime.minute
        guard var candidate = calendar.date(from: components) else { return nil }
        if day == nil, candidate <= now {
            candidate = calendar.date(byAdding: .day, value: 1, to: candidate) ?? candidate
        }
        return candidate
    }

    private func cleanTitle(_ text: String) -> String {
        var title = text
        let removablePatterns = [
            "(?:明後日|明日|今日|今夜|今晩)(?:の|に)?",
            "(?:(\\d{1,2})月)?(\\d{1,2})日(?:の|に)?",
            "(?:(来週|次の)の?)?[月火水木金土日]曜(?:日)?(?:の|に)?",
            "(午前|午後)?\\s*\\d{1,2}時(?:(?:\\d{1,2})分|半)?(?:に)?",
            "朝|昼|夕方|夜"
        ]
        for pattern in removablePatterns {
            title = replacingRegex(pattern, in: title, with: " ")
        }
        title = replacingRegex("\\s+", in: title, with: " ")
        title = title.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "のにでを、。")))
        return title
    }

    private func captures(in text: String, pattern: String) -> [String?]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else {
            return nil
        }
        return (0..<match.numberOfRanges).map { index in
            let range = match.range(at: index)
            guard range.location != NSNotFound, let swiftRange = Range(range, in: text) else { return nil }
            return String(text[swiftRange])
        }
    }

    private func replacingRegex(_ pattern: String, in text: String, with replacement: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        return regex.stringByReplacingMatches(
            in: text,
            range: NSRange(text.startIndex..., in: text),
            withTemplate: replacement
        )
    }
}
