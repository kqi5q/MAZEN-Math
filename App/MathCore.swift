import Foundation

enum Topic: String, CaseIterable, Codable, Identifiable {
    case multiply, divide, add, subtract, powers, roots, fractions, decimals, percent, equations, order, mental
    var id: String { rawValue }
    var name: String {
        switch self {
        case .multiply: return "الضرب"
        case .divide: return "القسمة"
        case .add: return "الجمع"
        case .subtract: return "الطرح"
        case .powers: return "الأسس"
        case .roots: return "الجذور"
        case .fractions: return "الكسور"
        case .decimals: return "الأعداد العشرية"
        case .percent: return "النسب المئوية"
        case .equations: return "المعادلات"
        case .order: return "ترتيب العمليات"
        case .mental: return "الحساب الذهني"
        }
    }
    var symbol: String {
        switch self {
        case .multiply: return "×"; case .divide: return "÷"; case .add: return "+"; case .subtract: return "−"
        case .powers: return "x²"; case .roots: return "√"; case .fractions: return "½"; case .decimals: return "0.5"
        case .percent: return "%"; case .equations: return "x"; case .order: return "( )"; case .mental: return "⚡"
        }
    }
    var tableBased: Bool { [.multiply,.divide,.add,.subtract].contains(self) }
    var tip: String {
        switch self {
        case .multiply: return "الضرب هو الجمع المتكرر. تذكّر أن تبديل العددين لا يغيّر الناتج."
        case .divide: return "القسمة عكس الضرب: ابحث عن العدد الذي نضربه بالمقسوم عليه لنحصل على المقسوم."
        case .add: return "أضف العشرات ثم الآحاد، أو أكمل إلى أقرب عشرة."
        case .subtract: return "اطرح العدد على مراحل، وتحقق من النتيجة بالجمع."
        case .powers: return "الأس 2 يعني ضرب العدد في نفسه."
        case .roots: return "الجذر التربيعي هو العدد الذي إذا ضربته في نفسه حصلت على العدد الأصلي."
        case .fractions: return "وحّد المقامات قبل الجمع، ثم اجمع البسطين."
        case .decimals: return "رتّب الفاصلة العشرية تحت الفاصلة عند الجمع والطرح."
        case .percent: return "اقسم النسبة على 100 ثم اضربها في العدد."
        case .equations: return "اعكس العملية لعزل المجهول x."
        case .order: return "الأقواس أولًا، ثم الأسس، ثم الضرب والقسمة، وأخيرًا الجمع والطرح."
        case .mental: return "قسّم الأعداد الكبيرة إلى أجزاء يسهل جمعها وطرحها."
        }
    }
}

struct Question: Codable, Hashable, Identifiable {
    let topic: Topic
    let prompt: String
    let answer: Double
    let explanation: String
    var id: String { topic.rawValue + "|" + prompt }
    var displayAnswer: String { Self.format(answer) }
    static func format(_ v: Double) -> String {
        if !v.isFinite { return "خطأ" }
        if v.rounded() == v, abs(v) < 1e15 { return String(format: "%.0f", v) }
        return String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), v).replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
    }
    static func parse(_ text: String) -> Double? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .applyingTransform(.toLatin, reverse: false) ?? text
        let arabic = Array("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹")
        var result = ""
        for ch in normalized {
            if let index = arabic.firstIndex(of: ch) { result += String(index % 10) }
            else if ch == "٫" || ch == "," { result += "." }
            else if ch == "−" { result += "-" }
            else { result.append(ch) }
        }
        let parts = result.split(separator: "/", omittingEmptySubsequences: false)
        if parts.count == 2, let a = Double(parts[0]), let b = Double(parts[1]), b != 0 { return a / b }
        return Double(result)
    }
    func accepts(_ text: String) -> Bool {
        guard let v = Self.parse(text), v.isFinite else { return false }
        return abs(v - answer) < 0.000001
    }
    var options: [String] {
        var values: Set<Double> = [answer]
        let step = answer.rounded() == answer ? 1.0 : 0.25
        for offset in [-2.0, 1, 3, 5, -4] where values.count < 4 { values.insert(answer + offset * step) }
        return values.map(Self.format).shuffled()
    }
}

enum Practice {
    static func make(_ t: Topic, _ a: Int, _ b: Int, reverse: Bool = false) -> Question {
        let q: String; let ans: Double; let e: String
        switch t {
        case .multiply:
            if reverse { q = "\(a) × ? = \(a*b)"; ans = Double(b); e = "\(a*b) ÷ \(a) = \(b)" }
            else { q = "\(a) × \(b)"; ans = Double(a*b); e = "\(a) مكررًا \(b) مرات = \(a*b)" }
        case .divide: q = "\(a*b) ÷ \(a)"; ans = Double(b); e = "\(a) × \(b) = \(a*b)"
        case .add: q = "\(a) + \(b)"; ans = Double(a+b); e = "نجمع \(a) و\(b) لنحصل على \(a+b)"
        case .subtract: q = "\(a+b) − \(a)"; ans = Double(b); e = "\(a) + \(b) = \(a+b)"
        case .powers: q = "\(a)²"; ans = Double(a*a); e = "\(a) × \(a) = \(a*a)"
        case .roots: q = "√\(a*a)"; ans = Double(a); e = "\(a) × \(a) = \(a*a)"
        case .fractions:
            let x = (a % 7) + 1, y = (b % 7) + 1
            q = "\(x)/8 + \(y)/8"; ans = Double(x+y)/8; e = "المقام موحّد: (\(x)+\(y))/8 = \(x+y)/8"
        case .decimals:
            q = "\(Question.format(Double(a)/10)) + \(Question.format(Double(b)/10))"
            ans = Double(a+b)/10; e = "نجمع الأعشار: \(a+b)/10"
        case .percent:
            let p = (a % 10 + 1)*10, n = b*10
            q = "\(p)% × \(n)"; ans = Double(p*n)/100; e = "\(p) ÷ 100 × \(n)"
        case .equations: q = "x + \(a) = \(a+b)"; ans = Double(b); e = "x = \(a+b) − \(a) = \(b)"
        case .order: q = "\(a) + \(b) × 2"; ans = Double(a+b*2); e = "الضرب أولًا: \(b) × 2 = \(b*2)، ثم نضيف \(a)"
        case .mental: q = "\(a*10+3) + \(b*10+7)"; ans = Double((a+b+1)*10); e = "نجمع العشرات ثم 3 + 7 = 10"
        }
        return Question(topic:t,prompt:q,answer:ans,explanation:e)
    }
    static func lesson(_ t: Topic, table: Int) -> [Question] {
        (1...12).map { make(t, t.tableBased ? table : $0, t.tableBased ? $0 : (($0 + 3) % 12 + 1)) }
    }
    static func quiz(topic: Topic?, table: Int?, difficulty: Int, count: Int, reverse: Bool = false) -> [Question] {
        let maxN = [6,12,24,50][min(max(difficulty,0),3)]
        if let t = topic, let a = table, t.tableBased {
            let bank = (1...12).map { make(t,a,$0,reverse: reverse && t == .multiply) }
            return (0..<max(1,count)).map { _ in () }.enumerated().reduce(into: [Question]()) { out, item in
                if item.offset % bank.count == 0 { out.append(contentsOf: bank.shuffled()) }
            }.prefix(count).map { $0 }
        }
        var result: [Question] = []
        for _ in 0..<max(1,count) {
            let t = topic ?? Topic.allCases.randomElement()!
            result.append(make(t,Int.random(in:1...maxN),Int.random(in:1...maxN),reverse:reverse && t == .multiply))
        }
        return result
    }
}

struct Attempt: Codable, Identifiable {
    var id = UUID()
    let date: Date
    let question: Question
    let input: String
    let correct: Bool
    let seconds: Double
}
struct Mistake: Codable, Identifiable {
    let question: Question
    var id: String { question.id }
    var failures: Int = 0
    var successes: Int = 0
    var lastAnswer: String = ""
    var due = Date()
    var mastered: Bool { successes >= 3 }
}
struct Session: Codable, Identifiable {
    var id = UUID()
    let date: Date
    let label: String
    let correct: Int
    let total: Int
    let seconds: Double
    var score: Int { total == 0 ? 0 : Int((Double(correct)/Double(total)*100).rounded()) }
}
struct Record: Codable {
    var attempts: [Attempt] = []
    var mistakes: [Mistake] = []
    var sessions: [Session] = []
    var favorites: [Question] = []
    var openedLesson: String = ""
}
